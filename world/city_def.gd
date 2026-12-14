class_name CityDef
extends Resource
## Sprint 06 (M5, Specs §7): authored chunk list for one world slice. Chunk kind ints are
## CityChunkBuilder.KIND_* constants (0 ruined, 1 market, 2 rail, 3 generic, 4 club district).
## World position of a chunk = Vector3(coord.x, 0, coord.y) * chunk_size_m (origin at corner).

@export var chunk_size_m: float = 100.0
@export var chunk_coords: Array[Vector2i] = []
@export var chunk_kinds: Array[int] = []
@export var chunk_seeds: Array[int] = []


func has_chunk(coord: Vector2i) -> bool:
	return chunk_coords.has(coord)


func index_of(coord: Vector2i) -> int:
	return chunk_coords.find(coord)


func kind_at(coord: Vector2i) -> int:
	var i: int = index_of(coord)
	return chunk_kinds[i] if i >= 0 and i < chunk_kinds.size() else -1


func seed_at(coord: Vector2i) -> int:
	var i: int = index_of(coord)
	return chunk_seeds[i] if i >= 0 and i < chunk_seeds.size() else 0
