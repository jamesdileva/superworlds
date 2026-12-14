class_name DestructibleBuilding
extends Node3D
## Sprint 05 (M4, Specs §5): ONE destructible building type, fully proven:
## pre-fractured frozen chunks -> region HP (floors) -> tiered detach -> progressive
## collapse chain -> rubble. Detached chunks register with the scene DebrisPool (hard cap).
## Damage arrives as DamageEvents routed from BuildingChunk.apply_damage_event.

enum State { INTACT, CRACKED, BREACHED, COLLAPSING, RUBBLE }

const COMBAT_TUNING: CombatTuning = preload("res://data/tuning/combat_tuning.tres")
const DETACH_MAX_BY_TIER: Array[int] = [0, 2, 5]
const DETACH_RADIUS_BY_TIER: Array[float] = [1.6, 3.2, 5.0]

@export var def: BuildingDef

var _state: int = State.INTACT
var _chunks: Array[BuildingChunk] = []
var _base_colors: Dictionary = {} # chunk_key -> Color (crack tint restores from this)
var _region_hp: Array[float] = []
var _region_collapsed: Array[bool] = []
var _damaged: bool = false
var _pool: DebrisPool


func _ready() -> void:
	if def == null:
		def = load("res://data/buildings/test_tower.tres") as BuildingDef
	add_to_group("destructible_buildings")
	_build_chunks()
	_pool = get_tree().get_first_node_in_group("debris_pool") as DebrisPool


func state_name() -> String:
	match _state:
		State.INTACT:
			return "Intact"
		State.CRACKED:
			return "Cracked"
		State.BREACHED:
			return "Breached"
		State.COLLAPSING:
			return "Collapsing"
		State.RUBBLE:
			return "Rubble"
	return "?"


func get_detached_count() -> int:
	var count: int = 0
	for chunk: BuildingChunk in _chunks:
		if chunk.detached:
			count += 1
	return count


func get_total_chunks() -> int:
	return _chunks.size()


func get_region_hp(region: int) -> float:
	return _region_hp[region] if region >= 0 and region < _region_hp.size() else 0.0


func get_first_attached_chunk() -> BuildingChunk:
	for chunk: BuildingChunk in _chunks:
		if not chunk.detached:
			return chunk
	return null


func get_chunk_by_key(key: String) -> BuildingChunk:
	for chunk: BuildingChunk in _chunks:
		if chunk.chunk_key == key:
			return chunk
	return null


## Damage entry (called by BuildingChunk). Region HP always drops; detach is tier-gated.
func route_damage(chunk: BuildingChunk, event: DamageEvent) -> void:
	if _state == State.RUBBLE or event == null:
		return
	var point: Vector3 = event.hit_position if event.has_hit_position else chunk.global_position + Vector3.UP * 1.0
	var tier: int = event.force_tier(COMBAT_TUNING.force_heavy_threshold, COMBAT_TUNING.force_massive_threshold)
	_region_hp[chunk.region] = maxf(_region_hp[chunk.region] - event.amount, 0.0)
	_damaged = true
	EventBus.building_damaged.emit(self, event.amount)
	EventBus.impact_occurred.emit(point, event.force_magnitude())
	_apply_crack_tint(chunk.region)

	var impulse_dir: Vector3 = event.force_vector.normalized() if event.force_vector.length() > 0.001 else Vector3.UP
	if DETACH_MAX_BY_TIER[tier] > 0:
		var candidates: Array[BuildingChunk] = _attached_chunks_sorted_by_dist(point)
		var detached_now: int = 0
		for candidate: BuildingChunk in candidates:
			if detached_now >= DETACH_MAX_BY_TIER[tier]:
				break
			if candidate.global_position.distance_to(point) > DETACH_RADIUS_BY_TIER[tier]:
				continue
			_detach(candidate, impulse_dir * event.force_magnitude() * 0.7)
			detached_now += 1

	_collapse_dead_regions(impulse_dir)
	_recompute_state()


func snapshot() -> Dictionary:
	var detached_keys: Array[String] = []
	for chunk: BuildingChunk in _chunks:
		if chunk.detached:
			detached_keys.append(chunk.chunk_key)
	return {"state": _state, "detached": detached_keys, "region_hp": _region_hp.duplicate()}


## Restores a snapshot: detach listed chunks in place (no impulse), restore region HP/tints.
func apply_snapshot(data: Dictionary) -> void:
	var detached_keys: Array = data.get("detached", []) as Array
	for key: Variant in detached_keys:
		var chunk: BuildingChunk = get_chunk_by_key(String(key))
		if chunk != null and not chunk.detached:
			chunk.detached = true
			chunk.freeze = false
			chunk.linear_velocity = Vector3.ZERO
			chunk.angular_velocity = Vector3.ZERO
			_register_with_pool(chunk)
	var saved_hp: Array = data.get("region_hp", []) as Array
	for r in _region_hp.size():
		if r < saved_hp.size():
			_region_hp[r] = float(saved_hp[r])
			if _region_hp[r] <= 0.0:
				_region_collapsed[r] = true
		_apply_crack_tint(r)
	_damaged = not detached_keys.is_empty() or _region_hp.any(func(hp: float) -> bool: return hp < def.region_health)
	_recompute_state()


# --- Internals ---

func _build_chunks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = def.seed
	_region_hp.clear()
	_region_collapsed.clear()
	for _r in def.floors:
		_region_hp.append(def.region_health)
		_region_collapsed.append(false)
	var cw: float = def.width_m / float(maxi(def.cols, 1))
	var cd: float = def.depth_m / float(maxi(def.depth_segs, 1))
	var ch: float = def.height_m / float(maxi(def.floors, 1))

	for fy in def.floors:
		for cz in def.depth_segs:
			for cx in def.cols:
				var size := Vector3(
					maxf(cw - def.chunk_gap_m, 0.1),
					maxf(ch - def.chunk_gap_m, 0.1),
					maxf(cd - def.chunk_gap_m, 0.1)
				)
				var chunk := BuildingChunk.new()
				chunk.building = self
				chunk.region = fy
				chunk.chunk_key = "%d:%d:%d" % [fy, cz, cx]
				chunk.position = Vector3(
					-def.width_m * 0.5 + (float(cx) + 0.5) * cw,
					(float(fy) + 0.5) * ch,
					-def.depth_m * 0.5 + (float(cz) + 0.5) * cd
				)
				chunk.mass = clampf(size.x * size.y * size.z * 0.8, 5.0, 40.0)
				chunk.collision_layer = 4
				chunk.collision_mask = 5
				chunk.freeze = true
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = size
				shape.shape = box
				chunk.add_child(shape)
				var shrink: float = rng.randf_range(0.88, 1.06)
				var base_color := Color(
					clampf(def.color.r * shrink, 0.0, 1.0),
					clampf(def.color.g * shrink, 0.0, 1.0),
					clampf(def.color.b * shrink, 0.0, 1.0)
				)
				_base_colors[chunk.chunk_key] = base_color
				var mi := MeshInstance3D.new()
				mi.name = "Mesh"
				var bm := BoxMesh.new()
				bm.size = size
				var mat := StandardMaterial3D.new()
				mat.albedo_color = base_color
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA # pool fade needs alpha
				bm.material = mat
				mi.mesh = bm
				chunk.add_child(mi)
				add_child(chunk)
				_chunks.append(chunk)


func _attached_chunks_sorted_by_dist(point: Vector3) -> Array[BuildingChunk]:
	var attached: Array[BuildingChunk] = []
	for chunk: BuildingChunk in _chunks:
		if not chunk.detached:
			attached.append(chunk)
	attached.sort_custom(func(a: BuildingChunk, b: BuildingChunk) -> bool:
		return a.global_position.distance_squared_to(point) < b.global_position.distance_squared_to(point))
	return attached


func _detach(chunk: BuildingChunk, velocity: Vector3) -> void:
	chunk.detached = true
	chunk.freeze = false
	var spread := Vector3(randf_range(-1.5, 1.5), randf_range(0.0, 1.5), randf_range(-1.5, 1.5))
	chunk.linear_velocity = velocity + spread
	chunk.angular_velocity = Vector3(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0), randf_range(-3.0, 3.0))
	_register_with_pool(chunk)
	_burst_dust(chunk.global_position)


func _register_with_pool(chunk: BuildingChunk) -> void:
	if _pool == null or not is_instance_valid(_pool):
		_pool = get_tree().get_first_node_in_group("debris_pool") as DebrisPool
	if _pool != null:
		_pool.register(chunk)


## Region at 0 HP drops wholesale; floors above a collapsed region follow (unsupported chain).
func _collapse_dead_regions(impulse_dir: Vector3) -> void:
	var changed: bool = true
	while changed:
		changed = false
		for r in def.floors:
			var dead: bool = _region_collapsed[r] or _region_hp[r] <= 0.0
			var unsupported: bool = r > 0 and _region_collapsed[r - 1]
			if (dead or unsupported) and not _region_collapsed[r]:
				_region_collapsed[r] = true
				_region_hp[r] = 0.0 # cascade-collapsed floors read as destroyed in HUD/snapshots too
				changed = true
				for chunk: BuildingChunk in _chunks:
					if chunk.region == r and not chunk.detached:
						# Owner-note fix: collapse must burst OUTWARD — a weak straight-down drop
						# pancakes into a tower-shaped pile that reads as "didn't fall".
						var outward: Vector3 = chunk.global_position - Vector3(global_position.x, chunk.global_position.y, global_position.z)
						outward = outward.normalized() if outward.length() > 0.01 else Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
						var scatter: Vector3 = impulse_dir * 3.0 + outward * randf_range(3.0, 7.0) + Vector3(randf_range(-2.0, 2.0), randf_range(0.5, 2.5), randf_range(-2.0, 2.0))
						_detach(chunk, scatter)


func _recompute_state() -> void:
	var total: int = maxi(_chunks.size(), 1)
	var frac: float = float(get_detached_count()) / float(total)
	var next: int = State.INTACT
	if _region_collapsed.all(func(c: bool) -> bool: return c) or frac >= 0.9:
		next = State.RUBBLE
	elif _region_collapsed.any(func(c: bool) -> bool: return c) or frac >= 0.6:
		next = State.COLLAPSING
	elif get_detached_count() > 0:
		next = State.BREACHED
	elif _damaged:
		next = State.CRACKED
	if next != _state:
		_state = next
		if _state == State.RUBBLE:
			EventBus.building_collapsed.emit(self)
			print("Building ", def.display_name if def != null else "?", " COLLAPSED (rubble)")


func _apply_crack_tint(region: int) -> void:
	if def.region_health <= 0.0:
		return
	var frac_dmg: float = clampf(1.0 - _region_hp[region] / def.region_health, 0.0, 1.0)
	for chunk: BuildingChunk in _chunks:
		if chunk.region != region or chunk.detached:
			continue
		var mi := chunk.get_node_or_null("Mesh") as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var mat := mi.mesh.surface_get_material(0) as StandardMaterial3D
		if mat != null:
			mat.albedo_color = (_base_colors[chunk.chunk_key] as Color).darkened(frac_dmg * 0.45)


func _burst_dust(pos: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.amount = 10
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 0.85
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.4
	pm.direction = Vector3.ZERO
	pm.spread = 180.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 4.0
	pm.gravity = Vector3(0.0, -2.0, 0.0)
	p.process_material = pm
	var sphere := SphereMesh.new()
	sphere.radius = 0.07
	sphere.height = 0.14
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.62, 0.58, 0.5)
	sphere.material = mat
	p.draw_pass_1 = sphere
	p.position = pos
	get_tree().root.add_child(p)
	p.emitting = true
	var timer: SceneTreeTimer = get_tree().create_timer(1.0, true, false, true)
	timer.timeout.connect(p.queue_free)
