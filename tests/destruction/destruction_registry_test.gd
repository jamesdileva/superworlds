# tests/destruction/destruction_registry_test.gd
extends GdUnitTestSuite
## Sprint 05 (M4, Specs §5.2): per-building-ID persistence — snapshot dict round-trip,
## JSON file round-trip, and version-mismatch rejection (migration seam for M10 SaveSystem).

func _make_building(id: StringName = &"persist_unit") -> DestructibleBuilding:
	var def := BuildingDef.new()
	def.id = id
	def.cols = 2
	def.depth_segs = 1
	def.floors = 2
	def.region_health = 100.0
	def.width_m = 4.0
	def.depth_m = 2.0
	def.height_m = 4.0
	def.seed = 11
	var building := DestructibleBuilding.new()
	building.def = def
	add_child(auto_free(building))
	return building


func _damage(building: DestructibleBuilding) -> void:
	var chunk: BuildingChunk = building.get_first_attached_chunk()
	var event := DamageEvent.new(null, null, 30.0, DamageEvent.Type.IMPACT, Vector3(16.0, 0.0, 0.0), [], chunk.global_position, true)
	chunk.apply_damage_event(event)


func test_snapshot_restore_by_id() -> void:
	var source := _make_building()
	_damage(source)
	var reg_source := DestructionRegistry.new()
	add_child(auto_free(reg_source))
	reg_source.register(source)
	var snap: Dictionary = reg_source.snapshot_all()

	var restored := _make_building()
	var reg_restored := DestructionRegistry.new()
	add_child(auto_free(reg_restored))
	reg_restored.register(restored)
	assert_bool(reg_restored.restore_all(snap)).is_true()
	assert_int(restored.get_detached_count()).is_equal(source.get_detached_count())
	assert_bool(restored.get_detached_count() > 0).is_true()


func test_json_file_roundtrip() -> void:
	var path: String = "user://test_destruction_save.json"
	var source := _make_building()
	_damage(source)
	var reg_source := DestructionRegistry.new()
	add_child(auto_free(reg_source))
	reg_source.register(source)
	assert_bool(reg_source.save_to_file(path)).is_true()

	var restored := _make_building()
	var reg_restored := DestructionRegistry.new()
	add_child(auto_free(reg_restored))
	reg_restored.register(restored)
	assert_bool(reg_restored.load_from_file(path)).is_true()
	assert_int(restored.get_detached_count()).is_equal(source.get_detached_count())
	DirAccess.remove_absolute(path)


func test_version_mismatch_rejected() -> void:
	var reg := DestructionRegistry.new()
	add_child(auto_free(reg))
	assert_bool(reg.restore_all({"version": 999, "buildings": {}})).is_false()
