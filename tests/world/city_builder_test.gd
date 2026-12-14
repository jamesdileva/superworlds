# tests/world/city_builder_test.gd
extends GdUnitTestSuite
## Sprint 06 (M5, Specs §7): builder output shape — chunks have grounded content, doors,
## crowd; interiors have exactly their exit door. (Packed-scene serialization is covered
## by the city probe loading every chunk/interior through the threaded loader.)

func _count_type(root: Node, type_name: String) -> int:
	return root.find_children("*", type_name, true, false).size()


func test_market_chunk_has_doors_and_crowd() -> void:
	var chunk: Node3D = CityChunkBuilder.build_chunk(CityChunkBuilder.KIND_MARKET, 101)
	assert_object(chunk).is_not_null()
	assert_int(_count_type(chunk, "InteriorDoor")).is_equal(2) # apartment + office
	assert_bool(_count_type(chunk, "CrowdLite") > 0).is_true()
	assert_bool(chunk.get_child_count() > 10).is_true()
	chunk.free()


func test_ruined_chunk_has_rubble_content() -> void:
	var chunk: Node3D = CityChunkBuilder.build_chunk(CityChunkBuilder.KIND_RUINED, 202)
	assert_int(_count_type(chunk, "InteriorDoor")).is_equal(0)
	assert_bool(chunk.get_child_count() > 10).is_true()
	chunk.free()


func test_club_interior_has_single_exit_door() -> void:
	var interior: Node3D = CityChunkBuilder.build_interior(CityChunkBuilder.INT_CLUB)
	var doors: Array[Node] = interior.find_children("*", "InteriorDoor", true, false)
	assert_int(doors.size()).is_equal(1)
	var door := doors[0] as InteriorDoor
	assert_string_empty(door.interior_path)
	interior.free()


func assert_string_empty(s: String) -> void:
	assert_bool(s == "").is_true()
