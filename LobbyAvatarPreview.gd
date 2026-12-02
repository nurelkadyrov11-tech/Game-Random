extends Node3D
class_name LobbyAvatarPreview

## LobbyAvatarPreview.gd
## 3D showcase avatar on a rotating podium displaying the player's active costume and gun skin.

var podium_mesh: MeshInstance3D
var character_root: Node3D
var torso_mesh: MeshInstance3D
var head_mesh: MeshInstance3D
var stud_mesh: MeshInstance3D
var left_arm_mesh: MeshInstance3D
var right_arm_mesh: MeshInstance3D
var left_leg_mesh: MeshInstance3D
var right_leg_mesh: MeshInstance3D

var gun_root: Node3D
var gun_body_mesh: MeshInstance3D
var gun_barrel_mesh: MeshInstance3D
var gun_accent_mesh: MeshInstance3D
var gun_lens_mesh: MeshInstance3D

# Idle animation
var _anim_time: float = 0.0
var _base_rotation: float = 0.0
var auto_rotate: bool = true


func _ready() -> void:
	_build_podium()
	_build_roblox_avatar()
	refresh_from_profile()

	# Connect signals
	if UserProfile:
		UserProfile.costume_equipped.connect(func(_id): refresh_from_profile())
		UserProfile.gun_skin_equipped.connect(func(_id): refresh_from_profile())
		UserProfile.profile_updated.connect(refresh_from_profile)


func _process(delta: float) -> void:
	_anim_time += delta
	if auto_rotate and is_instance_valid(character_root):
		character_root.rotation.y += delta * 0.45

	# Subtle idle breathing motion
	if is_instance_valid(torso_mesh):
		var breathe: float = sin(_anim_time * 2.2) * 0.015
		torso_mesh.position.y = 1.14 + breathe
	if is_instance_valid(head_mesh):
		var breathe_head: float = sin(_anim_time * 2.2) * 0.018
		head_mesh.get_parent().position.y = 1.52 + breathe_head


func _build_podium() -> void:
	# Base disc
	podium_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.4
	cyl.bottom_radius = 1.5
	cyl.height = 0.22
	cyl.radial_segments = 36
	podium_mesh.mesh = cyl
	podium_mesh.position = Vector3(0.0, 0.11, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.14, 0.18)
	mat.metallic = 0.8
	mat.roughness = 0.25
	podium_mesh.material_override = mat
	add_child(podium_mesh)

	# Glowing neon rim ring
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.35
	torus.outer_radius = 1.43
	torus.rings = 36
	rim.mesh = torus
	rim.position = Vector3(0.0, 0.22, 0.0)

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.0, 0.85, 1.0)
	rim_mat.emission_enabled = true
	rim_mat.emission = Color(0.0, 0.8, 1.0)
	rim_mat.emission_energy_multiplier = 3.5
	rim.material_override = rim_mat
	add_child(rim)

	# Uplight on avatar
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 0.35, 0.0)
	light.light_color = Color(0.2, 0.7, 1.0)
	light.light_energy = 2.0
	light.omni_range = 3.5
	add_child(light)


func _build_roblox_avatar() -> void:
	character_root = Node3D.new()
	character_root.name = "CharacterRoot"
	add_child(character_root)

	# Torso
	torso_mesh = MeshInstance3D.new()
	var torso_box := BoxMesh.new()
	torso_box.size = Vector3(0.76, 0.76, 0.38)
	torso_mesh.mesh = torso_box
	torso_mesh.position = Vector3(0.0, 1.14, 0.0)
	character_root.add_child(torso_mesh)

	# Head Pivot
	var head_pivot := Node3D.new()
	head_pivot.position = Vector3(0.0, 1.52, 0.0)
	character_root.add_child(head_pivot)

	head_mesh = MeshInstance3D.new()
	var head_box := BoxMesh.new()
	head_box.size = Vector3(0.48, 0.44, 0.44)
	head_mesh.mesh = head_box
	head_mesh.position = Vector3(0.0, 0.22, 0.0)
	head_pivot.add_child(head_mesh)

	# Head Stud
	stud_mesh = MeshInstance3D.new()
	var stud_cyl := CylinderMesh.new()
	stud_cyl.top_radius = 0.11
	stud_cyl.bottom_radius = 0.11
	stud_cyl.height = 0.08
	stud_cyl.radial_segments = 20
	stud_mesh.mesh = stud_cyl
	stud_mesh.position = Vector3(0.0, 0.48, 0.0)
	head_pivot.add_child(stud_mesh)

	# Classic Face Features (Black eyes and smile)
	var face_mat := StandardMaterial3D.new()
	face_mat.albedo_color = Color(0.08, 0.08, 0.08)
	face_mat.roughness = 0.7

	# Left Eye
	var left_eye := MeshInstance3D.new()
	var eye_box := BoxMesh.new()
	eye_box.size = Vector3(0.07, 0.08, 0.005)
	left_eye.mesh = eye_box
	left_eye.material_override = face_mat
	left_eye.position = Vector3(-0.11, 0.24, -0.223)
	head_pivot.add_child(left_eye)

	# Right Eye
	var right_eye := MeshInstance3D.new()
	right_eye.mesh = eye_box
	right_eye.material_override = face_mat
	right_eye.position = Vector3(0.11, 0.24, -0.223)
	head_pivot.add_child(right_eye)

	# Smile
	var smile := MeshInstance3D.new()
	var smile_box := BoxMesh.new()
	smile_box.size = Vector3(0.16, 0.032, 0.005)
	smile.mesh = smile_box
	smile.material_override = face_mat
	smile.position = Vector3(0.0, 0.11, -0.223)
	head_pivot.add_child(smile)

	# Left Arm
	var left_arm_pivot := Node3D.new()
	left_arm_pivot.position = Vector3(-0.57, 1.45, 0.0)
	character_root.add_child(left_arm_pivot)

	left_arm_mesh = MeshInstance3D.new()
	var arm_box := BoxMesh.new()
	arm_box.size = Vector3(0.38, 0.76, 0.38)
	left_arm_mesh.mesh = arm_box
	left_arm_mesh.position = Vector3(0.0, -0.38, 0.0)
	left_arm_pivot.add_child(left_arm_mesh)

	# Right Arm (Raised holding blaster)
	var right_arm_pivot := Node3D.new()
	right_arm_pivot.position = Vector3(0.57, 1.45, 0.0)
	right_arm_pivot.rotation_degrees = Vector3(-25.0, 0.0, 0.0)
	character_root.add_child(right_arm_pivot)

	right_arm_mesh = MeshInstance3D.new()
	right_arm_mesh.mesh = arm_box
	right_arm_mesh.position = Vector3(0.0, -0.38, 0.0)
	right_arm_pivot.add_child(right_arm_mesh)

	# Left Leg
	var left_leg_pivot := Node3D.new()
	left_leg_pivot.position = Vector3(-0.19, 0.76, 0.0)
	character_root.add_child(left_leg_pivot)

	left_leg_mesh = MeshInstance3D.new()
	var leg_box := BoxMesh.new()
	leg_box.size = Vector3(0.38, 0.76, 0.38)
	left_leg_mesh.mesh = leg_box
	left_leg_mesh.position = Vector3(0.0, -0.38, 0.0)
	left_leg_pivot.add_child(left_leg_mesh)

	# Right Leg
	var right_leg_pivot := Node3D.new()
	right_leg_pivot.position = Vector3(0.19, 0.76, 0.0)
	character_root.add_child(right_leg_pivot)

	right_leg_mesh = MeshInstance3D.new()
	right_leg_mesh.mesh = leg_box
	right_leg_mesh.position = Vector3(0.0, -0.38, 0.0)
	right_leg_pivot.add_child(right_leg_mesh)

	# ── Gun in Right Hand ──
	gun_root = Node3D.new()
	gun_root.position = Vector3(0.0, -0.65, -0.35)
	gun_root.rotation_degrees = Vector3(25.0, 0.0, 0.0)
	right_arm_pivot.add_child(gun_root)

	gun_body_mesh = MeshInstance3D.new()
	var body_box := BoxMesh.new()
	body_box.size = Vector3(0.1, 0.14, 0.36)
	gun_body_mesh.mesh = body_box
	gun_root.add_child(gun_body_mesh)

	gun_barrel_mesh = MeshInstance3D.new()
	var barrel_box := BoxMesh.new()
	barrel_box.size = Vector3(0.065, 0.065, 0.28)
	gun_barrel_mesh.mesh = barrel_box
	gun_barrel_mesh.position = Vector3(0.0, 0.01, -0.28)
	gun_root.add_child(gun_barrel_mesh)

	gun_accent_mesh = MeshInstance3D.new()
	var mag_box := BoxMesh.new()
	mag_box.size = Vector3(0.065, 0.16, 0.09)
	gun_accent_mesh.mesh = mag_box
	gun_accent_mesh.position = Vector3(0.0, -0.14, 0.0)
	gun_root.add_child(gun_accent_mesh)

	gun_lens_mesh = MeshInstance3D.new()
	var lens_box := BoxMesh.new()
	lens_box.size = Vector3(0.04, 0.04, 0.02)
	gun_lens_mesh.mesh = lens_box
	gun_lens_mesh.position = Vector3(0.0, 0.10, -0.20)
	gun_root.add_child(gun_lens_mesh)


func refresh_from_profile() -> void:
	if not UserProfile:
		return
	var costume: Dictionary = UserProfile.get_active_costume_data()
	var gun_skin: Dictionary = UserProfile.get_active_gun_skin_data()
	apply_costume(costume)
	apply_gun_skin(gun_skin)


func apply_costume(data: Dictionary) -> void:
	var skin_col: Color = data.get("skin_color", Color(1.0, 0.84, 0.0))
	var shirt_col: Color = data.get("shirt_color", Color(0.05, 0.42, 0.78))
	var pants_col: Color = data.get("pants_color", Color(0.16, 0.54, 0.26))

	# Skin material (Head, Stud, Arms)
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = skin_col
	skin_mat.metallic = 0.05
	skin_mat.roughness = 0.4

	if is_instance_valid(head_mesh):
		head_mesh.material_override = skin_mat
	if is_instance_valid(stud_mesh):
		stud_mesh.material_override = skin_mat
	if is_instance_valid(left_arm_mesh):
		left_arm_mesh.material_override = skin_mat
	if is_instance_valid(right_arm_mesh):
		right_arm_mesh.material_override = skin_mat

	# Shirt material (Torso)
	var shirt_mat := StandardMaterial3D.new()
	shirt_mat.albedo_color = shirt_col
	shirt_mat.metallic = 0.1
	shirt_mat.roughness = 0.35
	if is_instance_valid(torso_mesh):
		torso_mesh.material_override = shirt_mat

	# Pants material (Legs)
	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = pants_col
	pants_mat.metallic = 0.05
	pants_mat.roughness = 0.4
	if is_instance_valid(left_leg_mesh):
		left_leg_mesh.material_override = pants_mat
	if is_instance_valid(right_leg_mesh):
		right_leg_mesh.material_override = pants_mat


func apply_gun_skin(data: Dictionary) -> void:
	var body_col: Color = data.get("gun_body_color", Color(0.14, 0.15, 0.18))
	var accent_col: Color = data.get("gun_accent_color", Color(1.0, 0.15, 0.15))
	var laser_col: Color = data.get("laser_color", Color(1.0, 0.08, 0.08))

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body_col
	body_mat.metallic = 0.8
	body_mat.roughness = 0.25

	if is_instance_valid(gun_body_mesh):
		gun_body_mesh.material_override = body_mat
	if is_instance_valid(gun_barrel_mesh):
		gun_barrel_mesh.material_override = body_mat

	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = accent_col
	accent_mat.emission_enabled = true
	accent_mat.emission = accent_col
	accent_mat.emission_energy_multiplier = 2.5

	if is_instance_valid(gun_accent_mesh):
		gun_accent_mesh.material_override = accent_mat

	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = laser_col
	lens_mat.emission_enabled = true
	lens_mat.emission = laser_col
	lens_mat.emission_energy_multiplier = 4.0
	if is_instance_valid(gun_lens_mesh):
		gun_lens_mesh.material_override = lens_mat
