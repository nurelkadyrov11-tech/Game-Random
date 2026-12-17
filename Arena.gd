extends Node3D
class_name Arena

## Signal emitted when the arena finishes shrinking
signal arena_shrunk(new_radius: float)

@export_group("Platform Shrinking")
@export var shrink_factor: float = 0.18        ## 18% shrink each round
@export var min_radius: float = 5.5            ## Minimum platform radius
@export var shrink_duration: float = 2.0        ## Seconds for smooth shrink tween
@export var current_radius: float = 16.0       ## Initial platform radius

@export_group("Arena Walls (Vertical Architectural)")
@export var wall_height: float = 5.5            ## Height of boundary walls (goes straight up)
@export var wall_thickness: float = 0.8         ## Thickness of wall segments
@export var wall_segments: int = 64             ## Number of wall segments around circle

@onready var platform: Node3D = $Platform
@onready var walls_parent: Node3D = $Walls
@onready var gates_parent: Node3D = $Gates
@onready var spawn_points_parent: Node3D = $SpawnPoints

var bird_eye_camera: Camera3D

var _tween: Tween
var _enemy_scene: PackedScene = preload("res://Enemy.tscn")
var _current_enemies: Array[Node] = []
const INITIAL_ENEMY_COUNT: int = 10
var _match_started: bool = false

# Materials
var _wall_material: StandardMaterial3D
var _amber_rim_material: StandardMaterial3D
var _base_trim_material: StandardMaterial3D

var _wall_data: Array[Dictionary] = []
var _rim_lights: Array[OmniLight3D] = []


func _ready() -> void:
	_create_materials()
	_setup_bird_eye_camera()
	_build_walls()
	_build_rim_lights()
	_apply_radius(current_radius)

	# Connect round lifecycle events
	GameManager.round_countdown_started.connect(_on_round_countdown_started)
	GameManager.start_match()


func _setup_bird_eye_camera() -> void:
	bird_eye_camera = Camera3D.new()
	bird_eye_camera.name = "BirdEyeCamera"
	bird_eye_camera.fov = 64.0
	add_child(bird_eye_camera)
	_update_bird_eye_camera_position()


func _update_bird_eye_camera_position() -> void:
	if not is_instance_valid(bird_eye_camera):
		return
	var height: float = maxf(22.0, current_radius * 1.5 + 4.0)
	var z_offset: float = current_radius * 0.35
	bird_eye_camera.position = Vector3(0.0, height, z_offset)
	bird_eye_camera.look_at(Vector3(0.0, 0.5, 0.0), Vector3.UP)


func set_bird_eye_active(active: bool) -> void:
	if active:
		_update_bird_eye_camera_position()
		if is_instance_valid(bird_eye_camera):
			bird_eye_camera.current = true
			print("[Arena] Bird's Eye View activated!")
	else:
		var player := get_tree().get_first_node_in_group("player")
		if is_instance_valid(player) and "camera" in player and is_instance_valid(player.camera):
			player.camera.current = true
			print("[Arena] Player Third-Person Camera restored!")


func _on_round_countdown_started(round_number: int) -> void:
	if not _match_started or round_number == 1:
		_spawn_initial_enemies()
	else:
		_filter_surviving_enemies()


## Spawn exactly 10 enemies on the 10 arena spawn points at the start of the match
func _spawn_initial_enemies() -> void:
	# Clean up any leftover enemies
	for enemy in _current_enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	_current_enemies.clear()

	var spawn_markers: Array[Marker3D] = []
	if spawn_points_parent:
		for child in spawn_points_parent.get_children():
			if child is Marker3D:
				spawn_markers.append(child)

	if spawn_markers.is_empty():
		return

	# Sort markers deterministically around the circle
	spawn_markers.sort_custom(func(a: Marker3D, b: Marker3D) -> bool:
		var angle_a := atan2(a.position.x, a.position.z)
		var angle_b := atan2(b.position.x, b.position.z)
		return angle_a < angle_b
	)

	var count: int = min(INITIAL_ENEMY_COUNT, spawn_markers.size())
	for i in range(count):
		var marker: Marker3D = spawn_markers[i]
		var enemy: Enemy = _enemy_scene.instantiate()
		enemy.position = marker.position
		add_child(enemy)
		_current_enemies.append(enemy)

		# Setup each player profile with unique appearance and name
		enemy.setup_player_profile(i)

	_match_started = true
	print("[Arena] Match started with %d enemies (10 players total)!" % _current_enemies.size())


## Clean up dead enemies array so only surviving enemies remain for the new round
func _filter_surviving_enemies() -> void:
	var surviving: Array[Node] = []
	for enemy in _current_enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			if not ("_is_dead" in enemy and enemy._is_dead):
				surviving.append(enemy)
	_current_enemies = surviving
	print("[Arena] Round starting with %d surviving enemies (eliminated enemies cannot rejoin!)" % _current_enemies.size())


func reset_match() -> void:
	_match_started = false
	_apply_radius(16.0)
	for enemy in _current_enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	_current_enemies.clear()

	var player := get_tree().get_first_node_in_group("player")
	if is_instance_valid(player):
		player.global_position = Vector3(0.0, 0.1, 4.5)


# ══════════════════════════════════════════════════════════════════════════════
#  MATERIALS
# ══════════════════════════════════════════════════════════════════════════════

func _create_materials() -> void:
	# Smooth Brutalist architectural concrete wall
	_wall_material = StandardMaterial3D.new()
	_wall_material.albedo_color = Color(0.34, 0.36, 0.40, 1.0)
	_wall_material.metallic = 0.08
	_wall_material.roughness = 0.65

	# Warm golden amber glowing band along the top rim (matching Sketchfab Arena 4)
	_amber_rim_material = StandardMaterial3D.new()
	_amber_rim_material.albedo_color = Color(1.0, 0.74, 0.22, 1.0)
	_amber_rim_material.emission_enabled = true
	_amber_rim_material.emission = Color(1.0, 0.68, 0.15, 1.0)
	_amber_rim_material.emission_energy_multiplier = 3.5

	# Dark recessed base trim groove
	_base_trim_material = StandardMaterial3D.new()
	_base_trim_material.albedo_color = Color(0.16, 0.17, 0.20, 1.0)
	_base_trim_material.metallic = 0.15
	_base_trim_material.roughness = 0.5


# ══════════════════════════════════════════════════════════════════════════════
#  WALL CONSTRUCTION (Straight vertical walls with glowing amber top rim)
# ══════════════════════════════════════════════════════════════════════════════

func _build_walls() -> void:
	for child in walls_parent.get_children():
		child.queue_free()
	_wall_data.clear()

	var seg_angle: float = 360.0 / wall_segments

	for seg_idx in wall_segments:
		_create_wall_segment(seg_idx, seg_angle)


func _create_wall_segment(seg_idx: int, seg_angle_deg: float) -> void:
	var angle_start_rad: float = deg_to_rad(seg_angle_deg * seg_idx)
	var angle_end_rad: float = deg_to_rad(seg_angle_deg * (seg_idx + 1))
	var angle_mid_rad: float = (angle_start_rad + angle_end_rad) * 0.5

	var chord_length: float = 2.0 * sin((angle_end_rad - angle_start_rad) * 0.5)

	var body := StaticBody3D.new()
	body.name = "WallSeg_%d" % seg_idx
	body.collision_layer = 1
	walls_parent.add_child(body)

	# 1. Main concrete wall (goes straight up vertically, no curve)
	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(chord_length, wall_height, wall_thickness)
	box_mesh.material = _wall_material
	mesh_inst.mesh = box_mesh
	mesh_inst.position.y = wall_height * 0.5
	body.add_child(mesh_inst)

	# 2. Glowing Amber Rim Light Strip at the top of the wall
	var rim_mesh_inst := MeshInstance3D.new()
	var rim_box := BoxMesh.new()
	rim_box.size = Vector3(chord_length * 1.01, 0.25, wall_thickness * 1.05)
	rim_box.material = _amber_rim_material
	rim_mesh_inst.mesh = rim_box
	rim_mesh_inst.position.y = wall_height - 0.125
	body.add_child(rim_mesh_inst)

	# 3. Base Dark Trim Groove
	var base_mesh_inst := MeshInstance3D.new()
	var base_box := BoxMesh.new()
	base_box.size = Vector3(chord_length * 1.01, 0.15, wall_thickness * 1.04)
	base_box.material = _base_trim_material
	base_mesh_inst.mesh = base_box
	base_mesh_inst.position.y = 0.075
	body.add_child(base_mesh_inst)

	# 4. Solid Physics Collision
	var col_shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(chord_length, wall_height, wall_thickness)
	col_shape.shape = box_shape
	col_shape.position.y = wall_height * 0.5
	body.add_child(col_shape)

	_wall_data.append({
		"body": body,
		"mesh_inst": mesh_inst,
		"rim_mesh": rim_mesh_inst,
		"base_mesh": base_mesh_inst,
		"col_shape": col_shape,
		"angle_mid": angle_mid_rad,
		"chord_base": chord_length,
	})

	_position_wall_segment(_wall_data.back(), current_radius)


func _position_wall_segment(data: Dictionary, radius: float) -> void:
	var body: StaticBody3D = data["body"]
	var angle: float = data["angle_mid"]
	var chord_base: float = data["chord_base"]
	var chord: float = chord_base * radius * 1.06

	var mesh_inst: MeshInstance3D = data["mesh_inst"]
	var box_mesh: BoxMesh = mesh_inst.mesh as BoxMesh
	box_mesh.size.x = chord

	var rim_mesh: MeshInstance3D = data["rim_mesh"]
	var rim_box: BoxMesh = rim_mesh.mesh as BoxMesh
	rim_box.size.x = chord * 1.02

	var base_mesh: MeshInstance3D = data["base_mesh"]
	var base_box: BoxMesh = base_mesh.mesh as BoxMesh
	base_box.size.x = chord * 1.02

	var col_shape: CollisionShape3D = data["col_shape"]
	var box_shape: BoxShape3D = col_shape.shape as BoxShape3D
	box_shape.size.x = chord

	var pos_x: float = sin(angle) * radius
	var pos_z: float = cos(angle) * radius
	body.position = Vector3(pos_x, 0.0, pos_z)
	body.rotation.y = angle


# ══════════════════════════════════════════════════════════════════════════════
#  AMBER RIM LIGHTS (Soft warm atmospheric glow on upper perimeter)
# ══════════════════════════════════════════════════════════════════════════════

func _build_rim_lights() -> void:
	for light in _rim_lights:
		if is_instance_valid(light):
			light.queue_free()
	_rim_lights.clear()

	var light_count: int = 8
	for i in light_count:
		var light := OmniLight3D.new()
		light.name = "AmberRimLight_%d" % i
		light.light_color = Color(1.0, 0.72, 0.22, 1.0)
		light.light_energy = 2.2
		light.omni_range = 8.5
		light.shadow_enabled = false
		add_child(light)
		_rim_lights.append(light)


func _update_rim_lights(radius: float) -> void:
	var light_count: int = _rim_lights.size()
	for i in light_count:
		var angle: float = (TAU / light_count) * i
		var light_r: float = radius * 0.94
		_rim_lights[i].position = Vector3(
			sin(angle) * light_r,
			wall_height - 0.4,
			cos(angle) * light_r
		)


# ══════════════════════════════════════════════════════════════════════════════
#  RADIUS / SHRINKING (Occurs EVERY ROUND)
# ══════════════════════════════════════════════════════════════════════════════

func end_round() -> void:
	shrink_platform()


func shrink_platform() -> void:
	if current_radius <= min_radius:
		print("[Arena] Reached minimum radius threshold: ", min_radius)
		arena_shrunk.emit(current_radius)
		return

	var target_radius: float = maxf(current_radius * (1.0 - shrink_factor), min_radius)

	if is_equal_approx(target_radius, current_radius):
		return

	print("[Arena] Shrinking platform from %.1f to %.1f" % [current_radius, target_radius])

	if _tween and _tween.is_running():
		_tween.kill()

	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_apply_radius, current_radius, target_radius, shrink_duration)
	_tween.tween_callback(func():
		current_radius = target_radius
		arena_shrunk.emit(current_radius)
		print("[Arena] Platform shrank to: %.1f" % current_radius)
	)


func _apply_radius(radius: float) -> void:
	current_radius = radius
	if platform:
		platform.scale = Vector3(radius, 1.0, radius)

	for data in _wall_data:
		_position_wall_segment(data, radius)

	_update_rim_lights(radius)
	_update_spawn_positions(radius)
	_update_bird_eye_camera_position()
	_nudge_characters_inside(radius)


## Reposition all spawn markers proportionally to stay safely within the platform
func _update_spawn_positions(radius: float) -> void:
	if not spawn_points_parent:
		return

	var markers: Array[Marker3D] = []
	for child in spawn_points_parent.get_children():
		if child is Marker3D:
			markers.append(child)

	var count := markers.size()
	if count == 0:
		return

	var spawn_r := radius * 0.70
	for i in count:
		var angle := (TAU / count) * i
		markers[i].position = Vector3(sin(angle) * spawn_r, 0.1, cos(angle) * spawn_r)


## Smoothly pull any player or enemy inside the shrinking arena boundary
func _nudge_characters_inside(radius: float) -> void:
	var safe_radius := radius - 1.5

	# Nudge Player
	var player := get_tree().get_first_node_in_group("player")
	if is_instance_valid(player):
		var p_xz := Vector2(player.global_position.x, player.global_position.z)
		if p_xz.length() > safe_radius:
			var clamped := p_xz.normalized() * safe_radius
			player.global_position.x = clamped.x
			player.global_position.z = clamped.y

	# Nudge Enemies
	for enemy in _current_enemies:
		if is_instance_valid(enemy):
			var e_xz := Vector2(enemy.global_position.x, enemy.global_position.z)
			if e_xz.length() > safe_radius:
				var clamped := e_xz.normalized() * safe_radius
				enemy.global_position.x = clamped.x
				enemy.global_position.z = clamped.y
