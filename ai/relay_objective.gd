class_name RelayObjective
extends StaticBody3D
## Sprint 09 (M8, Specs §8.1 Build stage): destroyable relay prop. Owns a HealthComponent
## (40 HP, layer-4 targetable like buildings); on death it topples and emits `destroyed`.
## WorldDirector spawns/despawns these per plot stage.

signal destroyed(relay: RelayObjective)

@export var max_health: float = 40.0

var _health: HealthComponent
var _is_destroyed: bool = false
var _fall_t: float = 0.0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 5
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 5.0, 1.2)
	shape.position = Vector3(0.0, 2.5, 0.0)
	shape.shape = box
	add_child(shape)
	var pole_mat := _mat(Color(0.4, 0.42, 0.45))
	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.28
	pole_mesh.bottom_radius = 0.36
	pole_mesh.height = 5.0
	pole_mesh.material = pole_mat
	pole.mesh = pole_mesh
	pole.position = Vector3(0.0, 2.5, 0.0)
	add_child(pole)
	var dish := MeshInstance3D.new()
	var dish_mesh := BoxMesh.new()
	dish_mesh.size = Vector3(1.6, 1.2, 0.3)
	dish_mesh.material = _mat(Color(0.55, 0.52, 0.5))
	dish.mesh = dish_mesh
	dish.position = Vector3(0.0, 4.6, 0.3)
	dish.rotation_degrees = Vector3(-30.0, 0.0, 0.0)
	add_child(dish)
	var beacon := MeshInstance3D.new()
	var beacon_mesh := SphereMesh.new()
	beacon_mesh.radius = 0.3
	beacon_mesh.height = 0.6
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon_mat.albedo_color = Color(0.72, 0.4, 1.0)
	beacon_mesh.material = beacon_mat
	beacon.mesh = beacon_mesh
	beacon.position = Vector3(0.0, 5.2, 0.0)
	add_child(beacon)
	_health = HealthComponent.new()
	_health.max_health = max_health
	add_child(_health)
	_health.died.connect(_on_destroyed)
	_health.reset()


func is_destroyed_relay() -> bool:
	return _is_destroyed


func apply_damage_event(event: DamageEvent) -> void:
	if _health != null:
		_health.apply_damage(event)


func _physics_process(delta: float) -> void:
	if _is_destroyed and _fall_t < 1.0:
		_fall_t = minf(_fall_t + delta * 1.6, 1.0)
		rotation.z = deg_to_rad(72.0) * _fall_t # topple over


func _on_destroyed() -> void:
	_is_destroyed = true
	destroyed.emit(self)
	print("Relay destroyed")


func _mat(color: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m
