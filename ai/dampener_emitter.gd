class_name DampenerEmitter
extends StaticBody3D
## Sprint 08 (M7, Specs §6.3): the destroyable part. Own 30 HP, layer-4 targetable like other
## actors; core color telegraphs state (cyan=field live, red=overheated, gray=destroyed).

signal destroyed(emitter: DampenerEmitter)

var _health: HealthComponent
var _core_mat: StandardMaterial3D
var _is_destroyed: bool = false


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.45
	shape.shape = sphere
	add_child(shape)
	_core_mat = StandardMaterial3D.new()
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.albedo_color = Color(0.35, 0.95, 1.0)
	var core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.38
	core_mesh.height = 0.76
	core_mesh.material = _core_mat
	core.mesh = core_mesh
	add_child(core)
	var pack := MeshInstance3D.new()
	var pack_mesh := BoxMesh.new()
	pack_mesh.size = Vector3(0.9, 0.7, 0.5)
	pack_mesh.material = _mat(Color(0.25, 0.27, 0.3))
	pack.mesh = pack_mesh
	pack.position = Vector3(0.0, -0.55, 0.0)
	add_child(pack)
	var antenna := MeshInstance3D.new()
	var ant_mesh := CylinderMesh.new()
	ant_mesh.top_radius = 0.03
	ant_mesh.bottom_radius = 0.03
	ant_mesh.height = 0.9
	ant_mesh.material = _mat(Color(0.5, 0.5, 0.55))
	antenna.mesh = ant_mesh
	antenna.position = Vector3(0.25, 0.7, 0.0)
	add_child(antenna)
	_health = HealthComponent.new()
	_health.max_health = 30.0
	add_child(_health)
	_health.died.connect(_on_destroyed)
	_health.reset()


func is_destroyed_emitter() -> bool:
	return _is_destroyed


func set_overheated(on: bool) -> void:
	if _is_destroyed or _core_mat == null:
		return
	_core_mat.albedo_color = Color(1.0, 0.3, 0.2) if on else Color(0.35, 0.95, 1.0)


func apply_damage_event(event: DamageEvent) -> void:
	if _health != null:
		_health.apply_damage(event)


func _on_destroyed() -> void:
	_is_destroyed = true
	if _core_mat != null:
		_core_mat.albedo_color = Color(0.3, 0.3, 0.3)
	destroyed.emit(self)


func _mat(color: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m
