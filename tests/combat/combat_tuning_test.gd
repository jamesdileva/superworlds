# tests/combat/combat_tuning_test.gd
extends GdUnitTestSuite
## Sprint 04 (M3, Specs §4.2): impact-package defaults in script AND committed `.tres`
## (same drift guard as MovementTuning).

func test_script_defaults_match_specs() -> void:
	var t := CombatTuning.new()
	assert_float(t.hitstop_light_sec).is_equal_approx(0.033, 0.0001)
	assert_float(t.hitstop_heavy_sec).is_equal_approx(0.083, 0.0001)
	assert_float(t.hitstop_massive_sec).is_equal_approx(0.15, 0.0001)
	assert_float(t.force_heavy_threshold).is_equal_approx(12.0, 0.0001)
	assert_float(t.force_massive_threshold).is_equal_approx(22.0, 0.0001)
	assert_float(t.shake_light).is_equal_approx(0.15, 0.0001)
	assert_float(t.shake_heavy).is_equal_approx(0.45, 0.0001)
	assert_float(t.shake_massive).is_equal_approx(0.9, 0.0001)
	assert_int(t.sparks_light).is_equal(6)
	assert_int(t.sparks_heavy).is_equal(14)
	assert_int(t.sparks_massive).is_equal(26)


func test_committed_tres_loads_with_same_values() -> void:
	var loaded := load("res://data/tuning/combat_tuning.tres") as CombatTuning
	assert_object(loaded).is_not_null()
	assert_float(loaded.hitstop_heavy_sec).is_equal_approx(0.083, 0.0001)
	assert_float(loaded.force_massive_threshold).is_equal_approx(22.0, 0.0001)
	assert_int(loaded.sparks_massive).is_equal(26)
