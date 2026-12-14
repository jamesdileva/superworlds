# tests/destruction/destruction_tuning_test.gd
extends GdUnitTestSuite
## Sprint 05 (M4, Specs §5.2): debris budget defaults in script AND committed `.tres`
## (same drift guard as Movement/Combat tuning). Cap 200 is the AGENTS.md §7 hard rule.

func test_script_defaults() -> void:
	var t := DestructionTuning.new()
	assert_int(t.debris_cap).is_equal(200)
	assert_float(t.rubble_fade_sec).is_equal_approx(6.0, 0.0001)
	assert_float(t.detach_up_bias).is_equal_approx(0.35, 0.0001)


func test_committed_tres_loads() -> void:
	var loaded := load("res://data/tuning/destruction_tuning.tres") as DestructionTuning
	assert_object(loaded).is_not_null()
	assert_int(loaded.debris_cap).is_equal(200)
