class_name DebrisPool
extends Node
## Sprint 05 (M4, Specs §5.2): hard cap on active rigid-body debris (AGENTS.md §7).
## Detached chunks register here; beyond the cap the oldest converts to frozen ghost
## rubble (collision off, fades out, frees) so a collapse storm can never tank the frame.

@export var tuning: DestructionTuning = preload("res://data/tuning/destruction_tuning.tres")

var _active: Array[RigidBody3D] = []
var _fading: Array[Dictionary] = [] # {"body": RigidBody3D, "mat": Material, "t": float}


func _ready() -> void:
	add_to_group("debris_pool")
	if tuning == null:
		tuning = DestructionTuning.new()


func cap() -> int:
	return tuning.debris_cap if tuning != null else 200


func register(body: RigidBody3D) -> void:
	_active.append(body)
	while active_count() > cap():
		if not _convert_oldest():
			break


## Live (unfrozen, valid) registered bodies — prunes stale entries as a side effect.
func active_count() -> int:
	var count: int = 0
	for body: RigidBody3D in _active:
		if is_instance_valid(body) and not body.freeze:
			count += 1
	return count


func _convert_oldest() -> bool:
	for i in _active.size():
		var body: RigidBody3D = _active[i]
		if not is_instance_valid(body) or body.freeze:
			continue
		_active.remove_at(i)
		body.freeze = true
		body.collision_layer = 0
		body.collision_mask = 0
		var mat: Material = _find_material(body)
		_fading.append({"body": body, "mat": mat, "t": tuning.rubble_fade_sec if tuning != null else 6.0})
		return true
	return false


func _find_material(body: RigidBody3D) -> Material:
	var mi := body.get_node_or_null("Mesh") as MeshInstance3D
	if mi == null:
		return null
	var override_mat: Material = mi.get_surface_override_material(0)
	if override_mat != null:
		return override_mat
	if mi.mesh != null:
		return mi.mesh.surface_get_material(0)
	return null


func _process(delta: float) -> void:
	for i in range(_fading.size() - 1, -1, -1):
		var entry: Dictionary = _fading[i]
		entry["t"] = float(entry["t"]) - delta
		var body: RigidBody3D = entry["body"] as RigidBody3D
		var mat := entry["mat"] as StandardMaterial3D
		if mat != null and is_instance_valid(body):
			var fade_sec: float = tuning.rubble_fade_sec if tuning != null else 6.0
			var c: Color = mat.albedo_color
			c.a = clampf(float(entry["t"]) / maxf(fade_sec, 0.001), 0.0, 1.0)
			mat.albedo_color = c
		if float(entry["t"]) <= 0.0:
			if body != null and is_instance_valid(body):
				body.queue_free()
			_fading.remove_at(i)
