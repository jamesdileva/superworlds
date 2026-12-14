# tests/ai/heat_service_test.gd
extends GdUnitTestSuite
## Sprint 08 (M7, Specs §6): heat value/tier math on the autoload. after_test resets so
## no heat leaks between suites (director suites run in the same process).

func after_test() -> void:
	HeatService.reset()
	HeatService.villain_multiplier = 1.0


func test_tier_thresholds() -> void:
	var tuning := HeatTuning.new()
	assert_int(HeatService.tier_for_value(0.0, tuning)).is_equal(0)
	assert_int(HeatService.tier_for_value(9.9, tuning)).is_equal(0)
	assert_int(HeatService.tier_for_value(10.0, tuning)).is_equal(1)
	assert_int(HeatService.tier_for_value(29.9, tuning)).is_equal(1)
	assert_int(HeatService.tier_for_value(30.0, tuning)).is_equal(2)
	assert_int(HeatService.tier_for_value(50.0, tuning)).is_equal(3)
	assert_int(HeatService.tier_for_value(70.0, tuning)).is_equal(4)
	assert_int(HeatService.tier_for_value(90.0, tuning)).is_equal(5)
	assert_int(HeatService.tier_for_value(100.0, tuning)).is_equal(5)


func test_add_clamps_and_tier_signal_values() -> void:
	HeatService.reset()
	HeatService.add_heat(15.0)
	assert_float(HeatService.value).is_equal_approx(15.0, 0.0001)
	assert_int(HeatService.tier).is_equal(1)
	HeatService.add_heat(500.0)
	assert_float(HeatService.value).is_equal_approx(100.0, 0.0001)
	assert_int(HeatService.tier).is_equal(5)
	HeatService.set_heat(-10.0)
	assert_float(HeatService.value).is_equal_approx(0.0, 0.0001)
	assert_int(HeatService.tier).is_equal(0)


func test_villain_multiplier_scales_adds() -> void:
	HeatService.reset()
	HeatService.villain_multiplier = 1.5
	HeatService.add_heat(10.0)
	assert_float(HeatService.value).is_equal_approx(15.0, 0.0001)
