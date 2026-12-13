# tests/combat/health_component_test.gd
extends GdUnitTestSuite
## Sprint 04 (M3, Specs §4.1): HealthComponent rules — reduction, clamp, die-once,
## no damage/healing while dead, reset, zero amounts. (EventBus impact side-effects are
## fire-and-forget here; tier math is covered in damage_event_test.)

func _make_health(max_hp: float) -> HealthComponent:
	var health := HealthComponent.new()
	health.max_health = max_hp
	health.reset()
	add_child(auto_free(health))
	return health


func _event(amount: float, force: float = 0.0) -> DamageEvent:
	return DamageEvent.new(null, null, amount, DamageEvent.Type.IMPACT, Vector3(force, 0.0, 0.0))


func test_apply_damage_reduces_health() -> void:
	var health := _make_health(100.0)
	var dealt: float = health.apply_damage(_event(30.0))
	assert_float(dealt).is_equal_approx(30.0, 0.0001)
	assert_float(health.current_health).is_equal_approx(70.0, 0.0001)


func test_health_clamps_at_zero_and_dies_exactly_once() -> void:
	var health := _make_health(50.0)
	var deaths: Array[int] = [0] # array: lambdas capture locals by value
	health.died.connect(func() -> void: deaths[0] += 1)
	for _i in 3:
		health.apply_damage(_event(30.0))
	assert_float(health.current_health).is_equal_approx(0.0, 0.0001)
	assert_bool(health.is_dead()).is_true()
	assert_int(deaths[0]).is_equal(1)


func test_no_damage_or_healing_after_death_until_reset() -> void:
	var health := _make_health(10.0)
	health.apply_damage(_event(20.0))
	assert_float(health.apply_damage(_event(5.0))).is_equal_approx(0.0, 0.0001)
	health.heal(50.0)
	assert_bool(health.is_dead()).is_true()
	assert_float(health.current_health).is_equal_approx(0.0, 0.0001)
	health.reset()
	assert_bool(health.is_dead()).is_false()
	assert_float(health.current_health).is_equal_approx(10.0, 0.0001)


func test_zero_and_negative_amounts_are_noops() -> void:
	var health := _make_health(100.0)
	assert_float(health.apply_damage(_event(0.0))).is_equal_approx(0.0, 0.0001)
	assert_float(health.apply_damage(_event(-5.0))).is_equal_approx(0.0, 0.0001)
	assert_float(health.current_health).is_equal_approx(100.0, 0.0001)
