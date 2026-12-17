extends Node3D
class_name KnockoutPenguin

## KnockoutPenguin.gd
## Blocky Roblox-style Penguin with unique color, 3D Aim Arrow (no laser),
## and icy sliding/knockback physics for Knockout!

var penguin_name: String = "Penguin"
var penguin_color: Color = Color(0.1, 0.85, 1.0)
var is_player: bool = false
var is_alive: bool = true
var is_falling: bool = false

var radius: float = 0.52
var velocity_vec: Vector3 = Vector3.ZERO
var aim_angle: float = 0.0   ## Radians around Y (0 = -Z)
var power_level: int = 5     ## 1..10

# Visual Nodes
var _body_pivot: Node3D
var _body_mesh: MeshInstance3D
var _left_wing: MeshInstance3D
var _right_wing: MeshInstance3D
var _nametag: Label3D

# 3D Arrow Aim Indicator
var _arrow_root: Node3D
var _arrow_shaft: MeshInstance3D
var _arrow_shaft_outline: MeshInstance3D
var _arrow_head: MeshInstance3D
var _arrow_head_outline: MeshInstance3D
var _arrow_fill_mat: StandardMaterial3D

var _waddle_time: float = 0.0
var _fall_spin: Vector3 = Vector3.ZERO


func setup(p_name: String, p_color: Color, p_is_player: bool) -> void:
	penguin_name = p_name
	penguin_color = p_color
	is_player = p_is_player
	is_alive = true
	is_falling = false
	velocity_vec = Vector3.ZERO
	_build_penguin_mesh()
	_build_aim_arrow()
	_build_nametag()
	set_arrow_visible(false)


func _build_penguin_mesh() -> void:
	_body_pivot = Node3D.new()
	add_child(_body_pivot)

	var main_mat := StandardMaterial3D.new()
	main_mat.albedo_color = penguin_color
	main_mat.roughness = 0.45

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.96, 0.97, 0.99)
	white_mat.roughness = 0.4

	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.06, 0.06, 0.08)
	eye_mat.roughness = 0.5

	var beak_mat := StandardMaterial3D.new()
	beak_mat.albedo_color = Color(1.0, 0.72, 0.08)
	beak_mat.roughness = 0.4

	# Main blocky torso + head
	_body_mesh = MeshInstance3D.new()
	var body_box := BoxMesh.new()
	body_box.size = Vector3(0.84, 1.24, 0.72)
	body_box.material = main_mat
	_body_mesh.mesh = body_box
	_body_mesh.position = Vector3(0.0, 0.68, 0.0)
	_body_pivot.add_child(_body_mesh)

	# White belly
	var belly := MeshInstance3D.new()
	var belly_box := BoxMesh.new()
	belly_box.size = Vector3(0.58, 0.62, 0.08)
	belly_box.material = white_mat
	belly.mesh = belly_box
	belly.position = Vector3(0.0, 0.46, -0.35)
	_body_pivot.add_child(belly)

	# White face patch
	var face := MeshInstance3D.new()
	var face_box := BoxMesh.new()
	face_box.size = Vector3(0.52, 0.36, 0.08)
	face_box.material = white_mat
	face.mesh = face_box
	face.position = Vector3(0.0, 1.01, -0.35)
	_body_pivot.add_child(face)

	# Eyes
	var eye_box := BoxMesh.new()
	eye_box.size = Vector3(0.09, 0.11, 0.04)
	eye_box.material = eye_mat

	var left_eye := MeshInstance3D.new()
	left_eye.mesh = eye_box
	left_eye.position = Vector3(-0.14, 1.06, -0.39)
	_body_pivot.add_child(left_eye)

	var right_eye := MeshInstance3D.new()
	right_eye.mesh = eye_box
	right_eye.position = Vector3(0.14, 1.06, -0.39)
	_body_pivot.add_child(right_eye)

	# Beak
	var beak := MeshInstance3D.new()
	var beak_box := BoxMesh.new()
	beak_box.size = Vector3(0.20, 0.11, 0.18)
	beak_box.material = beak_mat
	beak.mesh = beak_box
	beak.position = Vector3(0.0, 0.94, -0.44)
	_body_pivot.add_child(beak)

	# Wings / Flippers
	var wing_box := BoxMesh.new()
	wing_box.size = Vector3(0.14, 0.56, 0.40)
	wing_box.material = main_mat

	_left_wing = MeshInstance3D.new()
	_left_wing.mesh = wing_box
	_left_wing.position = Vector3(-0.48, 0.62, 0.0)
	_left_wing.rotation_degrees = Vector3(0.0, 0.0, 10.0)
	_body_pivot.add_child(_left_wing)

	_right_wing = MeshInstance3D.new()
	_right_wing.mesh = wing_box
	_right_wing.position = Vector3(0.48, 0.62, 0.0)
	_right_wing.rotation_degrees = Vector3(0.0, 0.0, -10.0)
	_body_pivot.add_child(_right_wing)

	# Yellow Feet
	var foot_box := BoxMesh.new()
	foot_box.size = Vector3(0.26, 0.10, 0.36)
	foot_box.material = beak_mat

	var left_foot := MeshInstance3D.new()
	left_foot.mesh = foot_box
	left_foot.position = Vector3(-0.22, 0.05, -0.10)
	_body_pivot.add_child(left_foot)

	var right_foot := MeshInstance3D.new()
	right_foot.mesh = foot_box
	right_foot.position = Vector3(0.22, 0.05, -0.10)
	_body_pivot.add_child(right_foot)


func _build_aim_arrow() -> void:
	_arrow_root = Node3D.new()
	_arrow_root.position = Vector3(0.0, 0.85, 0.0)
	add_child(_arrow_root)

	_arrow_fill_mat = StandardMaterial3D.new()
	_arrow_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arrow_fill_mat.albedo_color = Color(0.10, 0.12, 0.16)

	var outline_mat := StandardMaterial3D.new()
	outline_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline_mat.albedo_color = Color(0.98, 0.99, 1.0)

	# Shaft
	_arrow_shaft_outline = MeshInstance3D.new()
	var shaft_out_box := BoxMesh.new()
	shaft_out_box.size = Vector3(0.30, 0.05, 1.0)
	shaft_out_box.material = outline_mat
	_arrow_shaft_outline.mesh = shaft_out_box
	_arrow_root.add_child(_arrow_shaft_outline)

	_arrow_shaft = MeshInstance3D.new()
	var shaft_box := BoxMesh.new()
	shaft_box.size = Vector3(0.20, 0.07, 1.0)
	shaft_box.material = _arrow_fill_mat
	_arrow_shaft.mesh = shaft_box
	_arrow_root.add_child(_arrow_shaft)

	# Flat Triangle Arrowhead pointing -Z
	_arrow_head_outline = MeshInstance3D.new()
	_arrow_head_outline.mesh = _create_triangle_mesh(0.76, 0.68, 0.05, outline_mat)
	_arrow_root.add_child(_arrow_head_outline)

	_arrow_head = MeshInstance3D.new()
	_arrow_head.mesh = _create_triangle_mesh(0.60, 0.56, 0.075, _arrow_fill_mat)
	_arrow_root.add_child(_arrow_head)

	update_arrow_visual()


func _create_triangle_mesh(width: float, length: float, height: float, mat: Material) -> ArrayMesh:
	var half_w := width * 0.5
	var half_h := height * 0.5
	var verts := PackedVector3Array([
		# Top face
		Vector3(0.0, half_h, -length),
		Vector3(-half_w, half_h, 0.0),
		Vector3(half_w, half_h, 0.0),
		# Bottom face
		Vector3(0.0, -half_h, -length),
		Vector3(half_w, -half_h, 0.0),
		Vector3(-half_w, -half_h, 0.0),
		# Left side
		Vector3(0.0, half_h, -length),
		Vector3(0.0, -half_h, -length),
		Vector3(-half_w, -half_h, 0.0),
		Vector3(0.0, half_h, -length),
		Vector3(-half_w, -half_h, 0.0),
		Vector3(-half_w, half_h, 0.0),
		# Right side
		Vector3(0.0, half_h, -length),
		Vector3(half_w, -half_h, 0.0),
		Vector3(0.0, -half_h, -length),
		Vector3(0.0, half_h, -length),
		Vector3(half_w, half_h, 0.0),
		Vector3(half_w, -half_h, 0.0),
		# Back face
		Vector3(-half_w, half_h, 0.0),
		Vector3(-half_w, -half_h, 0.0),
		Vector3(half_w, -half_h, 0.0),
		Vector3(-half_w, half_h, 0.0),
		Vector3(half_w, -half_h, 0.0),
		Vector3(half_w, half_h, 0.0),
	])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	return mesh


func _build_nametag() -> void:
	_nametag = Label3D.new()
	_nametag.text = ("★ " + penguin_name) if is_player else penguin_name
	_nametag.position = Vector3(0.0, 1.65, 0.0)
	_nametag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nametag.pixel_size = 0.005
	_nametag.font_size = 34
	_nametag.outline_size = 8
	_nametag.modulate = Color(1.0, 0.92, 0.35) if is_player else Color.WHITE
	_nametag.outline_modulate = Color(0.0, 0.0, 0.0, 0.9)
	add_child(_nametag)


func set_aim(angle_rad: float, pwr: int) -> void:
	aim_angle = angle_rad
	power_level = clampi(pwr, 1, 10)
	if is_instance_valid(_body_pivot) and not is_falling:
		_body_pivot.rotation.y = aim_angle
	update_arrow_visual()


func update_arrow_visual() -> void:
	if not is_instance_valid(_arrow_root):
		return
	_arrow_root.rotation.y = aim_angle

	var shaft_len: float = 0.75 + float(power_level) * 0.28
	var start_offset: float = 0.55

	var shaft_box := _arrow_shaft.mesh as BoxMesh
	if shaft_box:
		shaft_box.size.z = shaft_len
	_arrow_shaft.position = Vector3(0.0, 0.0, -(start_offset + shaft_len * 0.5))

	var out_box := _arrow_shaft_outline.mesh as BoxMesh
	if out_box:
		out_box.size.z = shaft_len + 0.08
	_arrow_shaft_outline.position = _arrow_shaft.position

	_arrow_head.position = Vector3(0.0, 0.0, -(start_offset + shaft_len - 0.02))
	_arrow_head_outline.position = Vector3(0.0, 0.0, -(start_offset + shaft_len - 0.06))

	if is_player:
		# Color shift from green -> yellow -> orange -> red with power (like screenshot 2)
		var t: float = float(power_level - 1) / 9.0
		if t < 0.4:
			_arrow_fill_mat.albedo_color = Color(0.20, 0.85, 0.35).lerp(Color(0.95, 0.82, 0.15), t / 0.4)
		else:
			_arrow_fill_mat.albedo_color = Color(0.95, 0.82, 0.15).lerp(Color(0.95, 0.22, 0.18), (t - 0.4) / 0.6)
	else:
		# Dark navy/charcoal arrow with white border (like screenshot 1)
		_arrow_fill_mat.albedo_color = Color(0.10, 0.12, 0.16)


func set_arrow_visible(vis: bool) -> void:
	if is_instance_valid(_arrow_root):
		_arrow_root.visible = vis and is_alive and not is_falling


func get_aim_direction() -> Vector3:
	return Vector3(-sin(aim_angle), 0.0, -cos(aim_angle)).normalized()


func launch() -> void:
	if not is_alive or is_falling:
		return
	var speed: float = 4.5 + float(power_level) * 2.05
	velocity_vec = get_aim_direction() * speed


func step_physics(delta: float, arena_half_size: float) -> void:
	if not is_alive and not is_falling:
		return

	if is_falling:
		velocity_vec.y -= 22.0 * delta
		global_position += velocity_vec * delta
		if is_instance_valid(_body_pivot):
			_body_pivot.rotate_x(_fall_spin.x * delta)
			_body_pivot.rotate_z(_fall_spin.z * delta)
		if global_position.y < -4.0:
			visible = false
			is_falling = false
		return

	# Horizontal slide with ice friction
	global_position.x += velocity_vec.x * delta
	global_position.z += velocity_vec.z * delta

	var damping: float = exp(-1.75 * delta)
	velocity_vec.x *= damping
	velocity_vec.z *= damping

	if Vector2(velocity_vec.x, velocity_vec.z).length() < 0.08:
		velocity_vec.x = 0.0
		velocity_vec.z = 0.0

	# Waddle/slide animation
	var speed_xz := Vector2(velocity_vec.x, velocity_vec.z).length()
	if is_instance_valid(_body_pivot):
		if speed_xz > 0.3:
			_waddle_time += delta * 14.0
			_body_pivot.rotation.z = sin(_waddle_time) * 0.12
			if is_instance_valid(_left_wing):
				_left_wing.rotation_degrees.z = 24.0 + sin(_waddle_time) * 18.0
			if is_instance_valid(_right_wing):
				_right_wing.rotation_degrees.z = -24.0 - sin(_waddle_time) * 18.0
		else:
			_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, 10.0 * delta)

	# Check if knocked off the ice platform edge
	if absf(global_position.x) > arena_half_size + 0.12 or absf(global_position.z) > arena_half_size + 0.12:
		trigger_fall()


func trigger_fall() -> void:
	if is_falling or not is_alive:
		return
	is_alive = false
	is_falling = true
	set_arrow_visible(false)
	if is_instance_valid(_nametag):
		_nametag.visible = false
	velocity_vec.y = 2.0
	_fall_spin = Vector3(randf_range(-5.0, 5.0), 0.0, randf_range(-5.0, 5.0))
