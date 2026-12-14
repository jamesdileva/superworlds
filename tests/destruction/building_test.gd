# tests/destruction/building_test.gd
extends GdUnitTestSuite
## Sprint 05 (M4, Specs §5): damage routing + state machine on a 2x2x1 micro-building
## (4 chunks, 2 floor-regions). Events route through BuildingChunk like real ability hits.

func _make_building(id: StringName = &"test_unit") -> DestructibleBuilding:
	var def := BuildingDef.new()
	def.id = id
	def.cols = 2
	def.depth_segs = 1
	def.floors = 2
	def.region_health = 100.0
	def.width_m = 4.0
	def.depth_m = 2.0
	def.height_m = 4.0
	def.seed = 7
	var building := DestructibleBuilding.new()
	building.def = def
	add_child(auto_free(building))
	return building


func _ev(amount: float, force_mag: float, point: Vector3) -> DamageEvent:
	return DamageEvent.new(null, null, amount, DamageEvent.Type.IMPACT, Vector3(force_mag, 0.0, 0.0), [], point, true)


func test_light_hit_cracks_without_detaching() -> void:
	var building := _make_building()
	var chunk: BuildingChunk = building.get_first_attached_chunk()
	assert_object(chunk).is_not_null()
	chunk.apply_damage_event(_ev(20.0, 5.0, chunk.global_position))
	string_name_equals(building.state_name(), "Cracked")
	assert_int(building.get_detached_count()).is_equal(0)
	assert_float(building.get_region_hp(chunk.region)).is_equal_approx(80.0, 0.0001)


func test_heavy_hit_breaches() -> void:
	var building := _make_building()
	var chunk: BuildingChunk = building.get_first_attached_chunk()
	chunk.apply_damage_event(_ev(30.0, 16.0, chunk.global_position))
	string_name_equals(building.state_name(), "Breached")
	assert_bool(building.get_detached_count() > 0).is_true()


func test_region_collapse_chains_upward_to_rubble() -> void:
	var building := _make_building()
	var ground_chunk: BuildingChunk = building.get_first_attached_chunk() # region 0 (first built)
	ground_chunk.apply_damage_event(_ev(999.0, 30.0, ground_chunk.global_position))
	assert_int(building.get_detached_count()).is_equal(building.get_total_chunks())
	string_name_equals(building.state_name(), "Rubble")


func test_snapshot_restore_roundtrip() -> void:
	var source := _make_building(&"test_unit")
	var chunk: BuildingChunk = source.get_first_attached_chunk()
	chunk.apply_damage_event(_ev(30.0, 16.0, chunk.global_position))
	var snap: Dictionary = source.snapshot()

	var restored := _make_building(&"test_unit")
	restored.apply_snapshot(snap)
	assert_int(restored.get_detached_count()).is_equal(source.get_detached_count())
	string_name_equals(restored.state_name(), source.state_name())
	for r in 2:
		assert_float(restored.get_region_hp(r)).is_equal_approx(source.get_region_hp(r), 0.0001)


func string_name_equals(actual: String, expected: String) -> void:
	assert_bool(actual == expected).is_true()
