# tests/combat/damage_event_test.gd
extends GdUnitTestSuite
## Sprint 04 (M3, Specs §4.1/§4.2): force magnitude + tier thresholds (CombatTuning defaults
## heavy 12 / massive 22) drive hitstop/shake/sparks tiers in ImpactService.

func test_force_magnitude_from_vector() -> void:
	var event := DamageEvent.new(null, null, 10.0, DamageEvent.Type.IMPACT, Vector3(3.0, 4.0, 0.0))
	assert_float(event.force_magnitude()).is_equal_approx(5.0, 0.0001)


func test_force_tiers() -> void:
	var tuning := CombatTuning.new()
	var cases: Array = [[0.0, 0], [5.0, 0], [12.0, 1], [21.9, 1], [22.0, 2], [40.0, 2]]
	for case: Array in cases:
		var event := DamageEvent.new(null, null, 1.0, DamageEvent.Type.IMPACT, Vector3(float(case[0]), 0.0, 0.0))
		assert_int(event.force_tier(tuning.force_heavy_threshold, tuning.force_massive_threshold)).is_equal(int(case[1]))


func test_event_defaults() -> void:
	var event := DamageEvent.new()
	assert_int(event.type).is_equal(DamageEvent.Type.IMPACT)
	assert_float(event.amount).is_equal_approx(0.0, 0.0001)
	assert_float(event.force_magnitude()).is_equal_approx(0.0, 0.0001)
