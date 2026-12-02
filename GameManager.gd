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

var current_round: int = 0
var is_countdown_active: bool = false
var is_shootout_active: bool = false
var is_round_active: bool = false

var _countdown_timer: float = 0.0

# UI References
var _canvas_layer: CanvasLayer
var _countdown_label: Label
var _round_label: Label
var _phase_label: Label
var _center_message: Label
var _crosshair: Label
var _alive_label: Label


func _ready() -> void:
	_build_ui()
	await get_tree().create_timer(0.6).timeout
	start_new_round()


func _process(delta: float) -> void:
	if is_countdown_active:
		_countdown_timer -= delta
		var secs_left: int = ceili(_countdown_timer)
		secs_left = max(secs_left, 0)
		_update_countdown_display(secs_left)

		if _countdown_timer <= 0.0:
			is_countdown_active = false
			_on_countdown_finished()

	_update_alive_count()


# ══════════════════════════════════════════════════════════════════════════════
#  ROUND FLOW ORCHESTRATION
# ══════════════════════════════════════════════════════════════════════════════

func start_new_round() -> void:
	current_round += 1
	is_round_active = false
	is_shootout_active = false

	print("[GameManager] Starting Round %d" % current_round)

	# 1. Restore Player third-person camera
	var arena := _find_arena()
	if arena:
		arena.set_bird_eye_active(false)

	# 2. Update UI
	_round_label.text = "ROUND %d" % current_round
	_round_label.visible = true
	_phase_label.text = "PHASE: AIM & TAKE POSITION"
	_phase_label.visible = true
	_crosshair.visible = true

	_center_message.text = "TAKE YOUR AIM!"
	_center_message.visible = true
	get_tree().create_timer(2.0).timeout.connect(func():
		if is_countdown_active:
			_center_message.visible = false
	)

	# 3. Start countdown
	is_countdown_active = true
	_countdown_timer = float(countdown_seconds)
	_countdown_label.visible = true
	_countdown_label.text = str(countdown_seconds)

	round_countdown_started.emit(current_round)


func _on_countdown_finished() -> void:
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

	# 4. Automatic shootout phase begins!
	_start_shootout_phase()


func _start_shootout_phase() -> void:
	is_shootout_active = true
	_phase_label.text = "PHASE: AUTOMATIC SHOOTOUT"
	_center_message.text = "FIRE!"

	print("[GameManager] Shootout started — everyone fires automatically where aimed!")
	shootout_started.emit()

	# Wait for shootout duration (bullets fly and resolve)
	await get_tree().create_timer(shootout_duration).timeout

	_center_message.visible = false
	is_shootout_active = false
	shootout_ended.emit()
	print("[GameManager] Shootout ended.")

	# 5. Round resolution & Arena Shrinking
	_resolve_round_and_shrink()


func _resolve_round_and_shrink() -> void:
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
		_center_message.text = "VICTORY ROYALE!\nYOU ARE THE LAST ONE STANDING!"
		_center_message.visible = true
		_phase_label.text = "MATCH WON - VICTORY!"
		round_ended.emit(current_round)
		await get_tree().create_timer(4.5).timeout
		_restart_match()
		return
	elif not player_alive:
		_center_message.text = "ELIMINATED!\nBETTER LUCK NEXT TIME"
		_center_message.visible = true
		_phase_label.text = "MATCH OVER - DEFEAT"
		round_ended.emit(current_round)
		await get_tree().create_timer(4.5).timeout
		_restart_match()
		return
	else:
		_center_message.text = "ROUND %d SURVIVED!\n%d ENEMIES REMAIN" % [current_round, alive_enemies_count]
		_center_message.visible = true
		round_ended.emit(current_round)
		await get_tree().create_timer(resolution_delay).timeout
		_shrink_arena_for_next_round()


func _restart_match() -> void:
	print("[GameManager] Restarting fresh match with 10 players...")
	current_round = 0
	_center_message.visible = false
	_phase_label.text = "PHASE: AIM & TAKE POSITION"
	var arena := _find_arena()
	if arena:
		arena.reset_match()
	start_new_round()


func _shrink_arena_for_next_round() -> void:
	var arena := _find_arena()
	if arena:
		_phase_label.text = "PHASE: ARENA SHRINKING"
		_center_message.text = "ARENA SHRINKING!"
		arena.shrink_platform()
		# Wait for shrink duration
		await get_tree().create_timer(arena.shrink_duration + 0.6).timeout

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
	_round_label.offset_right = 350.0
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


func _update_countdown_display(seconds_left: int) -> void:
	_countdown_label.text = str(seconds_left)
	round_countdown_tick.emit(seconds_left)

	if seconds_left <= 3:
		_countdown_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.2, 1.0))
	elif seconds_left <= 5:
		_countdown_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.2, 1.0))
	else:
		_countdown_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.6, 1.0))
