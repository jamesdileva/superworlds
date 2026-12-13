# tests/player/movement_tuning_test.gd
extends GdUnitTestSuite
## Sprint 02 (M1, Specs §2): script defaults ARE the spec starting values, and the committed
## `.tres` must load with the same values (guards serialization drift and accidental re-tuning
## without a test update). Balance numbers change here deliberately, per spec/playtest.

func test_script_defaults_match_system_specs() -> void:
	var t := MovementTuning.new()
	assert_float(t.walk_speed).is_equal_approx(3.0, 0.0001)
	assert_float(t.run_speed).is_equal_approx(8.0, 0.0001)
	assert_float(t.sprint_speed).is_equal_approx(18.0, 0.0001)
	assert_float(t.jump_height).is_equal_approx(1.4, 0.0001)
	assert_float(t.slide_min_speed).is_equal_approx(10.0, 0.0001)
	assert_float(t.slide_duration).is_equal_approx(1.2, 0.0001)
	assert_float(t.vault_max_height).is_equal_approx(1.2, 0.0001)
	assert_float(t.mantle_max_height).is_equal_approx(2.5, 0.0001)
	assert_float(t.wallrun_duration).is_equal_approx(4.0, 0.0001)
	assert_float(t.coyote_time).is_equal_approx(0.12, 0.0001)
	assert_float(t.input_buffer_time).is_equal_approx(0.15, 0.0001)
	assert_float(t.hover_speed).is_equal_approx(12.0, 0.0001)
	assert_float(t.cruise_speed).is_equal_approx(60.0, 0.0001)
	assert_float(t.cruise_accel_time).is_equal_approx(1.5, 0.0001)
	assert_float(t.cruise_turn_rate_deg).is_equal_approx(90.0, 0.0001)
	assert_float(t.hover_turn_rate_deg).is_equal_approx(270.0, 0.0001)
	assert_float(t.fov_base).is_equal_approx(70.0, 0.0001)
	assert_float(t.fov_cruise).is_equal_approx(100.0, 0.0001)
	assert_float(t.flight_takeoff_hold_time).is_equal_approx(0.4, 0.0001) # gate polish hold-to-fly


func test_committed_tres_loads_with_spec_values() -> void:
	var loaded := load("res://data/tuning/movement_tuning.tres") as MovementTuning
	assert_object(loaded).is_not_null()
	assert_float(loaded.walk_speed).is_equal_approx(3.0, 0.0001)
	assert_float(loaded.run_speed).is_equal_approx(8.0, 0.0001)
	assert_float(loaded.sprint_speed).is_equal_approx(18.0, 0.0001)
	assert_float(loaded.cruise_speed).is_equal_approx(60.0, 0.0001)
	assert_float(loaded.fov_cruise).is_equal_approx(100.0, 0.0001)
	assert_float(loaded.flight_takeoff_hold_time).is_equal_approx(0.4, 0.0001)


func test_jump_velocity_formula() -> void:
	var t := MovementTuning.new()
	# sqrt(2 * 9.8 * 1.4) = 5.2383
	assert_float(t.jump_velocity(9.8)).is_equal_approx(5.2383, 0.001)


func test_flight_fov_interpolates_and_clamps() -> void:
	var t := MovementTuning.new()
	assert_float(t.flight_fov(0.0)).is_equal_approx(70.0, 0.0001)
	assert_float(t.flight_fov(0.5)).is_equal_approx(85.0, 0.0001)
	assert_float(t.flight_fov(1.0)).is_equal_approx(100.0, 0.0001)
	assert_float(t.flight_fov(2.0)).is_equal_approx(100.0, 0.0001)
