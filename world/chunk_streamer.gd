class_name ChunkStreamer
extends Node3D
## Sprint 06 (M5, Specs §7): threaded chunk streamer. Loads packed chunk scenes around the
## player (3x3 Chebyshev radius + one velocity-predicted chunk) via
## `ResourceLoader.load_threaded_request`, instantiates at most 2 per frame, unloads the rest.
## Also owns `max_safe_speed()` — flight clamps smoothly to it (Specs §2.2: streaming sets the cap).

signal chunk_loaded(chunk_node: Node3D, coord: Vector2i)
signal chunk_unloading(chunk_node: Node3D, coord: Vector2i)

const KIND_PATHS: Array[String] = [
	"res://world/chunks/chunk_ruined.tscn",
	"res://world/chunks/chunk_market.tscn",
	"res://world/chunks/chunk_rail.tscn",
	"res://world/chunks/chunk_generic.tscn",
	"res://world/chunks/chunk_club.tscn",
]
const MAX_INSTANTIATE_PER_FRAME: int = 2
const REFRESH_SEC: float = 0.25

@export var city_def: CityDef
@export var load_radius: int = 1
@export var cruise_speed_cap: float = 60.0

var _loaded: Dictionary = {} # Vector2i -> Node3D
var _loading: Dictionary = {} # Vector2i -> path
var _target: Node3D
var _refresh_t: float = 0.0


static func chunk_coord_of(pos: Vector3, chunk_size: float) -> Vector2i:
	return Vector2i(floori(pos.x / chunk_size), floori(pos.z / chunk_size))


## Pure coverage math (unit-tested): player chunk ± radius, plus the chunk the player will
## reach in ~1.5 s at current velocity (prediction). Only def-authored chunks are included.
static func needed_chunks(def: CityDef, player_pos: Vector3, velocity: Vector3, radius: int = 1) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if def == null:
		return result
	var center: Vector2i = chunk_coord_of(player_pos, def.chunk_size_m)
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var coord := Vector2i(center.x + dx, center.y + dy)
			if def.has_chunk(coord) and not result.has(coord):
				result.append(coord)
	var flat_vel := Vector3(velocity.x, 0.0, velocity.z)
	if flat_vel.length() > 20.0:
		var ahead_pos: Vector3 = player_pos + flat_vel.normalized() * (flat_vel.length() * 1.5)
		var ahead_coord: Vector2i = chunk_coord_of(ahead_pos, def.chunk_size_m)
		if def.has_chunk(ahead_coord) and not result.has(ahead_coord):
			result.append(ahead_coord)
	return result


## Pure speed-cap math (unit-tested): full cruise only when current AND lookahead chunks
## are ready; half cruise on the edge; crawl when even the current chunk is missing.
static func compute_max_safe_speed(loaded_keys: Array, player_pos: Vector3, velocity: Vector3, chunk_size: float, cap: float) -> float:
	var flat_vel := Vector3(velocity.x, 0.0, velocity.z)
	if flat_vel.length() < 1.0:
		return cap
	var current_coord: Vector2i = chunk_coord_of(player_pos, chunk_size)
	var ahead_pos: Vector3 = player_pos + flat_vel.normalized() * (flat_vel.length() * 1.5)
	var ahead_coord: Vector2i = chunk_coord_of(ahead_pos, chunk_size)
	var has_current: bool = loaded_keys.has(current_coord)
	var has_ahead: bool = loaded_keys.has(ahead_coord)
	if has_current and has_ahead:
		return cap
	if has_current:
		return minf(cap * 0.5, 30.0)
	return 12.0


func _ready() -> void:
	add_to_group("chunk_streamer")
	if city_def == null:
		city_def = load("res://data/city/slice_city.tres") as CityDef


func _resolve_target() -> void:
	if _target == null:
		_target = GameState.get_first_player()


func is_chunk_loaded(coord: Vector2i) -> bool:
	return _loaded.has(coord)


func loaded_count() -> int:
	return _loaded.size()


func loaded_coords() -> Array:
	return _loaded.keys()


func max_safe_speed() -> float:
	_resolve_target()
	if _target == null or city_def == null:
		return cruise_speed_cap
	var vel: Vector3 = Vector3.ZERO
	if _target is CharacterBody3D:
		vel = (_target as CharacterBody3D).velocity
	return compute_max_safe_speed(_loaded.keys(), _target.global_position, vel, city_def.chunk_size_m, cruise_speed_cap)


func _process(delta: float) -> void:
	_poll_loads()
	_refresh_t -= delta
	if _refresh_t > 0.0:
		return
	_refresh_t = REFRESH_SEC
	_resolve_target()
	if _target == null or city_def == null:
		return
	var vel: Vector3 = Vector3.ZERO
	if _target is CharacterBody3D:
		vel = (_target as CharacterBody3D).velocity
	var needed: Array[Vector2i] = needed_chunks(city_def, _target.global_position, vel, load_radius)

	# Start loads for missing chunks.
	for coord: Vector2i in needed:
		if _loaded.has(coord) or _loading.has(coord):
			continue
		var kind: int = city_def.kind_at(coord)
		if kind < 0 or kind >= KIND_PATHS.size():
			continue
		var path: String = KIND_PATHS[kind]
		_loading[coord] = path
		ResourceLoader.load_threaded_request(path)

	# Unload everything outside the needed set.
	var to_unload: Array[Vector2i] = []
	for coord: Variant in _loaded.keys():
		if not needed.has(coord as Vector2i):
			to_unload.append(coord as Vector2i)
	for coord: Vector2i in to_unload:
		var node: Node3D = _loaded[coord] as Node3D
		_loaded.erase(coord)
		chunk_unloading.emit(node, coord)
		node.queue_free()


## Poll threaded loads; instantiate at most MAX_INSTANTIATE_PER_FRAME ready chunks per tick.
func _poll_loads() -> void:
	var instantiated: int = 0
	var finished: Array = []
	for coord: Variant in _loading.keys():
		if instantiated >= MAX_INSTANTIATE_PER_FRAME:
			break
		var c: Vector2i = coord as Vector2i
		var path: String = _loading[c] as String
		var status: int = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var scene := ResourceLoader.load_threaded_get(path) as PackedScene
			if scene != null:
				var node: Node3D = scene.instantiate() as Node3D
				node.position = Vector3(float(c.x) * city_def.chunk_size_m, 0.0, float(c.y) * city_def.chunk_size_m)
				add_child(node)
				_loaded[c] = node
				chunk_loaded.emit(node, c)
				instantiated += 1
			finished.append(c)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_warning("ChunkStreamer: threaded load failed for %s (chunk %s)" % [path, str(c)])
			finished.append(c)
	for coord: Variant in finished:
		_loading.erase(coord)
