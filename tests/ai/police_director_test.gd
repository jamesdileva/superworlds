# tests/ai/police_director_test.gd
extends GdUnitTestSuite
## Sprint 08 (M7, Specs §6.2): pure decay math — grace window, unseen-near vs far rates,
## hide multiplier — plus dampener suppression strength/cap (Specs §6.3 fairness caps).

func test_decay_respects_unseen_grace() -> void:
	var t := HeatTuning.new()
	assert_float(PoliceDirector.decay_amount(50.0, 10.0, false, 20.0, 1.0, t)).is_equal_approx(50.0, 0.0001)
	assert_float(PoliceDirector.decay_amount(50.0, 19.9, false, 20.0, 1.0, t)).is_equal_approx(50.0, 0.0001)


func test_decay_rates_near_far_hidden() -> void:
	var t := HeatTuning.new()
	assert_float(PoliceDirector.decay_amount(50.0, 30.0, false, 20.0, 1.0, t)).is_equal_approx(49.0, 0.0001) # 1/s unseen-near
	assert_float(PoliceDirector.decay_amount(50.0, 30.0, false, 80.0, 1.0, t)).is_equal_approx(47.0, 0.0001) # 3/s far
	assert_float(PoliceDirector.decay_amount(50.0, 10.0, true, 20.0, 1.0, t)).is_equal_approx(48.0, 0.0001) # hidden: 2x1/s, grace 5s passed
	assert_float(PoliceDirector.decay_amount(0.5, 30.0, false, 80.0, 1.0, t)).is_equal_approx(0.0, 0.0001) # clamps at 0


func test_suppression_strength_and_cap() -> void:
	assert_float(DampenerUnit.strength_for_level(1)).is_equal_approx(1.0, 0.0001)
	assert_float(DampenerUnit.strength_for_level(11)).is_equal_approx(0.7, 0.0001) # -3%/level
	assert_float(DampenerUnit.strength_for_level(30)).is_equal_approx(0.4, 0.0001) # floor 40%
	assert_float(DampenerUnit.suppression_cap_sec(1.0)).is_equal_approx(4.0, 0.0001) # never over 4 s
	assert_float(DampenerUnit.suppression_cap_sec(0.4)).is_equal_approx(1.6, 0.0001)
