# tests/core/time_service_test.gd
extends GdUnitTestSuite
## Sprint 03/04 (M2/M3, Specs §3.3/§4.2): TimeService gates Engine.time_scale.
## NOTE: mutates Engine.time_scale and may contend with hitstops leaked from combat suites
## (health tests emit impacts) — helpers pump expiry so each test starts from a clean 1.0.

func after_test() -> void:
	TimeService.stop_slowmo()
	_pump_hitstop_expiry()


func _pump_hitstop_expiry() -> void:
	# Hitstop expiry is msec-based; nudge the clock check until it lapses (max ~200 ms).
	for _i in 40:
		if not TimeService.is_hitstop_active():
			return
		OS.delay_msec(5)
		TimeService._process(0.0)


func test_request_applies_world_scale_and_compensation() -> void:
	_pump_hitstop_expiry()
	assert_bool(TimeService.request_slowmo(0.3, 30.0)).is_true()
	assert_bool(TimeService.is_active()).is_true()
	assert_float(TimeService.world_scale()).is_equal_approx(0.3, 0.0001)
	assert_float(TimeService.get_player_compensation()).is_equal_approx(3.3333, 0.001)


func test_second_request_rejected_while_active() -> void:
	_pump_hitstop_expiry()
	assert_bool(TimeService.request_slowmo(0.25, 30.0)).is_true()
	assert_bool(TimeService.request_slowmo(0.5, 30.0)).is_false()
	assert_float(TimeService.world_scale()).is_equal_approx(0.25, 0.0001)


func test_invalid_params_rejected() -> void:
	_pump_hitstop_expiry()
	assert_bool(TimeService.request_slowmo(1.0, 5.0)).is_false()
	assert_bool(TimeService.request_slowmo(0.0, 5.0)).is_false()
	assert_bool(TimeService.request_slowmo(0.3, 0.0)).is_false()
	assert_bool(TimeService.is_active()).is_false()


func test_stop_restores_normal_speed() -> void:
	_pump_hitstop_expiry()
	assert_bool(TimeService.request_slowmo(0.2, 30.0)).is_true()
	TimeService.stop_slowmo()
	assert_bool(TimeService.is_active()).is_false()
	assert_float(TimeService.world_scale()).is_equal_approx(1.0, 0.0001)
	assert_float(TimeService.get_player_compensation()).is_equal_approx(1.0, 0.0001)


func test_slowmo_request_during_hitstop_queues_and_starts_on_expiry() -> void:
	_pump_hitstop_expiry()
	assert_bool(TimeService.request_hitstop(0.001)).is_true()
	assert_bool(TimeService.request_slowmo(0.3, 30.0)).is_true() # queued, not rejected
	assert_bool(TimeService.is_active()).is_false()
	for _i in 20: # pump msec expiry until the queued slow-mo starts (max ~100 ms)
		if TimeService.is_active():
			break
		OS.delay_msec(5)
		TimeService._process(0.0)
	assert_bool(TimeService.is_active()).is_true()
	assert_float(TimeService.world_scale()).is_equal_approx(0.3, 0.0001)


func test_compensation_cap_bounds_player_bonus() -> void:
	_pump_hitstop_expiry()
	assert_bool(TimeService.request_slowmo(0.1, 30.0, 4.0)).is_true()
	assert_float(TimeService.get_player_compensation()).is_equal_approx(4.0, 0.0001) # 1/0.1=10 capped to 4
