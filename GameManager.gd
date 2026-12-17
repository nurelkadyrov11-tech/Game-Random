extends Node

## Signals for round flow and animations
signal round_countdown_started(round_number: int)
signal round_countdown_tick(seconds_left: int)
signal timer_stopped()
signal shootout_started()
signal shootout_ended()
signal round_started(round_number: int)
signal round_ended(round_number: int)

@export_group("Round Timing")
@export var countdown_seconds: int = 10
@export var shootout_duration: float = 2.6
@export var resolution_delay: float = 2.0

const SPREAD_TWO_WAY_DEG: float = 14.0
const SPREAD_THREE_WAY_DEG: float = 16.0

var current_round: int = 0
var starting_round: int = 1
var is_countdown_active: bool = false
var is_shootout_active: bool = false
var is_round_active: bool = false

var _countdown_timer: float = 0.0
var _match_token: int = 0
var _is_in_arena: bool = false

# UI References
var _canvas_layer: CanvasLayer
var _countdown_label: Label
var _round_label: Label
var _phase_label: Label
var _center_message: Label
var _crosshair: Label
var _alive_label: Label
var _lobby_button: Button
var _hint_label: Label


func _ready() -> void:
	_build_ui()
	_canvas_layer.visible = false


func start_match() -> void:
	_match_token += 1
	var token := _match_token
	_is_in_arena = true

	# Apply selected game mode from UserProfile
	var mode_data: Dictionary = {}
	if UserProfile:
		mode_data = UserProfile.get_active_mode_data()
		UserProfile.record_match_played()

	countdown_seconds = mode_data.get("countdown_seconds", 10)
	starting_round = mode_data.get("starting_round", 1)
	current_round = max(starting_round - 1, 0)

	is_countdown_active = false
	is_shootout_active = false
	is_round_active = false

	_canvas_layer.visible = true
	_center_message.visible = false
	_countdown_label.visible = false

	await get_tree().create_timer(0.6).timeout
	if token != _match_token or not _is_in_arena or not is_instance_valid(_find_arena()):
		return
	start_new_round()


func stop_match() -> void:
	_match_token += 1
	_is_in_arena = false
	is_countdown_active = false
	is_shootout_active = false
	is_round_active = false
	if is_instance_valid(_canvas_layer):
		_canvas_layer.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func return_to_lobby() -> void:
	stop_match()
	get_tree().change_scene_to_file("res://Lobby.tscn")


## Returns bullet yaw spread angles (in radians) for the current round.
## - Rounds 1..4: 1 bullet straight ahead
## - Round 5..6: 2 bullets going 2 ways
## - Round 7+: 3 bullets going 3 ways
func get_bullet_spread_angles() -> Array[float]:
	if current_round >= 7:
		var a := deg_to_rad(SPREAD_THREE_WAY_DEG)
		return [-a, 0.0, a]
	elif current_round >= 5:
		var a := deg_to_rad(SPREAD_TWO_WAY_DEG)
		return [-a, a]
	return [0.0]


func get_bullets_per_shot() -> int:
	return get_bullet_spread_angles().size()


func _process(delta: float) -> void:
	if not _is_in_arena:
		return

	if is_countdown_active:
		_countdown_timer -= delta
		var secs_left: int = ceili(_countdown_timer)
		secs_left = max(secs_left, 0)
		_update_countdown_display(secs_left)

		if _countdown_timer <= 0.0:
			is_countdown_active = false
			_on_countdown_finished()

	_update_alive_count()
	if is_instance_valid(_lobby_button):
		_lobby_button.visible = (Input.mouse_mode == Input.MOUSE_MODE_VISIBLE) or not is_countdown_active


# ══════════════════════════════════════════════════════════════════════════════
#  ROUND FLOW ORCHESTRATION
# ══════════════════════════════════════════════════════════════════════════════

func start_new_round() -> void:
	if not _is_in_arena or not is_instance_valid(_find_arena()):
		return
	var token := _match_token
	current_round += 1
	is_round_active = false
	is_shootout_active = false

	print("[GameManager] Starting Round %d (Bullets: %d)" % [current_round, get_bullets_per_shot()])

	# 1. Restore Player third-person camera
	var arena := _find_arena()
	if arena:
		arena.set_bird_eye_active(false)

	# 2. Update UI
	var shot_tag := ""
	if current_round >= 7:
		shot_tag = " • 3-WAY SHOT (3 BULLETS)"
	elif current_round >= 5:
		shot_tag = " • 2-WAY SHOT (2 BULLETS)"
	_round_label.text = "ROUND %d%s" % [current_round, shot_tag]
	_round_label.visible = true
	_phase_label.text = "PHASE: AIM & TAKE POSITION"
	_phase_label.visible = true
	_crosshair.visible = true

	_center_message.text = "TAKE YOUR AIM!"
	_center_message.visible = true
	get_tree().create_timer(2.0).timeout.connect(func():
		if token == _match_token and is_countdown_active and is_instance_valid(_center_message):
			_center_message.visible = false
	)

	# 3. Start countdown
	is_countdown_active = true
	_countdown_timer = float(countdown_seconds)
	_countdown_label.visible = true
	_countdown_label.text = str(countdown_seconds)

	round_countdown_started.emit(current_round)


func _on_countdown_finished() -> void:
	var token := _match_token
	print("[GameManager] Timer stopped! Locking aim and switching to Bird's Eye View.")

	# 1. Emit timer_stopped: ALL CHARACTERS LOCK THEIR AIM AND MOVEMENT
	timer_stopped.emit()

	# 2. Switch to Bird's Eye View
	var arena := _find_arena()
	if arena:
		arena.set_bird_eye_active(true)

	_crosshair.visible = false
	_phase_label.text = "PHASE: BIRD'S EYE VIEW (AIM LOCKED)"
	_countdown_label.text = "LOCKED"
	_countdown_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.2, 1.0))

	_center_message.text = "AIM LOCKED! BIRD'S EYE VIEW"
	_center_message.visible = true

	# 3. Brief dramatic pause from overhead perspective
	await get_tree().create_timer(0.75).timeout
	if token != _match_token or not _is_in_arena:
		return

	# 4. Automatic shootout phase begins!
	_start_shootout_phase()


func _start_shootout_phase() -> void:
	var token := _match_token
	is_shootout_active = true
	_phase_label.text = "PHASE: AUTOMATIC SHOOTOUT"
	_center_message.text = "FIRE!"

	print("[GameManager] Shootout started — everyone fires automatically where aimed!")
	shootout_started.emit()

	# Wait for shootout duration (bullets fly and resolve)
	await get_tree().create_timer(shootout_duration).timeout
	if token != _match_token or not _is_in_arena:
		return

	_center_message.visible = false
	is_shootout_active = false
	shootout_ended.emit()
	print("[GameManager] Shootout ended.")

	# 5. Round resolution & Arena Shrinking
	_resolve_round_and_shrink()


func _resolve_round_and_shrink() -> void:
	var token := _match_token
	var player := get_tree().get_first_node_in_group("player")
	var player_alive := false
	if is_instance_valid(player) and "_is_dead" in player:
		player_alive = not player._is_dead

	var enemies := get_tree().get_nodes_in_group("enemies")
	var alive_enemies_count := 0
	for enemy in enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			if not ("_is_dead" in enemy and enemy._is_dead):
				alive_enemies_count += 1

	if player_alive and alive_enemies_count == 0:
		_center_message.text = "VICTORY ROYALE!\nYOU ARE THE LAST ONE STANDING! (+500 Coins)"
		_center_message.visible = true
		_phase_label.text = "MATCH WON - VICTORY!"
		if UserProfile:
			UserProfile.add_rewards(500, 250, true)
		round_ended.emit(current_round)
		await get_tree().create_timer(4.5).timeout
		if token != _match_token or not _is_in_arena:
			return
		_restart_match()
		return
	elif not player_alive:
		_center_message.text = "ELIMINATED!\nBETTER LUCK NEXT TIME (+50 Coins)"
		_center_message.visible = true
		_phase_label.text = "MATCH OVER - DEFEAT"
		if UserProfile:
			UserProfile.add_rewards(50, 40, false)
		round_ended.emit(current_round)
		await get_tree().create_timer(4.5).timeout
		if token != _match_token or not _is_in_arena:
			return
		_restart_match()
		return
	else:
		_center_message.text = "ROUND %d SURVIVED!\n%d ENEMIES REMAIN (+40 Coins)" % [current_round, alive_enemies_count]
		_center_message.visible = true
		if UserProfile:
			UserProfile.add_rewards(40, 30, false)
		round_ended.emit(current_round)
		await get_tree().create_timer(resolution_delay).timeout
		if token != _match_token or not _is_in_arena:
			return
		_shrink_arena_for_next_round()


func _restart_match() -> void:
	if not _is_in_arena:
		return
	print("[GameManager] Restarting fresh match with 10 players...")
	current_round = max(starting_round - 1, 0)
	_center_message.visible = false
	_phase_label.text = "PHASE: AIM & TAKE POSITION"
	var arena := _find_arena()
	if arena:
		arena.reset_match()
	start_new_round()


func _shrink_arena_for_next_round() -> void:
	var token := _match_token
	var arena := _find_arena()
	if arena:
		_phase_label.text = "PHASE: ARENA SHRINKING"
		_center_message.text = "ARENA SHRINKING!"
		arena.shrink_platform()
		# Wait for shrink duration
		await get_tree().create_timer(arena.shrink_duration + 0.6).timeout
		if token != _match_token or not _is_in_arena:
			return

	_center_message.visible = false
	_countdown_label.visible = false

	# Start next round with surviving players
	start_new_round()


## Called when an enemy dies
func notify_enemy_died() -> void:
	_update_alive_count()


func _update_alive_count() -> void:
	if not is_instance_valid(_alive_label):
		return
	var enemies := get_tree().get_nodes_in_group("enemies")
	var alive := 0
	for enemy in enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			if not ("_is_dead" in enemy and enemy._is_dead):
				alive += 1
	_alive_label.text = "Enemies Alive: %d / 10" % alive


# ══════════════════════════════════════════════════════════════════════════════
#  ARENA LOOKUP
# ══════════════════════════════════════════════════════════════════════════════

func _find_arena() -> Arena:
	var root := get_tree().current_scene
	if root is Arena:
		return root as Arena
	for child in root.get_children():
		if child is Arena:
			return child as Arena
	return null


# ══════════════════════════════════════════════════════════════════════════════
#  UI CONSTRUCTION
# ══════════════════════════════════════════════════════════════════════════════

func _build_ui() -> void:
	_canvas_layer = CanvasLayer.new()
	_canvas_layer.layer = 10
	add_child(_canvas_layer)

	# --- Countdown label (large, centered top) ---
	_countdown_label = Label.new()
	_countdown_label.name = "CountdownLabel"
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_label.anchor_left = 0.5
	_countdown_label.anchor_top = 0.08
	_countdown_label.anchor_right = 0.5
	_countdown_label.anchor_bottom = 0.08
	_countdown_label.offset_left = -250.0
	_countdown_label.offset_right = 250.0
	_countdown_label.offset_top = -50.0
	_countdown_label.offset_bottom = 50.0
	_countdown_label.add_theme_font_size_override("font_size", 80)
	_countdown_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.6, 1.0))
	_countdown_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_countdown_label.add_theme_constant_override("shadow_offset_x", 3)
	_countdown_label.add_theme_constant_override("shadow_offset_y", 3)
	_countdown_label.visible = false
	_canvas_layer.add_child(_countdown_label)

	# --- Round label (top-left) ---
	_round_label = Label.new()
	_round_label.name = "RoundLabel"
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_round_label.anchor_left = 0.0
	_round_label.anchor_top = 0.0
	_round_label.offset_left = 24.0
	_round_label.offset_top = 18.0
	_round_label.offset_right = 680.0
	_round_label.offset_bottom = 58.0
	_round_label.add_theme_font_size_override("font_size", 34)
	_round_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.95))
	_round_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_round_label.add_theme_constant_override("shadow_offset_x", 2)
	_round_label.add_theme_constant_override("shadow_offset_y", 2)
	_round_label.text = "ROUND 1"
	_canvas_layer.add_child(_round_label)

	# --- Phase status label (under round label) ---
	_phase_label = Label.new()
	_phase_label.name = "PhaseLabel"
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_phase_label.anchor_left = 0.0
	_phase_label.anchor_top = 0.0
	_phase_label.offset_left = 24.0
	_phase_label.offset_top = 62.0
	_phase_label.offset_right = 450.0
	_phase_label.offset_bottom = 92.0
	_phase_label.add_theme_font_size_override("font_size", 18)
	_phase_label.add_theme_color_override("font_color", Color(0.0, 0.85, 1.0, 0.9))
	_phase_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_phase_label.text = "PHASE: AIM & TAKE POSITION"
	_canvas_layer.add_child(_phase_label)

	# --- Enemies Alive label (top right) ---
	_alive_label = Label.new()
	_alive_label.name = "AliveLabel"
	_alive_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_alive_label.anchor_left = 1.0
	_alive_label.anchor_top = 0.0
	_alive_label.offset_left = -250.0
	_alive_label.offset_top = 18.0
	_alive_label.offset_right = -24.0
	_alive_label.offset_bottom = 58.0
	_alive_label.add_theme_font_size_override("font_size", 28)
	_alive_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35, 0.95))
	_alive_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_alive_label.text = "Enemies: 0"
	_canvas_layer.add_child(_alive_label)

	# --- Center message label (status banners) ---
	_center_message = Label.new()
	_center_message.name = "CenterMessage"
	_center_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center_message.anchor_left = 0.5
	_center_message.anchor_top = 0.32
	_center_message.anchor_right = 0.5
	_center_message.anchor_bottom = 0.32
	_center_message.offset_left = -400.0
	_center_message.offset_right = 400.0
	_center_message.offset_top = -35.0
	_center_message.offset_bottom = 35.0
	_center_message.add_theme_font_size_override("font_size", 44)
	_center_message.add_theme_color_override("font_color", Color(1.0, 0.88, 0.3, 1.0))
	_center_message.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_center_message.add_theme_constant_override("shadow_offset_x", 3)
	_center_message.add_theme_constant_override("shadow_offset_y", 3)
	_center_message.visible = false
	_canvas_layer.add_child(_center_message)

	# --- Crosshair dot ---
	_crosshair = Label.new()
	_crosshair.name = "Crosshair"
	_crosshair.text = "+"
	_crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_crosshair.anchor_left = 0.5
	_crosshair.anchor_top = 0.5
	_crosshair.anchor_right = 0.5
	_crosshair.anchor_bottom = 0.5
	_crosshair.offset_left = -20.0
	_crosshair.offset_right = 20.0
	_crosshair.offset_top = -20.0
	_crosshair.offset_bottom = 20.0
	_crosshair.add_theme_font_size_override("font_size", 32)
	_crosshair.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_canvas_layer.add_child(_crosshair)

	# --- Return to Lobby button (top-right under alive label, shown when mouse unlocked) ---
	_lobby_button = Button.new()
	_lobby_button.name = "ReturnLobbyButton"
	_lobby_button.text = "← LOBBY"
	_lobby_button.anchor_left = 1.0
	_lobby_button.anchor_top = 0.0
	_lobby_button.offset_left = -150.0
	_lobby_button.offset_top = 64.0
	_lobby_button.offset_right = -24.0
	_lobby_button.offset_bottom = 100.0
	var lb_style := StyleBoxFlat.new()
	lb_style.bg_color = Color(0.12, 0.16, 0.24, 0.9)
	lb_style.set_corner_radius_all(8)
	lb_style.border_width_left = 1
	lb_style.border_width_top = 1
	lb_style.border_width_right = 1
	lb_style.border_width_bottom = 1
	lb_style.border_color = Color(0.0, 0.85, 1.0, 0.8)
	_lobby_button.add_theme_stylebox_override("normal", lb_style)
	_lobby_button.add_theme_font_size_override("font_size", 14)
	_lobby_button.add_theme_color_override("font_color", Color.WHITE)
	_lobby_button.pressed.connect(return_to_lobby)
	_lobby_button.visible = false
	_canvas_layer.add_child(_lobby_button)

	# --- Bottom hint ---
	_hint_label = Label.new()
	_hint_label.text = "ESC: Unlock Cursor / Return to Lobby"
	_hint_label.anchor_left = 0.0
	_hint_label.anchor_top = 1.0
	_hint_label.offset_left = 20.0
	_hint_label.offset_top = -34.0
	_hint_label.offset_right = 360.0
	_hint_label.offset_bottom = -10.0
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.65))
	_canvas_layer.add_child(_hint_label)


func _update_countdown_display(seconds_left: int) -> void:
	_countdown_label.text = str(seconds_left)
	round_countdown_tick.emit(seconds_left)

	if seconds_left <= 3:
		_countdown_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.2, 1.0))
	elif seconds_left <= 5:
		_countdown_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.2, 1.0))
	else:
		_countdown_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.6, 1.0))
