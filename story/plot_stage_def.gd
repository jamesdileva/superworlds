class_name PlotStageDef
extends Resource
## Sprint 09 (M8, Specs §8.1): one plot stage — timer, target district, objective kind.
## Objective kinds: 0 defeat agents, 1 destroy relays, 2 survive waves.

const OBJ_DEFEAT_AGENTS: int = 0
const OBJ_DESTROY_RELAYS: int = 1
const OBJ_SURVIVE_WAVES: int = 2

@export var stage_name: String = ""
@export var duration_sec: float = 240.0
@export var district: Vector2i = Vector2i.ZERO # chunk coord the stage plays in / blight target
@export var blight_if_ignored: float = 15.0
@export var objective_kind: int = OBJ_DEFEAT_AGENTS
@export var objective_count: int = 3 # agents to defeat / relays to destroy / waves to survive
