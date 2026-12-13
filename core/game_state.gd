extends Node
## Sprint 02 (M1): minimal single source of truth for saveable/shared state.
## No `class_name` on purpose: the autoload identifier `GameState` IS the API (AGENTS.md §5.5, Specs §0).
## Systems must access players via `players`, never a hard-wired singleton, to keep co-op possible.
## Grows with M2+ (stats, flags, heat, plot progress...). Save versioning rule: AGENTS.md §5.8.

var players: Array[Node3D] = []


func register_player(player: Node3D) -> void:
	if not players.has(player):
		players.append(player)


func unregister_player(player: Node3D) -> void:
	players.erase(player)


func get_first_player() -> Node3D:
	if players.is_empty():
		return null
	return players[0]
