extends Node
## Sprint 09 (M8, Specs §8): the Conductor's plot clock + encounter director + villain growth.
## Autoload (per AGENTS.md core layout) but INACTIVE until a scene calls configure() —
## test ranges/arenas stay plot-free. No class_name: the autoload identifier IS the API.
## Owns: plot stages/objectives, encounter rolls, Power Rank (1-5, grows on player losses
## in villain content), Blight per district chunk (env grade tiers + graffiti props),
## and versioned JSON persistence (stage/rank/blight; full save integration = M10).

signal plot_stage_changed(stage_index: int)
signal rank_changed(new_rank: int)
signal blight_changed(coord: Vector2i, value: float)
signal encounter_changed(kind: int)

const SAVE_VERSION: int = 1
const RANK_COOLDOWN_MSEC: int = 600000 # max once per 10 minutes (Specs §8.4)
const CHUNK_M: float = 100.0 # slice CityDef chunk size (single-world assumption, M8)
const INTERIOR_ORIGIN := Vector3(1000.0, 0.0, 1000.0)

enum EncounterKind { STREET_CRIME, VILLAIN_AGENT, RIVAL_HERO, FIGHT_CLUB }

@export var tuning: WorldDirectorTuning = preload("res://data/tuning/world_director_tuning.tres")

var plot_def: PlotDef
var active: bool = false
var time_scale_debug: float = 1.0
var stage_index: int = -1
var stage_t: float = 0.0
var rank: int = 1

var _rank_cd_until: int = 0
var _blight: Dictionary = {} # Vector2i -> float
var _eval_t: float = 0.0
var _quiet_t: float = 0.0
var _grade_t: float = 0.0
var _blight_tier_shown: int = -1

var _enc_kind: int = -1
var _enc_actors: Array[EnemyActor] = []
var _enc_origin: Vector3 = Vector3.ZERO
var _enc_district: Vector2i = Vector2i.ZERO
var _fight_club_pending: bool = false

var _obj_actors: Array = [] # EnemyActor | RelayObjective for the active stage objective
var _wave: int = 0

var _player: PlayerController
var _player_was_dead: bool = false
var _env_cache: Environment
var _blight_props: Dictionary = {} # Vector2i -> Array[Node3D]
var _def_cache: Dictionary = {}


## Weighted pick (pure, unit-tested). `roll` in [0,1); returns EncounterKind or -1.
static func pick_encounter(weights: Dictionary, roll: float) -> int:
	var total: float = 0.0
	for kind: int in [0, 1, 2, 3]:
		total += float(weights.get(kind, 0.0))
	if total <= 0.0:
		return -1
	var r: float = clampf(roll, 0.0, 0.9999) * total
	var acc: float = 0.0
	for kind: int in [0, 1, 2, 3]:
		acc += float(weights.get(kind, 0.0))
		if r < acc:
			return kind
	return 3


static func blight_tier(value: float) -> int:
	if value >= 76.0:
		return 3
	if value >= 51.0:
		return 2
	if value >= 26.0:
		return 1
	return 0


func configure(p_plot: PlotDef, p_active: bool, speed_mult: float = 1.0) -> void:
	plot_def = p_plot
	active = p_active
	time_scale_debug = speed_mult
	if tuning == null:
		tuning = WorldDirectorTuning.new()
	if active and plot_def != null and not plot_def.stages.is_empty() and stage_index == -1:
		rank = plot_def.initial_rank
		_start_plot()


func _resolve_player() -> void:
	if _player == null:
		_player = GameState.get_first_player() as PlayerController


func _process(delta: float) -> void:
	if not active:
		return
	_resolve_player()
	var sd: float = delta * time_scale_debug
	_quiet_t += sd
	_check_player_death_rank()
	var stage: PlotStageDef = _current_stage()
	if stage != null:
		stage_t += sd
		if stage_t >= stage.duration_sec:
			_complete_stage(false)
	if _enc_kind >= 0 and _enc_kind != EncounterKind.FIGHT_CLUB and _player != null:
		if _player.global_position.distance_to(_enc_origin) > tuning.fail_radius_m:
			_fail_encounter()
	_eval_t += sd
	if _eval_t >= tuning.eval_interval_sec:
		_eval_t = 0.0
		_evaluate_encounter()
	_grade_t -= delta
	if _grade_t <= 0.0:
		_grade_t = 0.5
		_apply_current_chunk_blight_grade()


# --- Plot ---

func _current_stage() -> PlotStageDef:
	if plot_def == null or stage_index < 0 or stage_index >= plot_def.stages.size():
		return null
	return plot_def.stages[stage_index]


func _start_plot() -> void:
	stage_index = 0
	_enter_stage()


func _enter_stage() -> void:
	var stage: PlotStageDef = _current_stage()
	if stage == null:
		return
	stage_t = 0.0
	_wave = 0
	_clear_objective_actors()
	print("WorldDirector: plot stage %d '%s' — %s" % [stage_index, stage.stage_name, _objective_text_for(stage)])
	plot_stage_changed.emit(stage_index)
	var center: Vector3 = _district_center(stage.district)
	match stage.objective_kind:
		PlotStageDef.OBJ_DEFEAT_AGENTS:
			for i in stage.objective_count:
				var actor: EnemyActor = _spawn_enemy(&"controlled_civilian", _ring_pos(center, 14.0))
				_track_objective(actor)
		PlotStageDef.OBJ_DESTROY_RELAYS:
			for i in stage.objective_count:
				var relay := RelayObjective.new()
				relay.position = center + Vector3(-15.0 + float(i) * 30.0, 0.3, 10.0 - float(i) * 20.0)
				_add_to_world(relay)
				relay.destroyed.connect(_on_objective_actor_done)
				_obj_actors.append(relay)
		PlotStageDef.OBJ_SURVIVE_WAVES:
			_spawn_wave()


func _spawn_wave() -> void:
	var stage: PlotStageDef = _current_stage()
	var center: Vector3 = _district_center(stage.district)
	var count: int = 2 if _wave == 0 else 3
	for i in count:
		var actor: EnemyActor = _spawn_enemy(&"controlled_civilian", _ring_pos(center, 12.0))
		_track_objective(actor)
	if _wave >= 1:
		var rival: EnemyActor = _spawn_enemy(&"rival_hero", _ring_pos(center, 16.0))
		_track_objective(rival)
	print("WorldDirector: strike wave %d/%d incoming" % [_wave + 1, stage.objective_count])


func _track_objective(actor: EnemyActor) -> void:
	if actor == null:
		return
	_obj_actors.append(actor)
	actor.died.connect(_on_objective_actor_done)


func _on_objective_actor_done(_actor: Object) -> void:
	_obj_actors.erase(_actor)
	var stage: PlotStageDef = _current_stage()
	if stage == null:
		return
	if stage.objective_kind == PlotStageDef.OBJ_SURVIVE_WAVES:
		if not _obj_actors.is_empty():
			return
		_wave += 1
		if _wave < stage.objective_count:
			_spawn_wave()
		else:
			_complete_stage(true)
	elif _obj_actors.is_empty():
		_complete_stage(true)


func _clear_objective_actors() -> void:
	for actor: Object in _obj_actors:
		if is_instance_valid(actor):
			(actor as Node).queue_free()
	_obj_actors.clear()


func _complete_stage(foiled: bool) -> void:
	var stage: PlotStageDef = _current_stage()
	if stage == null:
		return
	if foiled:
		apply_blight(stage.district, -10.0)
		rank_down()
		print("WorldDirector: stage '%s' FOILED — blight down, rank %d" % [stage.stage_name, rank])
	else:
		apply_blight(stage.district, stage.blight_if_ignored)
		print("WorldDirector: stage '%s' SUCCEEDED (ignored) — %s blight %.0f" % [stage.stage_name, str(stage.district), get_blight(stage.district)])
	_clear_objective_actors()
	stage_index += 1
	if plot_def != null and stage_index >= plot_def.stages.size():
		stage_index = -2
		print("WorldDirector: plot complete — the Conductor's slice plan is spent (encounters continue)")
		plot_stage_changed.emit(stage_index)
		return
	_enter_stage()


## Debug/sim API (director_sim + city F-keys).
func debug_advance_stage() -> void:
	if active:
		_complete_stage(false)


func debug_foil_stage() -> void:
	if active:
		_complete_stage(true)


# --- Rank (Specs §8.4) ---

func rank_up(now_msec: int) -> bool:
	if now_msec < _rank_cd_until or rank >= 5:
		return false
	rank += 1
	_rank_cd_until = now_msec + RANK_COOLDOWN_MSEC
	rank_changed.emit(rank)
	print("WorldDirector: villain Power Rank UP -> ", rank)
	return true


func rank_down() -> void:
	var floor_rank: int = plot_def.initial_rank if plot_def != null else 1
	if rank > floor_rank:
		rank -= 1
		rank_changed.emit(rank)
		print("WorldDirector: villain Power Rank down -> ", rank)


## Sprint 10 (M9): boss defeated — plot resolves as foiled, blight relieves everywhere.
func on_boss_defeated() -> void:
	if stage_index >= 0:
		stage_index = -2
		_clear_objective_actors()
		plot_stage_changed.emit(stage_index)
	for coord: Variant in _blight.keys().duplicate():
		apply_blight(coord as Vector2i, -20.0)
	print("WorldDirector: Conductor defeated — plot spent, blight receding")


func _check_player_death_rank() -> void:
	if _player == null:
		return
	var dead: bool = _player.is_dead()
	if dead and not _player_was_dead:
		var stage: PlotStageDef = _current_stage()
		var villain_involved: bool = _enc_kind == EncounterKind.VILLAIN_AGENT or _enc_kind == EncounterKind.FIGHT_CLUB
		if stage != null and stage.objective_kind != PlotStageDef.OBJ_DESTROY_RELAYS:
			villain_involved = true
		if villain_involved:
			rank_up(Time.get_ticks_msec())
	_player_was_dead = dead


# --- Encounters (Specs §8.2/§8.3) ---

func _evaluate_encounter() -> void:
	if _enc_kind >= 0 or _player == null or tuning == null:
		return
	if _quiet_t < tuning.quiet_interval_sec:
		return
	if bool(_player.get_meta("in_interior", false)):
		return
	var district: Vector2i = ChunkStreamer.chunk_coord_of(_player.global_position, CHUNK_M)
	var weights: Dictionary = {
		EncounterKind.STREET_CRIME: tuning.weight_street_crime,
		EncounterKind.VILLAIN_AGENT: tuning.weight_villain_agent,
		EncounterKind.RIVAL_HERO: tuning.weight_rival_hero,
		EncounterKind.FIGHT_CLUB: tuning.weight_fight_club,
	}
	if get_blight(district) >= 50.0:
		weights[EncounterKind.VILLAIN_AGENT] = float(weights[EncounterKind.VILLAIN_AGENT]) * tuning.blight_high_agent_multiplier
	if HeatService.tier >= 2:
		weights[EncounterKind.RIVAL_HERO] = float(weights[EncounterKind.RIVAL_HERO]) * tuning.heat_rival_multiplier
	var kind: int = pick_encounter(weights, randf())
	if kind >= 0:
		_start_encounter(kind, district)


func debug_force_encounter(kind: int) -> void:
	if _player != null and _enc_kind < 0:
		_start_encounter(kind, ChunkStreamer.chunk_coord_of(_player.global_position, CHUNK_M))


func _start_encounter(kind: int, district: Vector2i) -> void:
	_enc_kind = kind
	_enc_district = district
	_enc_origin = _player.global_position if _player != null else Vector3.ZERO
	_enc_actors.clear()
	encounter_changed.emit(kind)
	print("WorldDirector: encounter ", kind, " in district ", district)
	match kind:
		EncounterKind.STREET_CRIME:
			_enc_actors.append(_spawn_enemy(&"thug", _ring_pos(_enc_origin, 16.0)))
			_enc_actors.append(_spawn_enemy(&"civilian", _ring_pos(_enc_origin, 18.0)))
		EncounterKind.VILLAIN_AGENT:
			var count: int = clampi(1 + rank, 2, 5)
			for i in count:
				_enc_actors.append(_spawn_enemy(&"controlled_civilian", _ring_pos(_enc_origin, 15.0)))
		EncounterKind.RIVAL_HERO:
			_enc_actors.append(_spawn_enemy(&"rival_hero", _ring_pos(_enc_origin, 18.0)))
		EncounterKind.FIGHT_CLUB:
			_fight_club_pending = true
			print("WorldDirector: fight-night rumor — enter the Club (south) to answer it")
	for actor: EnemyActor in _enc_actors:
		if actor != null:
			actor.died.connect(_on_enc_actor_died)


func on_player_entered_club() -> void:
	if _enc_kind != EncounterKind.FIGHT_CLUB or not _fight_club_pending:
		return
	_fight_club_pending = false
	_enc_origin = INTERIOR_ORIGIN + Vector3(0.0, 0.0, -2.0)
	for off: Vector3 in [Vector3(0.0, 0.4, 0.0), Vector3(-2.5, 0.4, 1.5), Vector3(2.5, 0.4, 1.5)]:
		var fighter: EnemyActor = _spawn_enemy(&"thug", INTERIOR_ORIGIN + off)
		_enc_actors.append(fighter)
		fighter.died.connect(_on_enc_actor_died)
	print("WorldDirector: fight club — clear the ring!")


func _on_enc_actor_died(_actor: EnemyActor) -> void:
	if _enc_kind < 0:
		return
	var remaining: int = 0
	for actor: EnemyActor in _enc_actors:
		if is_instance_valid(actor) and not actor.is_dead():
			# Street-crime victim civilian isn't a hostile: clearing the thug completes it.
			if _enc_kind == EncounterKind.STREET_CRIME and actor.def != null and actor.def.id == &"civilian":
				continue
			remaining += 1
	print("WorldDirector: encounter progress, %d left" % remaining)
	if remaining == 0:
		_complete_encounter()


func _complete_encounter() -> void:
	var kind: int = _enc_kind
	match kind:
		EncounterKind.STREET_CRIME:
			apply_blight(_enc_district, -2.0)
		EncounterKind.VILLAIN_AGENT:
			apply_blight(_enc_district, -5.0)
			rank_down()
		EncounterKind.FIGHT_CLUB:
			apply_blight(Vector2i(0, 1), -5.0)
	print("WorldDirector: encounter ", kind, " cleared")
	_clear_encounter()


func _fail_encounter() -> void:
	var kind: int = _enc_kind
	apply_blight(_enc_district, 2.0)
	print("WorldDirector: encounter ", kind, " failed (player fled) — blight creeps")
	_clear_encounter()


func _clear_encounter() -> void:
	for actor: EnemyActor in _enc_actors:
		if is_instance_valid(actor):
			actor.queue_free()
	_enc_actors.clear()
	_enc_kind = -1
	_fight_club_pending = false
	_quiet_t = 0.0
	encounter_changed.emit(-1)


# --- Blight (Specs §8.5) ---

func get_blight(coord: Vector2i) -> float:
	return float(_blight.get(coord, 0.0))


func apply_blight(coord: Vector2i, delta: float) -> void:
	var value: float = clampf(get_blight(coord) + delta, 0.0, 100.0)
	_blight[coord] = value
	blight_changed.emit(coord, value)
	_sync_blight_props(coord)


func _sync_blight_props(coord: Vector2i) -> void:
	var tier: int = blight_tier(get_blight(coord))
	var existing: Array = _blight_props.get(coord, []) as Array
	if tier >= 2 and existing.is_empty():
		var origin: Vector3 = Vector3(float(coord.x) * CHUNK_M, 0.0, float(coord.y) * CHUNK_M)
		var spots: Array[Vector3] = [Vector3(24.0, 2.2, 30.0), Vector3(68.0, 2.8, 66.0), Vector3(40.0, 2.0, 84.0)]
		var created: Array[Node3D] = []
		for spot: Vector3 in spots:
			var slab := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(4.0, 2.5, 0.3)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.16, 0.2, 0.18)
			bm.material = mat
			slab.mesh = bm
			slab.position = origin + spot
			slab.rotation.y = randf() * TAU
			_add_to_world(slab)
			created.append(slab)
		_blight_props[coord] = created
	elif tier < 2 and not existing.is_empty():
		for node: Node3D in existing:
			if is_instance_valid(node):
				node.queue_free()
		_blight_props.erase(coord)


func _apply_current_chunk_blight_grade() -> void:
	if _player == null:
		return
	var coord: Vector2i = ChunkStreamer.chunk_coord_of(_player.global_position, CHUNK_M)
	var tier: int = blight_tier(get_blight(coord))
	if tier == _blight_tier_shown:
		return
	_blight_tier_shown = tier
	var env: Environment = _find_environment()
	if env == null:
		return
	# Grade tiers only (visual): 0 baseline, 1 desat+fog, 2 stronger, 3 harsh.
	var sats: Array[float] = [0.85, 0.7, 0.55, 0.4]
	var fog_begins: Array[float] = [140.0, 90.0, 55.0, 30.0]
	env.adjustment_enabled = true
	env.adjustment_saturation = sats[tier]
	env.fog_depth_begin = fog_begins[tier]


func _find_environment() -> Environment:
	if _env_cache != null:
		return _env_cache
	for found: Node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var we := found as WorldEnvironment
		if we != null and we.environment != null:
			_env_cache = we.environment
			return _env_cache
	return null


# --- Objective text (HUDs) ---

func get_objective_text() -> String:
	var stage: PlotStageDef = _current_stage()
	if stage != null:
		match stage.objective_kind:
			PlotStageDef.OBJ_DEFEAT_AGENTS:
				return "Plot %s: defeat controlled civilians (%d left)" % [stage.stage_name, _obj_actors.size()]
			PlotStageDef.OBJ_DESTROY_RELAYS:
				return "Plot %s: destroy relays (%d left)" % [stage.stage_name, _obj_actors.size()]
			PlotStageDef.OBJ_SURVIVE_WAVES:
				return "Plot %s: survive wave %d/%d (%d left)" % [stage.stage_name, _wave + 1, stage.objective_count, _obj_actors.size()]
	if _enc_kind >= 0:
		match _enc_kind:
			EncounterKind.STREET_CRIME:
				return "Encounter: stop the robbery nearby"
			EncounterKind.VILLAIN_AGENT:
				return "Encounter: free the mind-controlled (%d left)" % _enc_actors.size()
			EncounterKind.RIVAL_HERO:
				return "Encounter: a rival hero wants a fight"
			EncounterKind.FIGHT_CLUB:
				return "Encounter: enter the Club (south) — fight night" if _fight_club_pending else "Encounter: clear the club ring"
	if stage_index == -2:
		return "Plot complete — the city still seethes"
	return "No active plot"


func _objective_text_for(stage: PlotStageDef) -> String:
	match stage.objective_kind:
		PlotStageDef.OBJ_DEFEAT_AGENTS:
			return "defeat the controlled in %s" % str(stage.district)
		PlotStageDef.OBJ_DESTROY_RELAYS:
			return "destroy the relays in %s" % str(stage.district)
		_:
			return "hold the tower grounds in %s" % str(stage.district)


# --- Persistence (Specs §8.4: rank+blight+plot survive save/load) ---

func snapshot() -> Dictionary:
	var blight_data: Dictionary = {}
	for coord: Variant in _blight.keys():
		var c := coord as Vector2i
		blight_data["%d,%d" % [c.x, c.y]] = float(_blight[coord])
	return {
		"version": SAVE_VERSION,
		"stage_index": stage_index,
		"stage_t": stage_t,
		"rank": rank,
		"rank_cd_until": _rank_cd_until,
		"blight": blight_data,
	}


func restore(data: Dictionary) -> bool:
	if int(data.get("version", 0)) != SAVE_VERSION:
		push_warning("WorldDirector: unsupported save version %s" % str(data.get("version", 0)))
		return false
	rank = int(data.get("rank", 1))
	_rank_cd_until = int(data.get("rank_cd_until", 0))
	_blight.clear()
	var blight_data: Dictionary = data.get("blight", {}) as Dictionary
	for key: String in blight_data.keys():
		var parts: PackedStringArray = key.split(",")
		if parts.size() == 2:
			_blight[Vector2i(int(parts[0]), int(parts[1]))] = float(blight_data[key])
	stage_index = int(data.get("stage_index", -1))
	if stage_index >= 0 and _current_stage() != null:
		_enter_stage()
		stage_t = float(data.get("stage_t", 0.0))
	for coord: Variant in _blight.keys():
		_sync_blight_props(coord as Vector2i)
	print("WorldDirector: restored (stage ", stage_index, ", rank ", rank, ")")
	return true


func save_to_file(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(snapshot(), "\t"))
	file.close()
	return true


func load_from_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	return restore(parsed as Dictionary)


# --- Spawning helpers ---

func _spawn_parent() -> Node:
	if _player != null and _player.get_parent() != null:
		return _player.get_parent()
	return get_tree().root


## Deferred world add (probe-caught): configure() runs inside scene _ready propagation,
## where plain add_child fails ("parent busy") and actors end up orphaned outside the tree.
func _add_to_world(node: Node) -> void:
	_spawn_parent().call_deferred("add_child", node)


func _district_center(coord: Vector2i) -> Vector3:
	return Vector3(float(coord.x) * CHUNK_M + 50.0, 0.3, float(coord.y) * CHUNK_M + 50.0)


func _ring_pos(center: Vector3, radius: float) -> Vector3:
	var angle: float = randf() * TAU
	var flat: Vector3 = center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
	var params := PhysicsRayQueryParameters3D.create(flat + Vector3.UP * 30.0, flat + Vector3.DOWN * 40.0, 1)
	var result: Dictionary = get_tree().root.get_world_3d().direct_space_state.intersect_ray(params)
	if result.is_empty():
		return flat + Vector3.UP * 0.3
	return (result["position"] as Vector3) + Vector3.UP * 0.2


func _spawn_enemy(def_id: StringName, pos: Vector3) -> EnemyActor:
	var def: EnemyDef = _def_cache.get(def_id, null) as EnemyDef
	if def == null:
		def = EnemyFactory.load_def(def_id)
		_def_cache[def_id] = def
	if def == null:
		push_warning("WorldDirector: missing enemy def " + String(def_id))
		return null
	var enemy: EnemyActor = EnemyFactory.make_enemy(def, pos)
	_add_to_world(enemy)
	enemy.died.connect(_grant_xp_for_kill)
	var police := get_tree().get_first_node_in_group("police_director")
	if police != null and police.has_method("track_enemy"):
		police.call("track_enemy", enemy)
	return enemy


func _grant_xp_for_kill(enemy: EnemyActor) -> void:
	if _player != null and _player.ability_runner != null and enemy != null and enemy.def != null:
		_player.ability_runner.gain_xp(enemy.def.xp_reward)
