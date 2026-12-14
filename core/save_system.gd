extends Node
## Sprint 11 (M10, Specs §11): versioned JSON save, atomic writes (tmp + rename),
## migration seam, and the separate settings file. Single source of truth stays GameState;
## this autoload only serializes slices owned by their systems (player/story/director/
## destruction). Heat is recorded for debugging but RESET on load (Specs: heat resets).
## No class_name: autoload identifier IS the API.

signal saved(path: String)
signal loaded(path: String)

const SAVE_VERSION: int = 1
const SETTINGS_VERSION: int = 1
const SAVE_PATH: String = "user://savegame.json"
const SETTINGS_PATH: String = "user://settings.json"


func _ready() -> void:
	load_settings()


# --- Game save ---

func collect_state() -> Dictionary:
	var data: Dictionary = {
		"version": SAVE_VERSION,
		"player": {},
		"story": {"flags": GameState.story_flags.duplicate(), "reputation": GameState.reputation},
		"world_director": WorldDirector.snapshot(),
		"destruction": {},
		"heat": HeatService.value,
	}
	var player := GameState.get_first_player() as PlayerController
	if player != null:
		var section: Dictionary = {"level": 1, "xp": 0.0, "energy": 100.0, "health": 100.0, "customization": {}}
		if player.ability_runner != null:
			section["level"] = player.ability_runner.level
			section["xp"] = player.ability_runner.xp
			section["energy"] = player.ability_runner.energy
		section["health"] = player.get_current_health()
		if player.customization != null:
			section["customization"] = player.customization.to_dict()
		data["player"] = section
	var registry := get_tree().get_first_node_in_group("destruction_registry")
	if registry != null and registry.has_method("snapshot_all"):
		data["destruction"] = registry.call("snapshot_all")
	return data


func apply_state(data: Dictionary) -> bool:
	var version: int = int(data.get("version", 0))
	if version != SAVE_VERSION:
		var migrated: Dictionary = migrate(data, version)
		if migrated.is_empty():
			push_warning("SaveSystem: no migration path from version %d (current %d)" % [version, SAVE_VERSION])
			return false
		data = migrated

	var player_section: Dictionary = data.get("player", {}) as Dictionary
	var player := GameState.get_first_player() as PlayerController
	if player != null and not player_section.is_empty():
		if player.ability_runner != null:
			player.ability_runner.level = maxi(int(player_section.get("level", 1)), 1)
			player.ability_runner.xp = maxf(float(player_section.get("xp", 0.0)), 0.0)
			player.ability_runner.energy = clampf(float(player_section.get("energy", 100.0)), 0.0, 100.0)
		player.restore_health(float(player_section.get("health", 100.0)))
		if player.customization != null:
			player.customization.from_dict(player_section.get("customization", {}) as Dictionary)

	var story_section: Dictionary = data.get("story", {}) as Dictionary
	GameState.story_flags = (story_section.get("flags", {}) as Dictionary).duplicate()
	GameState.reputation = clampf(float(story_section.get("reputation", 0.0)), -100.0, 100.0)

	var director_data: Dictionary = data.get("world_director", {}) as Dictionary
	if not director_data.is_empty():
		WorldDirector.restore(director_data)

	var destruction_data: Dictionary = data.get("destruction", {}) as Dictionary
	var registry := get_tree().get_first_node_in_group("destruction_registry")
	if registry != null and registry.has_method("restore_all") and not destruction_data.is_empty():
		registry.call("restore_all", destruction_data)

	HeatService.reset() # Specs §11: heat resets on load, by design
	loaded.emit(SAVE_PATH)
	return true


## Migration seam: add `if from_version == 1: ... return data` steps as SAVE_VERSION grows.
func migrate(data: Dictionary, from_version: int) -> Dictionary:
	if from_version == SAVE_VERSION:
		return data
	return {}


func save_game(path: String = SAVE_PATH) -> bool:
	var tmp_path: String = path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(collect_state(), "\t"))
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var err: Error = DirAccess.rename_absolute(tmp_path, path)
	if err != OK:
		push_warning("SaveSystem: atomic rename failed (%d) for %s" % [err, path])
		return false
	saved.emit(path)
	return true


func load_game(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	return apply_state(parsed as Dictionary)


func autosave() -> bool:
	return save_game(SAVE_PATH)


# --- Settings (separate file; applied at boot) ---

func save_settings() -> bool:
	var data: Dictionary = {
		"version": SETTINGS_VERSION,
		"scramble_mode": GameState.scramble_mode,
		"shake_scale": GameState.shake_scale,
		"hitstop_scale": GameState.hitstop_scale,
		"master_volume_db": AudioServer.get_bus_volume_db(0),
		"fullscreen": _is_fullscreen(),
	}
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


func load_settings() -> bool:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return false
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed as Dictionary
	if int(data.get("version", 0)) != SETTINGS_VERSION:
		return false
	GameState.scramble_mode = clampi(int(data.get("scramble_mode", 0)), 0, 2)
	GameState.shake_scale = clampf(float(data.get("shake_scale", 1.0)), 0.0, 2.0)
	GameState.hitstop_scale = clampf(float(data.get("hitstop_scale", 1.0)), 0.0, 2.0)
	AudioServer.set_bus_volume_db(0, clampf(float(data.get("master_volume_db", 0.0)), -40.0, 6.0))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if bool(data.get("fullscreen", false)) else DisplayServer.WINDOW_MODE_WINDOWED)
	return true


func _is_fullscreen() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
