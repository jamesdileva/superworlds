class_name CrowdLite
extends Node3D
## Sprint 06 (M5, Specs §7 crowd-lite): waypoint-loop mover with NO collision body —
## pedestrians and simple cars are visual life, not physics actors (full AI budget stays
## for enemies). Waypoints are authored in the PARENT chunk's local space by the builder.
## Nowhere near a navmesh: rectangles/goal posts only, by design.

@export var waypoints: Array[Vector3] = []
@export var speed: float = 1.4
@export var face_movement: bool = true

var _idx: int = 0


func _physics_process(delta: float) -> void:
	if waypoints.size() < 2:
		return
	var parent_node := get_parent() as Node3D
	var target_local: Vector3 = waypoints[_idx]
	var target_global: Vector3 = parent_node.to_global(target_local) if parent_node != null else target_local
	var to_target: Vector3 = target_global - global_position
	to_target.y = 0.0
	if to_target.length() < 0.6:
		_idx = (_idx + 1) % waypoints.size()
		return
	var step: Vector3 = to_target.normalized() * speed * delta
	global_position += step
	if face_movement:
		var target_yaw: float = atan2(-step.x, -step.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 6.0, 0.0, 1.0))
