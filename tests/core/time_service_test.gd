# tests/core/time_service_test.gd
extends GdUnitTestSuite
## Sprint 03 (M2, Specs §3.3): TimeService gates Engine.time_scale — request applies,
## double-request rejected, invalid params rejected, stop restores 1.0, compensation capped.
## NOTE: mutates Engine.time_scale; after_each always stops to avoid leaking slow-mo into other suites.

func after_test() -> void:
	TimeService.stop_slowmo()


func test_request_applies_world_scale_and_compensation() -> void:
	assert_bool(TimeService.request_slowmo(0.3, 30.0)).is_true()
	assert_bool(TimeService.is_active()).is_true()
	assert_float(TimeService.world_scale()).is_equal_approx(0.3, 0.0001)
	assert_float(TimeService.get_player_compensation()).is_equal_approx(3.3333, 0.001)


func test_second_request_rejected_while_active() -> void:
	assert_bool(TimeService.request_slowmo(0.25, 30.0)).is_true()
	assert_bool(TimeService.request_slowmo(0.5, 30.0)).is_false()
	assert_float(TimeService.world_scale()).is_equal_approx(0.25, 0.0001)


func test_invalid_params_rejected() -> void:
	assert_bool(TimeService.request_slowmo(1.0, 5.0)).is_false()
	assert_bool(TimeService.request_slowmo(0.0, 5.0)).is_false()
	assert_bool(TimeService.request_slowmo(0.3, 0.0)).is_false()
	assert_bool(TimeService.is_active()).is_false()


func test_stop_restores_normal_speed() -> void:
	assert_bool(TimeService.request_slowmo(0.2, 30.0)).is_true()
	TimeService.stop_slowmo()
	assert_bool(TimeService.is_active()).is_false()
	assert_float(TimeService.world_scale()).is_equal_approx(1.0, 0.0001)
	assert_float(TimeService.get_player_compensation()).is_equal_approx(1.0, 0.0001)


func test_compensation_cap_bounds_player_bonus() -> void:
	assert_bool(TimeService.request_slowmo(0.1, 30.0, 4.0)).is_true()
	assert_float(TimeService.get_player_compensation()).is_equal_approx(4.0, 0.0001) # 1/0.1=10 capped to 4
