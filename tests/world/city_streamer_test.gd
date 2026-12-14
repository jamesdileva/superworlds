# tests/world/city_streamer_test.gd
extends GdUnitTestSuite
## Sprint 06 (M5, Specs §7): pure streamer math — coverage sets, velocity prediction,
## max-safe-speed tiers, and the committed CityDef load. Threaded loading itself is
## probe-verified in the city slice (headless can't assert wall-clock hitch budgets).

func _make_def() -> CityDef:
	return load("res://data/city/slice_city.tres") as CityDef


func test_city_def_loads_slice_layout() -> void:
	var def := _make_def()
	assert_object(def).is_not_null()
	assert_int(def.chunk_coords.size()).is_equal(5)
	assert_bool(def.has_chunk(Vector2i(0, 0))).is_true() # Ruined Core
	assert_bool(def.has_chunk(Vector2i(0, -1))).is_true() # Market north
	assert_bool(def.has_chunk(Vector2i(2, 2))).is_false()
	assert_int(def.kind_at(Vector2i(1, 0))).is_equal(CityChunkBuilder.KIND_RAIL)


func test_needed_chunks_radius_covers_slice_from_center() -> void:
	var def := _make_def()
	var needed: Array[Vector2i] = ChunkStreamer.needed_chunks(def, Vector3(50.0, 0.0, 50.0), Vector3.ZERO, 1)
	assert_int(needed.size()).is_equal(5) # center + 4 arms all within Chebyshev 1


func test_needed_chunks_excludes_far_district() -> void:
	var def := _make_def()
	var needed: Array[Vector2i] = ChunkStreamer.needed_chunks(def, Vector3(50.0, 0.0, -50.0), Vector3.ZERO, 1)
	assert_bool(needed.has(Vector2i(0, -1))).is_true() # market (current)
	assert_bool(needed.has(Vector2i(0, 1))).is_false() # club district two chunks south


func test_needed_chunks_velocity_prediction() -> void:
	var def := _make_def()
	# Radius 0 isolates prediction: at cruise northward from the club chunk, (0,0) must appear.
	var needed: Array[Vector2i] = ChunkStreamer.needed_chunks(def, Vector3(50.0, 0.0, 150.0), Vector3(0.0, 0.0, -60.0), 0)
	assert_bool(needed.has(Vector2i(0, 1))).is_true()
	assert_bool(needed.has(Vector2i(0, 0))).is_true()


func test_max_safe_speed_tiers() -> void:
	var both: Array = [Vector2i(0, 0), Vector2i(0, -1)]
	var pos := Vector3(50.0, 0.0, 50.0)
	var vel := Vector3(0.0, 0.0, -60.0)
	assert_float(ChunkStreamer.compute_max_safe_speed(both, pos, vel, 100.0, 60.0)).is_equal_approx(60.0, 0.0001)
	assert_float(ChunkStreamer.compute_max_safe_speed([Vector2i(0, 0)], pos, vel, 100.0, 60.0)).is_equal_approx(30.0, 0.0001)
	assert_float(ChunkStreamer.compute_max_safe_speed([], pos, vel, 100.0, 60.0)).is_equal_approx(12.0, 0.0001)
	assert_float(ChunkStreamer.compute_max_safe_speed([], pos, Vector3.ZERO, 100.0, 60.0)).is_equal_approx(60.0, 0.0001)
