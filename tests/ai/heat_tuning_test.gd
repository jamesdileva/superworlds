# tests/ai/heat_tuning_test.gd
extends GdUnitTestSuite
## Sprint 08 (M7, Specs §6): tuning defaults in script AND committed `.tres` (drift guard).

func test_script_defaults() -> void:
	var t := HeatTuning.new()
	assert_float(t.tier1_at).is_equal_approx(10.0, 0.0001)
	assert_float(t.tier2_at).is_equal_approx(30.0, 0.0001)
	assert_float(t.tier3_at).is_equal_approx(50.0, 0.0001)
	assert_float(t.decay_unseen_per_sec).is_equal_approx(1.0, 0.0001)
	assert_float(t.decay_far_per_sec).is_equal_approx(3.0, 0.0001)
	assert_float(t.unseen_grace_sec).is_equal_approx(20.0, 0.0001)
	assert_float(t.villain_multiplier).is_equal_approx(1.5, 0.0001)
	assert_int(t.tier1_cops).is_equal(2)


func test_committed_tres_loads() -> void:
	var loaded := load("res://data/tuning/heat_tuning.tres") as HeatTuning
	assert_object(loaded).is_not_null()
	assert_float(loaded.tier3_at).is_equal_approx(50.0, 0.0001)
	assert_int(loaded.tier3_dampeners).is_equal(1)


func test_nearest_respawn_pos() -> void:
	var points: Array[Vector3] = [Vector3(100.0, 0.0, 0.0), Vector3(0.0, 0.0, 10.0), Vector3(0.0, 0.0, -50.0)]
	var nearest: Vector3 = PlayerController.nearest_respawn_pos(Vector3(2.0, 0.0, 8.0), points)
	assert_float(nearest.z).is_equal_approx(10.0, 0.0001)
	var empty: Array[Vector3] = []
	assert_float(PlayerController.nearest_respawn_pos(Vector3(1.0, 2.0, 3.0), empty).y).is_equal_approx(2.0, 0.0001)
