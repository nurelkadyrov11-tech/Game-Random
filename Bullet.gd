extends Area3D
class_name Bullet

@export var bullet_speed: float = 75.0
@export var lifetime: float = 2.5

## Set by the shooter before adding to the scene tree
var shooter: Node = null
var direction: Vector3 = Vector3.FORWARD

var _has_hit: bool = false


func _ready() -> void:
	# Autodestroy after lifetime
	var timer: SceneTreeTimer = get_tree().create_timer(lifetime)
	timer.timeout.connect(_on_lifetime_expired)

	# Connect collision signals
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	if _has_hit:
		return
	global_position += direction * bullet_speed * delta


func _on_body_entered(body: Node3D) -> void:
	_try_damage(body)


func _on_area_entered(area: Area3D) -> void:
	_try_damage(area)


func _try_damage(target: Node) -> void:
	if _has_hit:
		return
	if target == shooter:
		return

	# Search up the hierarchy in case a child collision shape or mesh was hit
	var entity: Node = target
	while entity and not entity.is_in_group("damageable"):
		if entity == get_tree().current_scene:
			entity = null
			break
		entity = entity.get_parent()

	if is_instance_valid(entity) and entity.is_in_group("damageable"):
		if entity == shooter:
			return
		# Ignore already dead characters
		if "_is_dead" in entity and entity._is_dead:
			return

		_has_hit = true
		_spawn_hit_spark(global_position)

		if entity.has_method("take_damage"):
			entity.take_damage(100.0)
		elif entity.has_method("die"):
			entity.die()

		queue_free()
		return

	# Hit a wall, gate, or solid obstacle
	_has_hit = true
	_spawn_hit_spark(global_position)
	queue_free()


func _spawn_hit_spark(pos: Vector3) -> void:
	var scene := get_tree().current_scene
	if not is_instance_valid(scene):
		return

	var spark := Node3D.new()
	scene.add_child(spark)
	spark.global_position = pos

	# Flash light
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.3)
	light.light_energy = 4.0
	light.omni_range = 3.0
	spark.add_child(light)

	# Spark mesh (bright glowing sphere that expands and vanishes)
	var mesh_inst := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	var mat := StandardMaterial3D.new()
	mat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.9, 0.4, 1.0)
	sphere.material = mat
	mesh_inst.mesh = sphere
	spark.add_child(mesh_inst)

	var tween := spark.create_tween().set_parallel(true)
	tween.tween_property(mesh_inst, "scale", Vector3(2.5, 2.5, 2.5), 0.15)
	tween.tween_property(light, "light_energy", 0.0, 0.15)
	tween.chain().tween_callback(spark.queue_free)


func _on_lifetime_expired() -> void:
	if is_inside_tree() and not _has_hit:
		queue_free()
