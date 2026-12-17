extends CharacterBody3D
class_name Enemy

## ── Signals & Properties ──────────────────────────────────────────────────────
@export var max_health: float = 100.0
@export var aim_turn_speed: float = 5.0
@export var aim_change_interval_min: float = 2.5
@export var aim_change_interval_max: float = 4.5
@export var auto_shoot_shots: int = 1
@export var auto_shoot_interval: float = 0.20

## ── Movement & Random Navigation across Arena ─────────────────────────────────
@export_group("Random Movement")
@export var move_speed: float = 5.2
@export var acceleration: float = 22.0
@export var friction: float = 18.0
@export var gravity: float = 24.0
@export var move_change_interval_min: float = 1.6
@export var move_change_interval_max: float = 3.6

var current_health: float
var can_shoot: bool = false
var can_aim: bool = true
var can_move: bool = true
var player_name: String = ""

var _move_target_pos: Vector3 = Vector3.ZERO
var _move_change_timer: float = 0.0
var _arena: Node = null

# Animation phase timers
var _walk_time: float = 0.0
var _idle_time: float = 0.0

# ── Node references ──────────────────────────────────────────────────────────
@onready var character_mesh: Node3D        = $CharacterMesh
@onready var torso: MeshInstance3D         = $CharacterMesh/Torso
@onready var head_pivot: Node3D            = $CharacterMesh/HeadPivot
@onready var left_arm_pivot: Node3D        = $CharacterMesh/LeftArmPivot
@onready var right_arm_pivot: Node3D       = $CharacterMesh/RightArmPivot
@onready var left_leg_pivot: Node3D        = $CharacterMesh/LeftLegPivot
@onready var right_leg_pivot: Node3D       = $CharacterMesh/RightLegPivot
@onready var left_leg_mesh: MeshInstance3D = $CharacterMesh/LeftLegPivot/LeftLegMesh
@onready var right_leg_mesh: MeshInstance3D = $CharacterMesh/RightLegPivot/RightLegMesh

@onready var gun: Node3D                   = $CharacterMesh/RightArmPivot/GunMount/Gun
@onready var muzzle: Marker3D              = $CharacterMesh/RightArmPivot/GunMount/Gun/Muzzle
@onready var laser_emitter: Marker3D       = $CharacterMesh/RightArmPivot/GunMount/Gun/LaserEmitter
@onready var laser_beam: MeshInstance3D    = $LaserBeam
@onready var laser_dot: Node3D             = $LaserDot

var _bullet_scene: PackedScene = preload("res://Bullet.tscn")
var _player: Node3D = null
var _aim_change_timer: float = 0.0
var _is_dead: bool = false
var _body_hidden: bool = false  # True while enemy body is invisible during countdown

# Aiming targets
var _target_aim_pos: Vector3 = Vector3.ZERO
var _current_aim_pos: Vector3 = Vector3.ZERO

# Muzzle flash visual nodes
var _muzzle_flash_mesh: MeshInstance3D
var _muzzle_flash_light: OmniLight3D

# Roblox R6 BreakJoints limb destruction
var _dying_parts: Array[Dictionary] = []

# ── Appearance Presets for 10 Players ─────────────────────────────────────────
const PLAYER_NAMES: Array[String] = [
	"Player_Two",
	"NoobHunter",
	"BlockyBoi",
	"PixelNinja",
	"RobloxMaster",
	"SpeedyGamer",
	"ShadowShooter",
	"VortexAce",
	"CyberKnight",
	"NeonWarrior"
]

const SHIRT_COLORS: Array[Color] = [
	Color(0.90, 0.15, 0.15), # Bright Crimson
	Color(0.12, 0.50, 0.95), # Royal Blue
	Color(0.15, 0.75, 0.25), # Emerald Green
	Color(0.95, 0.78, 0.05), # Golden Yellow
	Color(0.95, 0.45, 0.08), # Bright Orange
	Color(0.65, 0.18, 0.88), # Deep Purple
	Color(0.08, 0.80, 0.85), # Bright Cyan
	Color(0.92, 0.28, 0.60), # Hot Pink
	Color(0.12, 0.65, 0.55), # Vivid Teal
	Color(0.85, 0.85, 0.90)  # Silver White
]

const PANTS_COLORS: Array[Color] = [
	Color(0.12, 0.14, 0.18), # Dark Slate
	Color(0.10, 0.18, 0.35), # Navy Denim
	Color(0.35, 0.25, 0.15), # Khaki Brown
	Color(0.15, 0.35, 0.65), # Blue Jeans
	Color(0.18, 0.18, 0.20), # Charcoal
	Color(0.15, 0.12, 0.22), # Dark Plum
	Color(0.12, 0.22, 0.25), # Dark Petrol
	Color(0.20, 0.15, 0.20), # Deep Eggplant
	Color(0.10, 0.25, 0.20), # Dark Pine
	Color(0.22, 0.24, 0.28)  # Steel Grey
]


# ══════════════════════════════════════════════════════════════════════════════
#  LIFECYCLE
# ══════════════════════════════════════════════════════════════════════════════

func _ready() -> void:
	add_to_group("enemies")
	add_to_group("damageable")
	current_health = max_health
	_aim_change_timer = randf_range(0.5, 2.0)

	if laser_beam and laser_beam.mesh:
		laser_beam.mesh = laser_beam.mesh.duplicate()

	# Enemies are INVISIBLE during the countdown phase (body hidden)
	# Also, enemies NEVER display a laser beam or dot — player gets no aiming clues!
	_body_hidden = true
	if character_mesh:
		character_mesh.visible = false
	if is_instance_valid(laser_beam):
		laser_beam.visible = false
	if is_instance_valid(laser_dot):
		laser_dot.visible = false
	can_shoot = false
	can_aim = true
	can_move = true
	_walk_time = randf_range(0.0, TAU)
	_idle_time = randf_range(0.0, TAU)
	move_speed = randf_range(4.5, 6.2)
	_move_change_timer = randf_range(0.2, 1.2)

	# Force laser beam material to always be RED
	_force_laser_red()

	_create_muzzle_flash()

	# Connect round lifecycle events
	GameManager.round_countdown_started.connect(_on_round_countdown_started)
	GameManager.timer_stopped.connect(_on_timer_stopped)
	GameManager.shootout_started.connect(_on_shootout_started)
	GameManager.shootout_ended.connect(_on_shootout_ended)


func _force_laser_red() -> void:
	# Force laser beam material to be RED
	if is_instance_valid(laser_beam) and laser_beam.mesh:
		var beam_mat := StandardMaterial3D.new()
		beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.albedo_color = Color(1.0, 0.05, 0.05, 0.85)
		laser_beam.mesh.material = beam_mat

	# Force laser dot material to be RED
	if is_instance_valid(laser_dot):
		for child in laser_dot.get_children():
			if child is MeshInstance3D and child.mesh:
				var dot_mat := StandardMaterial3D.new()
				dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				dot_mat.albedo_color = Color(1.0, 0.15, 0.15, 1.0)
				child.mesh.material = dot_mat


func _create_muzzle_flash() -> void:
	if not is_instance_valid(muzzle):
		return

	_muzzle_flash_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.24
	var mat := StandardMaterial3D.new()
	mat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.4, 0.2, 1.0)
	sphere.material = mat
	_muzzle_flash_mesh.mesh = sphere
	_muzzle_flash_mesh.visible = false
	muzzle.add_child(_muzzle_flash_mesh)

	_muzzle_flash_light = OmniLight3D.new()
	_muzzle_flash_light.light_color = Color(1.0, 0.45, 0.2, 1.0)
	_muzzle_flash_light.light_energy = 4.5
	_muzzle_flash_light.omni_range = 3.5
	_muzzle_flash_light.visible = false
	muzzle.add_child(_muzzle_flash_light)


## Configure unique Roblox avatar profile and nametag for this enemy
func setup_player_profile(index: int) -> void:
	player_name = PLAYER_NAMES[index % PLAYER_NAMES.size()]

	if torso:
		var shirt_mat := StandardMaterial3D.new()
		shirt_mat.albedo_color = SHIRT_COLORS[index % SHIRT_COLORS.size()]
		shirt_mat.metallic = 0.05
		shirt_mat.roughness = 0.35
		torso.set_surface_override_material(0, shirt_mat)

	if left_leg_mesh and right_leg_mesh:
		var pants_mat := StandardMaterial3D.new()
		pants_mat.albedo_color = PANTS_COLORS[index % PANTS_COLORS.size()]
		pants_mat.metallic = 0.05
		pants_mat.roughness = 0.35
		left_leg_mesh.set_surface_override_material(0, pants_mat)
		right_leg_mesh.set_surface_override_material(0, pants_mat)

	_create_nametag(player_name)
	_pick_new_random_target()


func _create_nametag(name_str: String) -> void:
	var existing := get_node_or_null("Nametag")
	if is_instance_valid(existing):
		existing.queue_free()

	var nametag := Label3D.new()
	nametag.name = "Nametag"
	nametag.text = name_str
	nametag.position = Vector3(0.0, 2.3, 0.0)
	nametag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nametag.pixel_size = 0.005
	nametag.font_size = 32
	nametag.outline_render_priority = 1
	nametag.outline_size = 8
	nametag.modulate = Color(1.0, 1.0, 1.0, 0.95)
	nametag.outline_modulate = Color(0.0, 0.0, 0.0, 0.9)
	add_child(nametag)
	# Hide nametag too if body is hidden during countdown
	if _body_hidden:
		nametag.visible = false


# ══════════════════════════════════════════════════════════════════════════════
#  PHYSICS & AIMING
# ══════════════════════════════════════════════════════════════════════════════

func _physics_process(delta: float) -> void:
	if _is_dead:
		_update_death_physics(delta)
		return

	_find_player()
	var target_body_y: float = global_position.y + 1.25

	# 1. Random movement across the arena
	_update_movement(delta)

	# 2. Random aiming
	if can_aim:
		_aim_change_timer -= delta
		if _aim_change_timer <= 0.0 or _target_aim_pos == Vector3.ZERO:
			_aim_change_timer = randf_range(aim_change_interval_min, aim_change_interval_max)
			_pick_new_random_target()

		_enforce_not_on_me()

		if _current_aim_pos == Vector3.ZERO:
			_current_aim_pos = _target_aim_pos
		else:
			_current_aim_pos = _current_aim_pos.lerp(_target_aim_pos, minf(aim_turn_speed * delta, 1.0))

	_current_aim_pos.y = target_body_y
	_aim_at_target(_current_aim_pos, delta)
	_update_laser_sight(_current_aim_pos)

	# 3. Procedural walking animations
	_update_roblox_animations(delta)


func _find_arena() -> Node:
	if not is_instance_valid(_arena):
		var root := get_tree().current_scene
		if is_instance_valid(root):
			if root.name == "Arena" or root is Arena:
				_arena = root
			else:
				for child in root.get_children():
					if child.name == "Arena" or child is Arena:
						_arena = child
						break
	return _arena


func _pick_new_move_destination() -> void:
	_move_change_timer = randf_range(move_change_interval_min, move_change_interval_max)
	var arena_node := _find_arena()
	var max_r: float = 13.5
	if is_instance_valid(arena_node) and "current_radius" in arena_node:
		max_r = maxf(arena_node.current_radius - 2.5, 2.5)

	# Pick random position distributed all across the circular arena floor
	var angle := randf_range(-PI, PI)
	var r := sqrt(randf()) * max_r
	_move_target_pos = Vector3(sin(angle) * r, global_position.y, cos(angle) * r)


func _update_movement(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	if not can_move:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	_move_change_timer -= delta
	if _move_change_timer <= 0.0 or _move_target_pos == Vector3.ZERO:
		_pick_new_move_destination()

	var to_target := _move_target_pos - global_position
	to_target.y = 0.0
	var dist := to_target.length()

	if dist > 0.5:
		var wish_dir := to_target.normalized()
		var target_vx := wish_dir.x * move_speed
		var target_vz := wish_dir.z * move_speed
		velocity.x = move_toward(velocity.x, target_vx, acceleration * delta)
		velocity.z = move_toward(velocity.z, target_vz, acceleration * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, friction * delta)
		if _move_change_timer > 0.6:
			_move_change_timer = randf_range(0.1, 0.5)

	move_and_slide()

	# Arena boundary clamp
	var arena_node := _find_arena()
	var max_r: float = 14.5
	if is_instance_valid(arena_node) and "current_radius" in arena_node:
		max_r = maxf(arena_node.current_radius - 1.2, 2.0)

	var xz := Vector2(global_position.x, global_position.z)
	if xz.length() > max_r:
		var clamped := xz.normalized() * max_r
		global_position.x = clamped.x
		global_position.z = clamped.y
		velocity.x *= -0.5
		velocity.z *= -0.5
		_pick_new_move_destination()


func _update_roblox_animations(delta: float) -> void:
	if not is_instance_valid(left_leg_pivot) or not is_instance_valid(right_leg_pivot):
		return

	var horizontal_speed := Vector2(velocity.x, velocity.z).length()

	if horizontal_speed > 0.3 and can_move:
		_walk_time += delta * horizontal_speed * 1.75
		var leg_swing := sin(_walk_time) * 0.65
		left_leg_pivot.rotation.x = leg_swing
		right_leg_pivot.rotation.x = -leg_swing
		if is_instance_valid(left_arm_pivot):
			left_arm_pivot.rotation.x = -leg_swing * 0.75

		var step_bounce := absf(sin(_walk_time * 2.0)) * 0.03
		if is_instance_valid(torso):
			torso.position.y = 1.14 + step_bounce
		if is_instance_valid(head_pivot):
			head_pivot.position.y = 1.52 + step_bounce * 0.5
	else:
		_idle_time += delta * 2.5
		left_leg_pivot.rotation.x = lerp_angle(left_leg_pivot.rotation.x, 0.0, 10.0 * delta)
		right_leg_pivot.rotation.x = lerp_angle(right_leg_pivot.rotation.x, 0.0, 10.0 * delta)
		if is_instance_valid(left_arm_pivot):
			left_arm_pivot.rotation.x = lerp_angle(
				left_arm_pivot.rotation.x, sin(_idle_time) * 0.04, 6.0 * delta
			)
		var breath_bob := sin(_idle_time) * 0.008
		if is_instance_valid(torso):
			torso.position.y = lerpf(torso.position.y, 1.14 + breath_bob, 6.0 * delta)
		if is_instance_valid(head_pivot):
			head_pivot.position.y = lerpf(head_pivot.position.y, 1.52 + breath_bob * 0.5, 6.0 * delta)


func _on_round_countdown_started(_round_number: int) -> void:
	if _is_dead:
		return
	# Reset for the new round: hide body & nametag, re-enable aiming & random movement
	_body_hidden = true
	if character_mesh:
		character_mesh.visible = false
	var nametag := get_node_or_null("Nametag")
	if is_instance_valid(nametag):
		nametag.visible = false
	if is_instance_valid(laser_beam):
		laser_beam.visible = false
	if is_instance_valid(laser_dot):
		laser_dot.visible = false
	can_aim = true
	can_move = true
	can_shoot = false
	_aim_change_timer = randf_range(aim_change_interval_min, aim_change_interval_max)
	_move_change_timer = randf_range(0.2, 1.0)
	_pick_new_random_target()
	_pick_new_move_destination()


func _on_timer_stopped() -> void:
	# Timer stops: FREEZE MOVEMENT AND AIM IN PLACE! REVEAL BODY!
	can_move = false
	can_aim = false
	velocity = Vector3.ZERO
	_target_aim_pos = _current_aim_pos
	_body_hidden = false
	if character_mesh:
		character_mesh.visible = true
	# Also show nametag
	var nametag := get_node_or_null("Nametag")
	if is_instance_valid(nametag):
		nametag.visible = true
	print("[Enemy %s] Aim & position frozen at: %s — NOW VISIBLE!" % [player_name, str(global_position)])


func _on_shootout_started() -> void:
	if _is_dead or not visible:
		return
	# Automatic shootout in Bird's Eye View!
	_auto_shoot_volley()


func _on_shootout_ended() -> void:
	if not _is_dead and visible:
		_play_victory_animation()


func _find_player() -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")


func _pick_new_random_target() -> void:
	_find_player()
	var player_pos := Vector3.ZERO
	if is_instance_valid(_player):
		player_pos = _player.global_position

	var my_pos := global_position
	var to_player := Vector3(player_pos.x - my_pos.x, 0.0, player_pos.z - my_pos.z)
	var angle_to_player: float = 0.0
	if to_player.length() > 0.01:
		angle_to_player = atan2(to_player.x, to_player.z)

	var min_buffer: float = deg_to_rad(50.0)
	var safe_arc: float = TAU - 2.0 * min_buffer
	var offset: float = min_buffer + randf() * safe_arc
	var chosen_angle: float = wrapf(angle_to_player + offset, -PI, PI)

	# 35% chance to aim toward another enemy
	if randf() < 0.35:
		var enemies := get_tree().get_nodes_in_group("enemies")
		var valid_candidates: Array[Node3D] = []
		for e in enemies:
			if e == self or not is_instance_valid(e) or not e.is_inside_tree() or e.is_queued_for_deletion():
				continue
			var to_e: Vector3 = e.global_position - my_pos
			to_e.y = 0.0
			var angle_to_e: float = atan2(to_e.x, to_e.z)
			var angle_diff: float = absf(wrapf(angle_to_e - angle_to_player, -PI, PI))
			if angle_diff >= min_buffer:
				valid_candidates.append(e)

		if not valid_candidates.is_empty():
			var target_e: Node3D = valid_candidates[randi() % valid_candidates.size()]
			var to_cand: Vector3 = target_e.global_position - my_pos
			chosen_angle = atan2(to_cand.x, to_cand.z)

	var aim_dir := Vector3(sin(chosen_angle), 0.0, cos(chosen_angle)).normalized()
	var body_y: float = global_position.y + 1.25
	_target_aim_pos = global_position + aim_dir * 35.0
	_target_aim_pos.y = body_y


func _enforce_not_on_me() -> void:
	if not is_instance_valid(_player):
		return
	var my_pos := global_position
	var player_pos := _player.global_position
	var to_player := Vector3(player_pos.x - my_pos.x, 0.0, player_pos.z - my_pos.z)
	if to_player.length() < 0.1:
		return

	var current_aim_dir := Vector3(_current_aim_pos.x - my_pos.x, 0.0, _current_aim_pos.z - my_pos.z).normalized()
	var angle_diff := current_aim_dir.angle_to(to_player.normalized())
	if angle_diff < deg_to_rad(40.0):
		_pick_new_random_target()
		_current_aim_pos = _target_aim_pos


func _aim_at_target(target_pos: Vector3, delta: float) -> void:
	var mesh_origin := character_mesh.global_position
	var flat_target := Vector3(target_pos.x, mesh_origin.y, target_pos.z)
	if flat_target.distance_squared_to(mesh_origin) > 0.05:
		var desired := character_mesh.global_transform.looking_at(flat_target, Vector3.UP)
		var blend := 35.0 if not can_aim else 10.0
		character_mesh.global_transform.basis = character_mesh.global_transform.basis.slerp(
			desired.basis, minf(blend * delta, 1.0)
		).orthonormalized()

	right_arm_pivot.rotation.x = -PI * 0.5


func _update_laser_sight(target_pos: Vector3) -> void:
	# ENEMIES NEVER SHOW THEIR LASER — no clues for the player!
	if is_instance_valid(laser_beam):
		laser_beam.visible = false
	if is_instance_valid(laser_dot):
		laser_dot.visible = false


# ══════════════════════════════════════════════════════════════════════════════
#  AUTOMATIC SHOOTOUT & ANIMATIONS
# ══════════════════════════════════════════════════════════════════════════════

func _auto_shoot_volley() -> void:
	# Slight stagger per enemy so shots feel varied
	var stagger := randf_range(0.04, 0.24)
	await get_tree().create_timer(stagger).timeout

	# Fire only ONE shot
	if not _is_dead and visible:
		_fire_at(_current_aim_pos)
		_play_shoot_animation()


func _fire_at(target_pos: Vector3) -> void:
	if not is_instance_valid(muzzle):
		return

	var spawn_pos := muzzle.global_position
	var base_dir := (target_pos - spawn_pos)
	base_dir.y = 0.0
	if base_dir.length_squared() < 0.001:
		base_dir = -character_mesh.global_transform.basis.z
		base_dir.y = 0.0
	base_dir = base_dir.normalized()

	var scene := get_tree().current_scene
	if not is_instance_valid(scene):
		return

	var spread_angles := GameManager.get_bullet_spread_angles()
	for angle in spread_angles:
		var bullet: Area3D = _bullet_scene.instantiate()
		var shoot_dir := base_dir.rotated(Vector3.UP, angle).normalized()
		bullet.direction = shoot_dir
		bullet.shooter = self

		scene.add_child(bullet)
		bullet.global_position = spawn_pos
		if shoot_dir.length_squared() > 0.001:
			var up_vec := Vector3.UP
			if absf(shoot_dir.dot(Vector3.UP)) > 0.98:
				up_vec = Vector3.RIGHT
			bullet.look_at(spawn_pos + shoot_dir, up_vec)


func _play_shoot_animation() -> void:
	if is_instance_valid(_muzzle_flash_mesh):
		_muzzle_flash_mesh.visible = true
	if is_instance_valid(_muzzle_flash_light):
		_muzzle_flash_light.visible = true

	var tween := create_tween().set_parallel(true)
	gun.position.z += 0.12
	right_arm_pivot.rotation.x -= 0.15
	torso.position.z += 0.03

	tween.tween_property(gun, "position:z", 0.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(right_arm_pivot, "rotation:x", -PI * 0.5, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(torso, "position:z", 0.0, 0.12)

	get_tree().create_timer(0.05).timeout.connect(func():
		if is_instance_valid(_muzzle_flash_mesh):
			_muzzle_flash_mesh.visible = false
		if is_instance_valid(_muzzle_flash_light):
			_muzzle_flash_light.visible = false
	)


func _play_victory_animation() -> void:
	var tween := create_tween()
	left_arm_pivot.rotation.x = -PI * 0.75
	right_arm_pivot.rotation.x = -PI * 0.75

	tween.tween_property(character_mesh, "position:y", 0.35, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(character_mesh, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


# ══════════════════════════════════════════════════════════════════════════════
#  DAMAGE & ROBLOX R6 BREAKJOINTS DYING ANIMATION
# ══════════════════════════════════════════════════════════════════════════════

func take_damage(amount: float) -> void:
	if _is_dead:
		return
	current_health -= amount
	if current_health <= 0.0:
		die()


func die() -> void:
	if _is_dead:
		return
	_is_dead = true
	can_move = false
	velocity = Vector3.ZERO

	if is_instance_valid(laser_beam):
		laser_beam.visible = false
	if is_instance_valid(laser_dot):
		laser_dot.visible = false

	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if is_instance_valid(col):
		col.set_deferred("disabled", true)

	var nametag := get_node_or_null("Nametag")
	if is_instance_valid(nametag):
		nametag.visible = false

	_start_break_joints_death()

	# Remove after animation finishes
	await get_tree().create_timer(1.8).timeout
	GameManager.notify_enemy_died()
	queue_free()


func _start_break_joints_death() -> void:
	_dying_parts.clear()

	var parts_to_scatter: Array[Node3D] = [
		head_pivot,
		torso,
		left_arm_pivot,
		right_arm_pivot,
		left_leg_pivot,
		right_leg_pivot
	]

	for part in parts_to_scatter:
		if is_instance_valid(part):
			_dying_parts.append({
				"node": part,
				"velocity": Vector3(
					randf_range(-3.5, 3.5),
					randf_range(3.0, 6.0),
					randf_range(-3.5, 3.5)
				),
				"angular_vel": Vector3(
					randf_range(-8.0, 8.0),
					randf_range(-8.0, 8.0),
					randf_range(-8.0, 8.0)
				)
			})


func _update_death_physics(delta: float) -> void:
	for part_data in _dying_parts:
		var node: Node3D = part_data["node"]
		if not is_instance_valid(node):
			continue

		var vel: Vector3 = part_data["velocity"]
		var ang_vel: Vector3 = part_data["angular_vel"]

		vel.y -= 14.0 * delta
		node.position += vel * delta

		node.rotate_x(ang_vel.x * delta)
		node.rotate_y(ang_vel.y * delta)
		node.rotate_z(ang_vel.z * delta)

		if node.global_position.y < 0.2:
			node.global_position.y = 0.2
			vel.y = -vel.y * 0.35
			vel.x *= 0.75
			vel.z *= 0.75
			ang_vel *= 0.7

		part_data["velocity"] = vel
		part_data["angular_vel"] = ang_vel
