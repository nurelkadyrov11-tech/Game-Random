extends CharacterBody3D
class_name Player

## ── Movement ──────────────────────────────────────────────────────────────────
@export_group("Movement")
@export var speed: float = 7.5
@export var acceleration: float = 14.0
@export var friction: float = 16.0
@export var jump_velocity: float = 5.5
@export var gravity: float = 12.0

## ── Camera & Aiming ──────────────────────────────────────────────────────────
@export_group("Camera & Aiming")
@export var mouse_sensitivity: float = 0.003
@export var min_pitch: float = deg_to_rad(-60.0)
@export var max_pitch: float = deg_to_rad(60.0)
@export var body_turn_speed: float = 20.0
@export var max_aim_distance: float = 1000.0

## ── Shooting & Health ────────────────────────────────────────────────────────
@export_group("Shooting & Health")
@export var max_health: float = 100.0
@export var auto_shoot_shots: int = 1
@export var auto_shoot_interval: float = 0.18

var current_health: float = 100.0
var can_move: bool = true   ## Can move during countdown; locked when timer stops
var can_aim: bool = true    ## Can aim during countdown; LOCKED when timer stops
var can_shoot: bool = false ## Controlled by GameManager shootout phase

# ── Node references ──────────────────────────────────────────────────────────
@onready var camera_pivot: Node3D       = $CameraPivot
@onready var spring_arm: SpringArm3D    = $CameraPivot/SpringArm3D
@onready var camera: Camera3D           = $CameraPivot/SpringArm3D/Camera3D
@onready var aim_raycast: RayCast3D     = $CameraPivot/SpringArm3D/Camera3D/AimRayCast3D

@onready var character_mesh: Node3D     = $CharacterMesh
@onready var torso: MeshInstance3D      = $CharacterMesh/Torso
@onready var head_pivot: Node3D         = $CharacterMesh/HeadPivot
@onready var left_arm_pivot: Node3D     = $CharacterMesh/LeftArmPivot
@onready var right_arm_pivot: Node3D    = $CharacterMesh/RightArmPivot
@onready var left_leg_pivot: Node3D     = $CharacterMesh/LeftLegPivot
@onready var right_leg_pivot: Node3D    = $CharacterMesh/RightLegPivot

@onready var gun: Node3D                = $CharacterMesh/Gun
@onready var muzzle: Marker3D           = $CharacterMesh/Gun/Muzzle
@onready var laser_emitter: Marker3D    = $CharacterMesh/Gun/LaserEmitter

@onready var laser_beam: MeshInstance3D = $LaserBeam
@onready var laser_dot: Node3D          = $LaserDot

# ── Internal state ───────────────────────────────────────────────────────────
var _bullet_scene: PackedScene = preload("res://Bullet.tscn")
var _aim_point: Vector3 = Vector3.ZERO
var _locked_aim_point: Vector3 = Vector3.ZERO
var _laser_hit_point: Vector3 = Vector3.ZERO
var _spawn_position: Vector3 = Vector3.ZERO
var _is_dead: bool = false

# Procedural Roblox animation timers
var _walk_time: float = 0.0
var _idle_time: float = 0.0

# Muzzle flash visual nodes
var _muzzle_flash_mesh: MeshInstance3D
var _muzzle_flash_light: OmniLight3D

# Roblox R6 BreakJoints limb destruction & restoration
var _initial_part_transforms: Dictionary = {}
var _dying_parts: Array[Dictionary] = []


# ══════════════════════════════════════════════════════════════════════════════
#  LIFECYCLE
# ══════════════════════════════════════════════════════════════════════════════

func _ready() -> void:
	add_to_group("player")
	add_to_group("damageable")
	current_health = max_health
	_spawn_position = global_position

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	aim_raycast.target_position = Vector3(0.0, 0.0, -max_aim_distance)
	spring_arm.rotation.x = deg_to_rad(-28.0)

	if laser_beam and laser_beam.mesh:
		laser_beam.mesh = laser_beam.mesh.duplicate()

	_force_laser_red()
	_apply_profile_cosmetics()

	_save_initial_transforms()
	_create_muzzle_flash()

	# Connect round lifecycle events
	GameManager.round_countdown_started.connect(_on_round_countdown_started)
	GameManager.timer_stopped.connect(_on_timer_stopped)
	GameManager.shootout_started.connect(_on_shootout_started)
	GameManager.shootout_ended.connect(_on_shootout_ended)


func _force_laser_red() -> void:
	# Force laser beam material to be pure unshaded RED
	if is_instance_valid(laser_beam) and laser_beam.mesh:
		var beam_mat := StandardMaterial3D.new()
		beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.albedo_color = Color(1.0, 0.05, 0.05, 0.85)
		laser_beam.mesh.material = beam_mat

	# Force laser dot material to be pure unshaded RED
	if is_instance_valid(laser_dot):
		for child in laser_dot.get_children():
			if child is MeshInstance3D and child.mesh:
				var dot_mat := StandardMaterial3D.new()
				dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				dot_mat.albedo_color = Color(1.0, 0.1, 0.1, 1.0)
				child.mesh = child.mesh.duplicate()
				child.mesh.material = dot_mat


func _apply_profile_cosmetics() -> void:
	if not UserProfile:
		return

	var costume: Dictionary = UserProfile.get_active_costume_data()
	var skin_col: Color = costume.get("skin_color", Color(1.0, 0.84, 0.0))
	var shirt_col: Color = costume.get("shirt_color", Color(0.05, 0.42, 0.78))
	var pants_col: Color = costume.get("pants_color", Color(0.16, 0.54, 0.26))

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = skin_col
	skin_mat.metallic = 0.05
	skin_mat.roughness = 0.35

	var head := get_node_or_null("CharacterMesh/HeadPivot/Head") as MeshInstance3D
	if head:
		head.material_override = skin_mat
	var stud := get_node_or_null("CharacterMesh/HeadPivot/HeadStud") as MeshInstance3D
	if stud:
		stud.material_override = skin_mat
	var left_arm := get_node_or_null("CharacterMesh/LeftArmPivot/LeftArmMesh") as MeshInstance3D
	if left_arm:
		left_arm.material_override = skin_mat
	var right_arm := get_node_or_null("CharacterMesh/RightArmPivot/RightArmMesh") as MeshInstance3D
	if right_arm:
		right_arm.material_override = skin_mat

	var shirt_mat := StandardMaterial3D.new()
	shirt_mat.albedo_color = shirt_col
	shirt_mat.metallic = 0.08
	shirt_mat.roughness = 0.35
	if is_instance_valid(torso):
		torso.material_override = shirt_mat

	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = pants_col
	pants_mat.metallic = 0.05
	pants_mat.roughness = 0.35
	var left_leg := get_node_or_null("CharacterMesh/LeftLegPivot/LeftLegMesh") as MeshInstance3D
	if left_leg:
		left_leg.material_override = pants_mat
	var right_leg := get_node_or_null("CharacterMesh/RightLegPivot/RightLegMesh") as MeshInstance3D
	if right_leg:
		right_leg.material_override = pants_mat

	# Gun skin & laser color
	var gun_skin: Dictionary = UserProfile.get_active_gun_skin_data()
	var gun_body_col: Color = gun_skin.get("gun_body_color", Color(0.14, 0.15, 0.18))
	var gun_accent_col: Color = gun_skin.get("gun_accent_color", Color(1.0, 0.15, 0.15))
	var laser_col: Color = gun_skin.get("laser_color", Color(1.0, 0.05, 0.05, 0.85))

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = gun_body_col
	body_mat.metallic = 0.85
	body_mat.roughness = 0.3
	for part_name in ["Receiver", "Grip", "MuzzleBrake", "LaserModule"]:
		var part := get_node_or_null("CharacterMesh/Gun/" + part_name) as MeshInstance3D
		if part:
			part.material_override = body_mat

	var mag_mat := StandardMaterial3D.new()
	mag_mat.albedo_color = gun_accent_col
	mag_mat.emission_enabled = true
	mag_mat.emission = gun_accent_col
	mag_mat.emission_energy_multiplier = 2.0
	var mag := get_node_or_null("CharacterMesh/Gun/Magazine") as MeshInstance3D
	if mag:
		mag.material_override = mag_mat

	var lens := get_node_or_null("CharacterMesh/Gun/LaserLens") as MeshInstance3D
	if lens:
		lens.material_override = mag_mat

	if is_instance_valid(laser_beam) and laser_beam.mesh:
		var beam_mat := StandardMaterial3D.new()
		beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.albedo_color = Color(laser_col.r, laser_col.g, laser_col.b, 0.85)
		laser_beam.mesh.material = beam_mat

	if is_instance_valid(laser_dot):
		for child in laser_dot.get_children():
			if child is MeshInstance3D and child.mesh:
				var dot_mat := StandardMaterial3D.new()
				dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				dot_mat.albedo_color = Color(laser_col.r, laser_col.g, laser_col.b, 1.0)
				child.mesh.material = dot_mat
			elif child is OmniLight3D:
				child.light_color = Color(laser_col.r, laser_col.g, laser_col.b, 1.0)


func _save_initial_transforms() -> void:
	_initial_part_transforms[torso] = torso.transform
	_initial_part_transforms[head_pivot] = head_pivot.transform
	_initial_part_transforms[left_arm_pivot] = left_arm_pivot.transform
	_initial_part_transforms[right_arm_pivot] = right_arm_pivot.transform
	_initial_part_transforms[left_leg_pivot] = left_leg_pivot.transform
	_initial_part_transforms[right_leg_pivot] = right_leg_pivot.transform
	if is_instance_valid(gun):
		_initial_part_transforms[gun] = gun.transform


func _create_muzzle_flash() -> void:
	if not is_instance_valid(muzzle):
		return

	# Flash star mesh
	_muzzle_flash_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.24
	var mat := StandardMaterial3D.new()
	mat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.95, 0.3, 1.0)
	sphere.material = mat
	_muzzle_flash_mesh.mesh = sphere
	_muzzle_flash_mesh.visible = false
	muzzle.add_child(_muzzle_flash_mesh)

	# Flash light
	_muzzle_flash_light = OmniLight3D.new()
	_muzzle_flash_light.light_color = Color(1.0, 0.85, 0.2, 1.0)
	_muzzle_flash_light.light_energy = 4.5
	_muzzle_flash_light.omni_range = 3.5
	_muzzle_flash_light.visible = false
	muzzle.add_child(_muzzle_flash_light)


# ══════════════════════════════════════════════════════════════════════════════
#  ROUND STATE SIGNALS
# ══════════════════════════════════════════════════════════════════════════════

func _on_round_countdown_started(_round_num: int) -> void:
	prepare_for_round()


func _on_timer_stopped() -> void:
	# Timer stops: YOU CANNOT AIM ANYMORE, YOU CANNOT MOVE
	can_aim = false
	can_move = false
	velocity = Vector3.ZERO

	# Lock aim point firmly in place
	if _laser_hit_point != Vector3.ZERO:
		_locked_aim_point = _laser_hit_point
	else:
		_locked_aim_point = _aim_point

	print("[Player] Timer stopped — aim permanently locked at: ", _locked_aim_point)


func _on_shootout_started() -> void:
	# In Bird's Eye View, shoot automatically where you aimed!
	if _is_dead:
		return
	_auto_shoot_volley()


func _on_shootout_ended() -> void:
	if not _is_dead:
		_play_victory_animation()


## Prepare player for a new round: restore limbs, health, and enable aiming/moving
func prepare_for_round() -> void:
	_is_dead = false
	_dying_parts.clear()
	current_health = max_health
	can_move = true
	can_aim = true
	can_shoot = false
	velocity = Vector3.ZERO

	# Restore all body parts to their original transforms
	for part: Node3D in _initial_part_transforms:
		if is_instance_valid(part):
			part.transform = _initial_part_transforms[part]
			part.visible = true

	# Restore collision shape
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if is_instance_valid(col):
		col.set_deferred("disabled", false)

	# Restore laser beam
	if is_instance_valid(laser_beam):
		laser_beam.visible = true
	if is_instance_valid(laser_dot):
		laser_dot.visible = true

	# Keep player inside safe platform boundary
	var flat_pos := Vector2(global_position.x, global_position.z)
	var arena := GameManager._find_arena()
	var max_r := 12.0
	if arena:
		max_r = maxf(arena.current_radius - 2.5, 3.0)
	if flat_pos.length() > max_r or global_position.y < -0.5:
		var clamped := flat_pos.normalized() * max_r * 0.7
		global_position = Vector3(clamped.x, 0.1, clamped.y)


# ══════════════════════════════════════════════════════════════════════════════
#  INPUT & PROCESSING
# ══════════════════════════════════════════════════════════════════════════════

func _unhandled_input(event: InputEvent) -> void:
	# When timer stops, mouse look is completely disabled!
	if can_aim:
		_handle_mouse_look(event)
	_handle_mouse_toggle(event)


func _physics_process(delta: float) -> void:
	if _is_dead:
		_update_death_physics(delta)
		return

	_apply_gravity(delta)
	_handle_movement(delta)

	if can_aim:
		_update_aim_point()
	else:
		# Keep locked aim point
		_aim_point = _locked_aim_point

	_aim_body_and_gun(delta)
	_update_laser_sight()
	_update_roblox_animations(delta)
	move_and_slide()


# ══════════════════════════════════════════════════════════════════════════════
#  CAMERA & AIMING
# ══════════════════════════════════════════════════════════════════════════════

func _handle_mouse_look(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion):
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	# Yaw – rotate camera pivot freely around world Y
	camera_pivot.rotate_y(-event.relative.x * mouse_sensitivity)

	# Pitch – adjust viewing elevation smoothly
	spring_arm.rotate_x(-event.relative.y * mouse_sensitivity)
	spring_arm.rotation.x = clampf(spring_arm.rotation.x, min_pitch, max_pitch)


func _handle_mouse_toggle(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _update_aim_point() -> void:
	var body_y: float = global_position.y + 1.25

	# Horizontal aim direction from camera orientation
	var cam_forward := -camera.global_transform.basis.z
	var horiz_dir := Vector3(cam_forward.x, 0.0, cam_forward.z).normalized()
	if horiz_dir.length_squared() < 0.001:
		horiz_dir = -character_mesh.global_transform.basis.z

	_aim_point = Vector3(
		global_position.x + horiz_dir.x * max_aim_distance,
		body_y,
		global_position.z + horiz_dir.z * max_aim_distance
	)


func _aim_body_and_gun(delta: float) -> void:
	var body_y: float = global_position.y + 1.25

	# 1. Rotate CharacterMesh (yaw only) toward aim target
	var mesh_origin := character_mesh.global_position
	var flat_target := Vector3(_aim_point.x, mesh_origin.y, _aim_point.z)

	if flat_target.distance_squared_to(mesh_origin) > 0.01:
		var desired := character_mesh.global_transform.looking_at(flat_target, Vector3.UP)
		var blend_speed := body_turn_speed if can_aim else 35.0
		var blended := character_mesh.global_transform.basis.slerp(
			desired.basis, minf(blend_speed * delta, 1.0)
		).orthonormalized()
		character_mesh.global_transform.basis = blended

	# 2. Position Right Arm & Gun at level body height
	right_arm_pivot.rotation.x = PI * 0.5

	var hand_pos := right_arm_pivot.global_transform * Vector3(0.0, -0.72, 0.0)
	gun.global_position = Vector3(hand_pos.x, body_y, hand_pos.z)

	if gun.global_position.distance_squared_to(_aim_point) > 0.05:
		var desired_gun := gun.global_transform.looking_at(_aim_point, Vector3.UP)
		var blend_speed := body_turn_speed if can_aim else 35.0
		gun.global_transform.basis = gun.global_transform.basis.slerp(
			desired_gun.basis, minf(blend_speed * delta, 1.0)
		).orthonormalized()


# ══════════════════════════════════════════════════════════════════════════════
#  MOVEMENT
# ══════════════════════════════════════════════════════════════════════════════

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif can_move and (Input.is_action_just_pressed("ui_accept") or Input.is_key_pressed(KEY_SPACE)):
		velocity.y = jump_velocity


func _handle_movement(delta: float) -> void:
	if not can_move:
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"):
		input_dir.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"):
		input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_action_pressed("ui_down"):
		input_dir.y += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"):
		input_dir.y -= 1.0
	input_dir = input_dir.normalized()

	var cam_basis := camera_pivot.global_transform.basis
	var forward := (-cam_basis.z * Vector3(1, 0, 1)).normalized()
	var right   := ( cam_basis.x * Vector3(1, 0, 1)).normalized()

	var wish_dir := (forward * -input_dir.y + right * input_dir.x)
	if wish_dir.length_squared() > 0.001:
		wish_dir = wish_dir.normalized()

	var target_xz := wish_dir * speed
	var current_xz := Vector3(velocity.x, 0.0, velocity.z)
	var blend := (acceleration if wish_dir.length_squared() > 0.001 else friction) * delta
	current_xz = current_xz.lerp(target_xz, minf(blend, 1.0))

	velocity.x = current_xz.x
	velocity.z = current_xz.z


# ══════════════════════════════════════════════════════════════════════════════
#  LASER SIGHT
# ══════════════════════════════════════════════════════════════════════════════

func _update_laser_sight() -> void:
	if not is_instance_valid(laser_emitter) or not is_instance_valid(laser_beam):
		return
	if _is_dead:
		laser_beam.visible = false
		if is_instance_valid(laser_dot):
			laser_dot.visible = false
		return

	var body_y: float = global_position.y + 1.25
	var laser_origin := Vector3(laser_emitter.global_position.x, body_y, laser_emitter.global_position.z)

	var space_state := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(laser_origin, _aim_point)
	query.exclude = [self.get_rid()]
	# Mask 1 = world geometry/walls only. Ignores layer 2 (character bodies)
	# so the laser goes straight through invisible bodies and gives no clues!
	query.collision_mask = 1
	var hit := space_state.intersect_ray(query)

	var hit_pos: Vector3
	var hit_normal: Vector3 = Vector3.UP
	var has_hit_surface := false

	if not hit.is_empty():
		hit_pos = hit.position
		hit_pos.y = body_y
		hit_normal = hit.normal
		has_hit_surface = true
	else:
		hit_pos = _aim_point
		has_hit_surface = false

	_laser_hit_point = hit_pos

	var dist := laser_origin.distance_to(hit_pos)
	if dist > 0.08:
		laser_beam.visible = true
		var box_mesh := laser_beam.mesh as BoxMesh
		if box_mesh:
			box_mesh.size.z = dist

		var mid_point := (laser_origin + hit_pos) * 0.5
		laser_beam.global_position = mid_point

		var beam_dir := (hit_pos - mid_point).normalized()
		var up_vec := Vector3.UP
		if absf(beam_dir.dot(Vector3.UP)) > 0.98:
			up_vec = Vector3.RIGHT
		laser_beam.look_at(hit_pos, up_vec)
	else:
		laser_beam.visible = false

	if is_instance_valid(laser_dot):
		if has_hit_surface and dist > 0.15:
			laser_dot.visible = true
			laser_dot.global_position = hit_pos + hit_normal * 0.03
			if hit_normal.length_squared() > 0.01:
				var up_vec := Vector3.UP
				if absf(hit_normal.dot(Vector3.UP)) > 0.98:
					up_vec = Vector3.RIGHT
				laser_dot.look_at(laser_dot.global_position + hit_normal, up_vec)
		else:
			laser_dot.visible = false


# ══════════════════════════════════════════════════════════════════════════════
#  AUTOMATIC SHOOTING & ANIMATIONS
# ══════════════════════════════════════════════════════════════════════════════

func _auto_shoot_volley() -> void:
	var spread_angles := GameManager.get_bullet_spread_angles()
	print("[Player] Firing automatic shot! Bullets: %d (Round %d)" % [spread_angles.size(), GameManager.current_round])
	if not _is_dead:
		_fire_bullet()
		_play_shoot_animation()


func _fire_bullet() -> void:
	var body_y: float = global_position.y + 1.25
	var spawn_pos := Vector3(muzzle.global_position.x, body_y, muzzle.global_position.z)
	var shoot_target := _locked_aim_point if _locked_aim_point != Vector3.ZERO else _aim_point
	shoot_target.y = body_y

	var base_dir := (shoot_target - spawn_pos)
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


## Recoil kickback and muzzle flash animation
func _play_shoot_animation() -> void:
	# 1. Muzzle Flash & Light
	if is_instance_valid(_muzzle_flash_mesh):
		_muzzle_flash_mesh.visible = true
	if is_instance_valid(_muzzle_flash_light):
		_muzzle_flash_light.visible = true

	# 2. Gun and Arm Recoil Kick
	var tween := create_tween().set_parallel(true)
	gun.position.z += 0.14
	right_arm_pivot.rotation.x += 0.16
	torso.position.z += 0.03

	tween.tween_property(gun, "position:z", 0.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(right_arm_pivot, "rotation:x", PI * 0.5, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(torso, "position:z", 0.0, 0.12)

	# Extinguish muzzle flash after 0.05 seconds
	get_tree().create_timer(0.05).timeout.connect(func():
		if is_instance_valid(_muzzle_flash_mesh):
			_muzzle_flash_mesh.visible = false
		if is_instance_valid(_muzzle_flash_light):
			_muzzle_flash_light.visible = false
	)


# ══════════════════════════════════════════════════════════════════════════════
#  PROCEDURAL & VICTORY ANIMATIONS
# ══════════════════════════════════════════════════════════════════════════════

func _update_roblox_animations(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()

	if not is_on_floor():
		left_leg_pivot.rotation.x = lerp_angle(left_leg_pivot.rotation.x, -0.4, 12.0 * delta)
		right_leg_pivot.rotation.x = lerp_angle(right_leg_pivot.rotation.x, 0.25, 12.0 * delta)
		left_arm_pivot.rotation.x = lerp_angle(left_arm_pivot.rotation.x, -0.35, 12.0 * delta)
		torso.position.y = lerpf(torso.position.y, 1.14, 12.0 * delta)
		head_pivot.position.y = lerpf(head_pivot.position.y, 1.52, 12.0 * delta)

	elif horizontal_speed > 0.3 and can_move:
		_walk_time += delta * horizontal_speed * 1.75
		var leg_swing := sin(_walk_time) * 0.65
		left_leg_pivot.rotation.x = leg_swing
		right_leg_pivot.rotation.x = -leg_swing
		left_arm_pivot.rotation.x = -leg_swing * 0.75

		var step_bounce := absf(sin(_walk_time * 2.0)) * 0.03
		torso.position.y = 1.14 + step_bounce
		head_pivot.position.y = 1.52 + step_bounce * 0.5

	else:
		_idle_time += delta * 2.5
		left_leg_pivot.rotation.x = lerp_angle(left_leg_pivot.rotation.x, 0.0, 10.0 * delta)
		right_leg_pivot.rotation.x = lerp_angle(right_leg_pivot.rotation.x, 0.0, 10.0 * delta)
		left_arm_pivot.rotation.x = lerp_angle(
			left_arm_pivot.rotation.x, sin(_idle_time) * 0.04, 6.0 * delta
		)
		var breath_bob := sin(_idle_time) * 0.008
		torso.position.y = lerpf(torso.position.y, 1.14 + breath_bob, 6.0 * delta)
		head_pivot.position.y = lerpf(head_pivot.position.y, 1.52 + breath_bob * 0.5, 6.0 * delta)


func _play_victory_animation() -> void:
	var tween := create_tween()
	# Raise both arms in victory cheer
	left_arm_pivot.rotation.x = -PI * 0.75
	right_arm_pivot.rotation.x = -PI * 0.75

	# Small celebratory hop
	tween.tween_property(character_mesh, "position:y", 0.35, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(character_mesh, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


# ══════════════════════════════════════════════════════════════════════════════
#  DAMAGE & ROBLOX R6 BREAKJOINTS DYING ANIMATION
# ══════════════════════════════════════════════════════════════════════════════

func take_damage(amount: float) -> void:
	if _is_dead:
		return
	current_health -= amount
	print("[Player] Hit! Health: ", current_health)
	if current_health <= 0.0:
		die()


func die() -> void:
	if _is_dead:
		return
	_is_dead = true
	current_health = 0.0
	can_move = false
	can_aim = false
	velocity = Vector3.ZERO
	print("[Player] Defeated! Playing Roblox BreakJoints death animation...")

	if is_instance_valid(laser_beam):
		laser_beam.visible = false
	if is_instance_valid(laser_dot):
		laser_dot.visible = false

	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if is_instance_valid(col):
		col.set_deferred("disabled", true)

	_start_break_joints_death()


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
	if is_instance_valid(gun):
		parts_to_scatter.append(gun)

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

		# Floor collision: bounce and tumble along the floor
		if node.global_position.y < 0.2:
			node.global_position.y = 0.2
			vel.y = -vel.y * 0.35
			vel.x *= 0.75
			vel.z *= 0.75
			ang_vel *= 0.7

		part_data["velocity"] = vel
		part_data["angular_vel"] = ang_vel
