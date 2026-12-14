# tests/core/save_system_test.gd
extends GdUnitTestSuite
## Sprint 11 (M10, Specs §11): save/load round-trip (player-absent sections still persist
## story/director state), version rejection, settings round-trip, reputation clamps.

func after_test() -> void:
	GameState.story_flags.clear()
	GameState.reputation = 0.0
	GameState.scramble_mode = GameState.ScrambleMode.FULL
	GameState.shake_scale = 1.0
	GameState.hitstop_scale = 1.0
	WorldDirector.rank = 1


func test_save_load_roundtrip_restores_story_and_rank() -> void:
	var path: String = "user://test_savegame.json"
	GameState.set_flag(&"met_tam", true)
	GameState.add_reputation(25.0)
	WorldDirector.rank = 3
	assert_bool(SaveSystem.save_game(path)).is_true()
	assert_bool(FileAccess.file_exists(path)).is_true()

	GameState.story_flags.clear()
	GameState.reputation = 0.0
	WorldDirector.rank = 1
	assert_bool(SaveSystem.load_game(path)).is_true()
	assert_bool(GameState.get_flag(&"met_tam")).is_true()
	assert_float(GameState.reputation).is_equal_approx(25.0, 0.0001)
	assert_int(WorldDirector.rank).is_equal(3)
	DirAccess.remove_absolute(path)


func test_unknown_version_rejected() -> void:
	var path: String = "user://test_savegame_bad.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 999}))
	file.close()
	assert_bool(SaveSystem.load_game(path)).is_false()
	DirAccess.remove_absolute(path)


func test_reputation_clamps() -> void:
	GameState.add_reputation(250.0)
	assert_float(GameState.reputation).is_equal_approx(100.0, 0.0001)
	GameState.add_reputation(-500.0)
	assert_float(GameState.reputation).is_equal_approx(-100.0, 0.0001)


func test_settings_roundtrip() -> void:
	GameState.scramble_mode = GameState.ScrambleMode.REDUCED
	GameState.shake_scale = 0.5
	GameState.hitstop_scale = 0.25
	assert_bool(SaveSystem.save_settings()).is_true()
	GameState.scramble_mode = GameState.ScrambleMode.FULL
	GameState.shake_scale = 1.0
	GameState.hitstop_scale = 1.0
	assert_bool(SaveSystem.load_settings()).is_true()
	assert_int(GameState.scramble_mode).is_equal(GameState.ScrambleMode.REDUCED)
	assert_float(GameState.shake_scale).is_equal_approx(0.5, 0.0001)
	assert_float(GameState.hitstop_scale).is_equal_approx(0.25, 0.0001)
