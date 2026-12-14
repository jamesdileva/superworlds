# tests/world/world_director_test.gd
extends GdUnitTestSuite
## Sprint 09 (M8, Specs §8): rank caps/cooldown, blight clamps/tiers, encounter pick,
## Conductor plot data shape, and a pure-state snapshot round-trip (no scene spawns:
## stage stays -1 so restore never enters a stage).

func _make_director() -> Node:
	var director: Node = (load("res://world/world_director.gd") as GDScript).new()
	add_child(auto_free(director))
	return director


func test_conductor_plot_data() -> void:
	var plot := load("res://data/plots/conductor_plot.tres") as PlotDef
	assert_object(plot).is_not_null()
	assert_int(plot.stages.size()).is_equal(3)
	assert_bool(plot.stages[0].stage_name == "Recruit").is_true()
	assert_int(plot.stages[1].objective_kind).is_equal(PlotStageDef.OBJ_DESTROY_RELAYS)
	assert_float(plot.stages[2].duration_sec).is_equal_approx(360.0, 0.0001)


func test_encounter_pick_boundaries() -> void:
	var weights: Dictionary = {0: 3.0, 1: 2.0, 2: 1.0, 3: 1.0} # total 7
	assert_int(WorldDirector.pick_encounter(weights, 0.0)).is_equal(0)
	assert_int(WorldDirector.pick_encounter(weights, 0.5)).is_equal(1) # 3.5 in [3,5)
	assert_int(WorldDirector.pick_encounter(weights, 0.99)).is_equal(3)
	assert_int(WorldDirector.pick_encounter({}, 0.5)).is_equal(-1)


func test_rank_up_cooldown_and_cap() -> void:
	var director: Node = _make_director()
	assert_bool(director.call("rank_up", 0)).is_true()
	assert_int(int(director.get("rank"))).is_equal(2)
	assert_bool(director.call("rank_up", 1000)).is_false() # 10-min cooldown
	assert_bool(director.call("rank_up", 600001)).is_true()
	assert_int(int(director.get("rank"))).is_equal(3)
	director.call("rank_down")
	assert_int(int(director.get("rank"))).is_equal(2)


func test_blight_clamps_and_tiers() -> void:
	var director: Node = _make_director()
	director.call("apply_blight", Vector2i(0, -1), 150.0)
	assert_float(float(director.call("get_blight", Vector2i(0, -1)))).is_equal_approx(100.0, 0.0001)
	director.call("apply_blight", Vector2i(0, -1), -250.0)
	assert_float(float(director.call("get_blight", Vector2i(0, -1)))).is_equal_approx(0.0, 0.0001)
	assert_int(WorldDirector.blight_tier(25.0)).is_equal(0)
	assert_int(WorldDirector.blight_tier(26.0)).is_equal(1)
	assert_int(WorldDirector.blight_tier(51.0)).is_equal(2)
	assert_int(WorldDirector.blight_tier(76.0)).is_equal(3)


func test_snapshot_restore_roundtrip() -> void:
	var source: Node = _make_director()
	source.set("rank", 3)
	source.call("apply_blight", Vector2i(1, 0), 42.0)
	var snap: Dictionary = source.call("snapshot") as Dictionary

	var restored: Node = _make_director()
	assert_bool(bool(restored.call("restore", snap))).is_true()
	assert_int(int(restored.get("rank"))).is_equal(3)
	assert_float(float(restored.call("get_blight", Vector2i(1, 0)))).is_equal_approx(42.0, 0.0001)
	assert_bool(bool(restored.call("restore", {"version": 999}))).is_false()
