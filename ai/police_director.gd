class_name PoliceDirector
extends Node
## Sprint 08 (M7, Specs §6): owns escalation. Spawns/despawns the response composition by
## heat tier, witnesses the player (LOS), decays heat when unseen/hidden, drops heat on
## district change, and converts crimes (building/cop/civilian) into heat.
## One instance per scene (city slice, heat sandbox). Heat value itself lives in HeatService.

const ID_COP: StringName = &"cop"
const ID_ARMED: StringName = &"armed_cop"
const ID_DAMPENER: StringName = &"dampener"
const ID_CIVILIAN: StringName = &"civilian"
const CIVILIAN_HEAT_THROTTLE_MSEC: int = 2000

@export var tuning: HeatTuning = preload("res://data/tuning/heat_tuning.tres")

var _player: PlayerController
var _spawned: Dictionary = {} # StringName -> Array[EnemyActor]
var _barricades: Array[Node3D] = []
var _def_cache: Dictionary = {}
var _last_seen_msec: int = 0
var _last_cell: Vector2i = Vector2i(9999, 9999)
var _district_drop_cd: float = 0.0
var _sync_t: float = 0.0
var _witness_t: float = 0.0 # M11 perf: LOS raycasts throttled to 5 Hz (seen-state cached)
var _seen_cached: bool = false
var _nearest_cached: float = INF
var _civilian_last_heat: Dictionary = {} # instance_id -> msec


## Pure decay math (unit-tested): grace first, then unseen-near or far rate, hide multiplier.
static func decay_amount(current: float, since_seen_sec: float, hidden: bool, nearest_cop_dist: float, delta: float, tuning: HeatTuning) -> float:
	if tuning == null:
		return current
	var grace: float = tuning.hide_grace_sec if hidden else tuning.unseen_grace_sec
	if since_seen_sec < grace:
		return current
	var rate: float = tuning.decay_far_per_sec if nearest_cop_dist > tuning.far_range_m else tuning.decay_unseen_per_sec
	if hidden:
		rate *= tuning.hide_decay_multiplier
	return maxf(current - rate * delta, 0.0)


func _ready() -> void:
	add_to_group("police_director") # WorldDirector tracks its civilians for heat attribution
	if tuning == null:
		tuning = HeatTuning.new()
	EventBus.building_damaged.connect(_on_building_damaged)
	EventBus.building_collapsed.connect(_on_building_collapsed)
	HeatService.tier_changed.connect(_on_tier_changed)
	_resolve_player()


func _resolve_player() -> void:
	if _player == null:
		_player = GameState.get_first_player() as PlayerController


func get_decay_state_text() -> String:
	if _player == null:
		return "no player"
	if _is_seen_now():
		return "SEEN"
	var since: float = float(Time.get_ticks_msec() - _last_seen_msec) / 1000.0
	var hidden: bool = _is_hidden()
	var grace: float = tuning.hide_grace_sec if hidden else tuning.unseen_grace_sec
	if since < grace:
		return "grace %.0fs" % (grace - since)
	return "HIDDEN decaying" if hidden else "decaying"


func get_counts_text() -> String:
	return "Cops %d Armed %d Damp %d" % [_alive_count(ID_COP), _alive_count(ID_ARMED), _alive_count(ID_DAMPENER)]


func _process(delta: float) -> void:
	_resolve_player()
	_district_drop_cd = maxf(_district_drop_cd - delta, 0.0)
	_update_witness_and_decay(delta)
	_update_district_drop()
	_sync_t -= delta
	if _sync_t <= 0.0:
		_sync_t = 0.5
		_sync_composition()


# --- Witness + decay + district ---

func _update_witness_and_decay(delta: float) -> void:
	if _player == null:
		return
	# M11 perf: witness LOS raycasts at 5 Hz instead of every physics frame per cop.
	_witness_t -= delta
	if _witness_t <= 0.0:
		_witness_t = 0.2
		_seen_cached = false
		_nearest_cached = INF
		for enemy: EnemyActor in _all_spawned():
			if enemy.is_dead():
				continue
			var d: float = enemy.global_position.distance_to(_player.global_position)
			_nearest_cached = minf(_nearest_cached, d)
			if d <= tuning.witness_range_m and _has_los(enemy):
				_seen_cached = true
	if _seen_cached:
		_last_seen_msec = Time.get_ticks_msec()
	var nearest: float = _nearest_cached
	var since: float = float(Time.get_ticks_msec() - _last_seen_msec) / 1000.0
	var new_value: float = decay_amount(HeatService.value, since, _is_hidden(), nearest, delta, tuning)
	if not is_equal_approx(new_value, HeatService.value):
		HeatService.set_heat(new_value)


func _is_seen_now() -> bool:
	return Time.get_ticks_msec() - _last_seen_msec < 250


func _is_hidden() -> bool:
	if _player == null:
		return false
	if bool(_player.get_meta("in_interior", false)):
		return true
	if _player.state != PlayerController.State.GROUNDED:
		return false
	var h_speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var since: float = float(Time.get_ticks_msec() - _last_seen_msec) / 1000.0
	return h_speed < 0.5 and since > 2.0


func _update_district_drop() -> void:
	if _player == null or _district_drop_cd > 0.0:
		return
	var cell := Vector2i(floori(_player.global_position.x / 100.0), floori(_player.global_position.z / 100.0))
	if cell == _last_cell:
		return
	var first: bool = _last_cell == Vector2i(9999, 9999)
	_last_cell = cell
	if first:
		return
	var since: float = float(Time.get_ticks_msec() - _last_seen_msec) / 1000.0
	if since > 1.0 and HeatService.value >= tuning.district_change_drop:
		HeatService.set_heat(HeatService.value - tuning.district_change_drop)
		_district_drop_cd = 10.0
		print("PoliceDirector: district change — heat dropped to ", HeatService.value)


func _has_los(from_enemy: EnemyActor) -> bool:
	if _player == null:
		return false
	var from: Vector3 = from_enemy.global_position + Vector3.UP * 1.4
	var to: Vector3 = _player.global_position + Vector3.UP * 1.2
	var params := PhysicsRayQueryParameters3D.create(from, to, 1)
	params.exclude = [from_enemy.get_rid(), _player.get_rid()]
	var result: Dictionary = get_tree().root.get_world_3d().direct_space_state.intersect_ray(params)
	return result.is_empty()


# --- Composition (spawn/despawn by tier) ---

func _desired_counts(tier: int) -> Dictionary:
	var desired: Dictionary = {}
	if tier >= 1:
		desired[ID_COP] = tuning.tier1_cops
	if tier >= 2:
		desired[ID_ARMED] = tuning.tier2_armed
	if tier >= 3:
		desired[ID_DAMPENER] = tuning.tier3_dampeners
	return desired


func _sync_composition() -> void:
	if _player == null:
		return
	var desired: Dictionary = _desired_counts(HeatService.tier)
	for def_id: StringName in [ID_COP, ID_ARMED, ID_DAMPENER]:
		var want: int = int(desired.get(def_id, 0))
		var have: int = _alive_count(def_id)
		while have < want:
			if not _spawn_unit(def_id):
				break
			have += 1
		while have > want:
			if not _despawn_unit(def_id):
				break
			have -= 1
	var want_barricades: int = tuning.tier2_barricades if HeatService.tier >= 2 else 0
	while _barricades.size() < want_barricades:
		_barricades.append(_spawn_barricade())
	while _barricades.size() > want_barricades:
		var barricade: Node3D = _barricades.pop_back()
		if is_instance_valid(barricade):
			barricade.queue_free()


func _spawn_unit(def_id: StringName) -> bool:
	var def: EnemyDef = _def_cache.get(def_id, null) as EnemyDef
	if def == null:
		def = EnemyFactory.load_def(def_id)
		_def_cache[def_id] = def
	if def == null:
		return false
	var pos: Vector3 = _spawn_ground_pos()
	if pos == Vector3.INF:
		return false
	var enemy: EnemyActor = EnemyFactory.make_enemy(def, pos)
	add_child(enemy)
	track_enemy(enemy)
	return true


## Connect heat attribution for any enemy (director-spawned or scene-placed civilians).
## Scene builders (sandbox) call this for pre-placed hostiles/civilians.
func track_enemy(enemy: EnemyActor) -> void:
	if enemy == null or enemy.def == null:
		return
	var def_id: StringName = enemy.def.id
	if not _spawned.has(def_id):
		_spawned[def_id] = []
	if not (enemy in (_spawned[def_id] as Array[EnemyActor])):
		(_spawned[def_id] as Array[EnemyActor]).append(enemy)
	if not enemy.damaged_by.is_connected(_on_enemy_damaged.bind(enemy)):
		enemy.damaged_by.connect(_on_enemy_damaged.bind(enemy))
	if not enemy.died.is_connected(_on_enemy_died):
		enemy.died.connect(_on_enemy_died)


func _despawn_unit(def_id: StringName) -> bool:
	var list: Array = _spawned.get(def_id, []) as Array
	# Despawn the farthest from the player (they flee the scene, composition shrinks at edges).
	var best_index: int = -1
	var best_d: float = -1.0
	for i in list.size():
		var e := list[i] as EnemyActor
		if e == null or not is_instance_valid(e):
			continue
		var d: float = e.global_position.distance_to(_player.global_position) if _player != null else 0.0
		if d > best_d:
			best_d = d
			best_index = i
	if best_index < 0:
		return false
	var victim: EnemyActor = list[best_index] as EnemyActor
	list.remove_at(best_index)
	victim.queue_free()
	return true


func _spawn_barricade() -> Node3D:
	var pos: Vector3 = _spawn_ground_pos()
	var root := Node3D.new()
	root.position = pos if pos != Vector3.INF else _player.global_position + Vector3(12.0, 0.0, 0.0)
	var body := StaticBody3D.new()
	root.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 1.1, 0.6)
	shape.shape = box
	shape.position = Vector3(0.0, 0.55, 0.0)
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3.0, 1.1, 0.6)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.8, 0.5, 0.15)
	bm.material = mat
	mi.mesh = bm
	mi.position = Vector3(0.0, 0.55, 0.0)
	body.add_child(mi)
	if _player != null:
		root.look_at_from_position(root.position, _player.global_position, Vector3.UP)
	add_child(root)
	return root


func _spawn_ground_pos() -> Vector3:
	if _player == null:
		return Vector3.INF
	var angle: float = randf() * TAU
	var radius: float = randf_range(16.0, 26.0)
	var flat: Vector3 = _player.global_position + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
	var params := PhysicsRayQueryParameters3D.create(flat + Vector3.UP * 30.0, flat + Vector3.DOWN * 40.0, 1)
	var result: Dictionary = get_tree().root.get_world_3d().direct_space_state.intersect_ray(params)
	if result.is_empty():
		return Vector3.INF
	return (result["position"] as Vector3) + Vector3.UP * 0.2


func _all_spawned() -> Array[EnemyActor]:
	var all: Array[EnemyActor] = []
	for def_id: StringName in _spawned.keys():
		for e: EnemyActor in _spawned[def_id] as Array[EnemyActor]:
			if e != null and is_instance_valid(e):
				all.append(e)
	return all


func _alive_count(def_id: StringName) -> int:
	var count: int = 0
	for e: EnemyActor in _spawned.get(def_id, []) as Array[EnemyActor]:
		if e != null and is_instance_valid(e):
			count += 1
	return count


# --- Heat sources ---

func _on_enemy_damaged(event: DamageEvent, enemy: EnemyActor) -> void:
	if _player == null or event == null or event.source != _player:
		return
	match enemy.def.id:
		ID_COP, ID_ARMED, ID_DAMPENER:
			HeatService.add_heat(10.0)
		ID_CIVILIAN:
			var now: int = Time.get_ticks_msec()
			var last: int = int(_civilian_last_heat.get(enemy.get_instance_id(), -100000))
			if now - last >= CIVILIAN_HEAT_THROTTLE_MSEC:
				_civilian_last_heat[enemy.get_instance_id()] = now
				HeatService.add_heat(5.0)


func _on_enemy_died(enemy: EnemyActor) -> void:
	if _player != null and _player.ability_runner != null and enemy.def != null:
		_player.ability_runner.gain_xp(enemy.def.xp_reward) # M8 note: city kills now progress the player
	match enemy.def.id:
		ID_COP, ID_ARMED, ID_DAMPENER:
			HeatService.add_heat(25.0)
			print("PoliceDirector: officer down — heat ", HeatService.value)
		ID_CIVILIAN:
			HeatService.add_heat(15.0)
			print("PoliceDirector: civilian killed — heat ", HeatService.value)


func _on_building_damaged(_building: Node3D, amount: float) -> void:
	if amount >= 20.0: # heavy hits = breach-grade property damage (light chips are free)
		HeatService.add_heat(2.0)


func _on_building_collapsed(_building: Node3D) -> void:
	HeatService.add_heat(8.0)


func _on_tier_changed(new_tier: int, _old_tier: int) -> void:
	print("PoliceDirector: heat tier -> ", new_tier, " (heat ", HeatService.value, ")")
	_sync_t = 0.0
