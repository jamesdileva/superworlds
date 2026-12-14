class_name DestructionRegistry
extends Node
## Sprint 05 (M4, Specs §5.2 persistence): per-building-ID destroyed state, versioned JSON.
## Full SaveSystem integration lands M10 — this registry is the seam it will call
## (snapshot/restore dict shape is save-file-shaped on purpose).

const SAVE_VERSION: int = 1

var _buildings: Array[DestructibleBuilding] = []


func _ready() -> void:
	add_to_group("destruction_registry") # SaveSystem finds the live registry this way


func register(building: DestructibleBuilding) -> void:
	if building != null and not _buildings.has(building):
		_buildings.append(building)


## Sprint 06 (M5): chunk unload frees building nodes; drop the stale ref (snapshot_all guards too).
func unregister(building: DestructibleBuilding) -> void:
	_buildings.erase(building)


## Sprint 06 (M5): per-building hooks for chunk unload/reload persistence.
func snapshot_building(building: DestructibleBuilding) -> Dictionary:
	if building == null:
		return {}
	return building.snapshot()


func restore_building(building: DestructibleBuilding, data: Dictionary) -> void:
	if building != null and not data.is_empty():
		building.apply_snapshot(data)


func snapshot_all() -> Dictionary:
	var buildings_data: Dictionary = {}
	for building: DestructibleBuilding in _buildings:
		if is_instance_valid(building) and building.def != null:
			buildings_data[String(building.def.id)] = building.snapshot()
	return {"version": SAVE_VERSION, "buildings": buildings_data}


## Restores registered buildings by ID. Version mismatch is a hard no (migration stub:
## add a `migrate(data, from_version)` step here when SAVE_VERSION bumps — AGENTS.md §5.8).
func restore_all(data: Dictionary) -> bool:
	if int(data.get("version", 0)) != SAVE_VERSION:
		push_warning("DestructionRegistry: unsupported save version %s (expected %d)" % [str(data.get("version", 0)), SAVE_VERSION])
		return false
	var buildings_data: Dictionary = data.get("buildings", {}) as Dictionary
	for building: DestructibleBuilding in _buildings:
		if is_instance_valid(building) and building.def != null:
			var entry: Dictionary = buildings_data.get(String(building.def.id), {}) as Dictionary
			if not entry.is_empty():
				building.apply_snapshot(entry)
	return true


func save_to_file(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(snapshot_all(), "\t"))
	file.close()
	return true


func load_from_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	return restore_all(parsed as Dictionary)
