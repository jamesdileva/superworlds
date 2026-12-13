# tests/powers/ability_runner_test.gd
extends GdUnitTestSuite
## Sprint 03 (M2, Specs §3): runner bookkeeping without a world (owner-less casts): energy cost,
## cooldown blocking, unlock gating, XP level-up math, damage scaling. World effects are
## probe/playtest-verified in the power arena (no-owner casts skip execution by design).

func _make_runner() -> AbilityRunner:
	# Owner-less, out-of-tree on purpose: tests drive tick_cooldowns() manually (see header).
	var runner := AbilityRunner.new()
	runner.hero_def = load("res://data/heroes/flier_bruiser.tres") as HeroDef
	return auto_free(runner)


func test_hero_data_loads_five_abilities() -> void:
	var runner := _make_runner()
	assert_object(runner.hero_def).is_not_null()
	assert_int(runner.hero_def.abilities.size()).is_equal(5)
	assert_object(runner.get_def(&"punch")).is_not_null()
	assert_object(runner.get_def(&"slowmo")).is_not_null()


func test_unlock_gating_blocks_laser_at_level_1() -> void:
	var runner := _make_runner()
	assert_int(runner.level).is_equal(1)
	assert_bool(runner.try_cast_by_id(&"laser")).is_false() # unlock 5
	assert_bool(runner.try_cast_by_id(&"punch")).is_true() # unlock 1


func test_energy_cost_and_cooldown_block() -> void:
	var runner := _make_runner()
	runner.gain_xp(1000.0) # -> level 5 (100+200+300+400)
	assert_int(runner.level).is_equal(5)
	var before: float = runner.energy
	assert_bool(runner.try_cast_by_id(&"slam")).is_true()
	assert_float(runner.energy).is_equal_approx(before - 25.0, 0.0001)
	assert_bool(runner.try_cast_by_id(&"slam")).is_false() # on cooldown now
	runner.tick_cooldowns(6.0)
	assert_float(runner.cooldown_remaining(&"slam")).is_equal_approx(0.0, 0.0001)
	assert_bool(runner.try_cast_by_id(&"slam")).is_true()


func test_insufficient_energy_blocks_cast() -> void:
	var runner := _make_runner()
	runner.gain_xp(1000.0)
	runner.energy = 10.0 # slam costs 25
	assert_bool(runner.try_cast_by_id(&"slam")).is_false()


func test_xp_level_up_math() -> void:
	var runner := _make_runner()
	runner.gain_xp(100.0)
	assert_int(runner.level).is_equal(2)
	assert_float(runner.xp).is_equal_approx(0.0, 0.0001)
	runner.gain_xp(450.0) # L2->3 (200) + L3->4 (300) needs 500; 450 leaves 250 into L3
	assert_int(runner.level).is_equal(3)
	assert_float(runner.xp).is_equal_approx(250.0, 0.0001)


func test_damage_scaling_per_level() -> void:
	var runner := _make_runner()
	var punch_fx: EffectDef = runner.get_def(&"punch").effects[0]
	assert_float(runner.damage_for_level(punch_fx, 1)).is_equal_approx(18.0, 0.0001)
	assert_float(runner.damage_for_level(punch_fx, 11)).is_equal_approx(18.0 * 1.8, 0.0001) # +8%/level x10


func test_cast_denied_emits_reason() -> void:
	var runner := _make_runner()
	var reasons: Array[StringName] = []
	runner.cast_denied.connect(func(_def: AbilityDef, reason: StringName) -> void: reasons.append(reason))
	assert_bool(runner.try_cast_by_id(&"laser")).is_false() # locked at level 1
	assert_int(reasons.size()).is_equal(1)
	assert_bool(reasons[0] == &"locked").is_true()
	runner.gain_xp(1000.0)
	runner.energy = 0.0
	assert_bool(runner.try_cast_by_id(&"slam")).is_false()
	assert_int(reasons.size()).is_equal(2)
	assert_bool(reasons[1] == &"energy").is_true()


func test_quadrant_mapping() -> void:
	var runner := _make_runner()
	assert_int(runner.quadrant_of(Vector2(0.0, -1.0))).is_equal(0)
	assert_int(runner.quadrant_of(Vector2(1.0, 0.0))).is_equal(1)
	assert_int(runner.quadrant_of(Vector2(0.0, 1.0))).is_equal(2)
	assert_int(runner.quadrant_of(Vector2(-1.0, 0.0))).is_equal(3)
	assert_int(runner.quadrant_of(Vector2.ZERO)).is_equal(-1)
