# tests/ai/boss_test.gd
extends GdUnitTestSuite
## Sprint 10 (M9, Specs §8.6): scramble duration by accessibility mode/rank (hard 4 s cap),
## Backlash reflect with the 10% health floor, boss tuning defaults + committed `.tres`.

func test_scramble_duration_modes() -> void:
	var tuning := BossTuning.new()
	# FULL: base 3.0, +15%/rank above 1, capped at intent max 4.0.
	assert_float(ConductorBoss.scramble_duration_for(GameState.ScrambleMode.FULL, 1, tuning)).is_equal_approx(3.0, 0.0001)
	assert_float(ConductorBoss.scramble_duration_for(GameState.ScrambleMode.FULL, 3, tuning)).is_equal_approx(3.9, 0.0001)
	assert_float(ConductorBoss.scramble_duration_for(GameState.ScrambleMode.FULL, 5, tuning)).is_equal_approx(4.0, 0.0001)
	# REDUCED: half. WARNING_ONLY: never applied.
	assert_float(ConductorBoss.scramble_duration_for(GameState.ScrambleMode.REDUCED, 1, tuning)).is_equal_approx(1.5, 0.0001)
	assert_float(ConductorBoss.scramble_duration_for(GameState.ScrambleMode.WARNING_ONLY, 5, tuning)).is_equal_approx(0.0, 0.0001)


func test_backlash_reflect_floor() -> void:
	var tuning := BossTuning.new()
	assert_float(ConductorBoss.reflect_damage_amount(100.0, 100.0, tuning)).is_equal_approx(5.0, 0.0001)
	assert_float(ConductorBoss.reflect_damage_amount(12.0, 100.0, tuning)).is_equal_approx(2.0, 0.0001) # clamps at floor 10
	assert_float(ConductorBoss.reflect_damage_amount(10.0, 100.0, tuning)).is_equal_approx(0.0, 0.0001) # at floor: nothing
	assert_float(ConductorBoss.reflect_damage_amount(4.0, 100.0, tuning)).is_equal_approx(0.0, 0.0001) # below floor: nothing


func test_boss_tuning_defaults_and_tres() -> void:
	var t := BossTuning.new()
	assert_float(t.max_health).is_equal_approx(600.0, 0.0001)
	assert_float(t.health_floor_frac).is_equal_approx(0.1, 0.0001)
	var loaded := load("res://data/tuning/boss_tuning.tres") as BossTuning
	assert_object(loaded).is_not_null()
	assert_float(loaded.max_health).is_equal_approx(600.0, 0.0001)
	assert_float(loaded.backlash_duration_sec).is_equal_approx(4.0, 0.0001)
