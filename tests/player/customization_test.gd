# tests/player/customization_test.gd
extends GdUnitTestSuite
## Sprint 11 (M10, Specs §10): customization state — cycles wrap, dict round-trip,
## corrupt-save clamping, and the standalone appearance file.

func _make_customization() -> Customization:
	var parent := Node3D.new()
	var pivot := Node3D.new()
	pivot.name = "MeshPivot"
	parent.add_child(pivot)
	var body := MeshInstance3D.new()
	body.name = "BodyMesh"
	body.mesh = CapsuleMesh.new()
	pivot.add_child(body)
	var nose := MeshInstance3D.new()
	nose.name = "Nose"
	nose.mesh = BoxMesh.new()
	pivot.add_child(nose)
	add_child(auto_free(parent))
	var comp := Customization.new()
	parent.add_child(comp)
	return comp


func test_cycles_wrap() -> void:
	var comp := _make_customization()
	var start_body: int = comp.body_idx
	comp.cycle_body()
	comp.cycle_body()
	comp.cycle_body()
	assert_int(comp.body_idx).is_equal(start_body)
	comp.toggle_mask()
	assert_bool(comp.mask_on).is_true()
	comp.toggle_mask()
	assert_bool(comp.mask_on).is_false()


func test_dict_roundtrip_and_clamps() -> void:
	var comp := _make_customization()
	comp.set_character_name("  Ada Lovelace  ")
	assert_bool(comp.character_name == "Ada Lovelace").is_true()
	comp.cycle_costume()
	comp.cycle_costume()
	comp.toggle_cape()
	var data: Dictionary = comp.to_dict()

	var restored := _make_customization()
	restored.from_dict(data)
	assert_bool(restored.character_name == "Ada Lovelace").is_true()
	assert_int(restored.costume_idx).is_equal(2)
	assert_bool(restored.cape_on).is_false()

	restored.from_dict({"body": 99, "face": -3, "name": "   "})
	assert_int(restored.body_idx).is_equal(Customization.BODY_COUNT - 1)
	assert_int(restored.face_idx).is_equal(0)
	assert_bool(restored.character_name == "Rook").is_true()


func test_file_roundtrip() -> void:
	var path: String = "user://test_customization.json"
	var comp := _make_customization()
	comp.set_character_name("Temp Name")
	assert_bool(comp.save_to_file(path)).is_true()
	var restored := _make_customization()
	restored.set_character_name("Someone Else")
	assert_bool(restored.load_from_file(path)).is_true()
	assert_bool(restored.character_name == "Temp Name").is_true()
	DirAccess.remove_absolute(path)
