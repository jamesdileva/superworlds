class_name MissionStepDef
extends Resource
## Sprint 11 (M10): one mission objective. Kinds: 0 reach zone, 1 defeat enemies,
## 2 talk to NPC, 3 collect clue, 4 binary choice (reputation delta per option).
## Dialogue lines advance with interact; flashback_text shows the centered memory panel.

const OBJ_REACH_ZONE: int = 0
const OBJ_DEFEAT_ENEMIES: int = 1
const OBJ_TALK_NPC: int = 2
const OBJ_COLLECT_CLUE: int = 3
const OBJ_CHOOSE: int = 4

@export var text: String = ""
@export var objective_kind: int = OBJ_REACH_ZONE
@export var zone_position: Vector3 = Vector3.ZERO
@export var zone_radius: float = 4.0
@export var enemy_def_id: StringName = &""
@export var enemy_count: int = 1
@export var npc_id: StringName = &""
@export var npc_name: String = ""
@export var clue_id: StringName = &""
@export var dialogue: Array[String] = []
@export var choice_options: Array[String] = []
@export var choice_reputation: Array[float] = []
@export var complete_flag: StringName = &""
@export var reputation_delta: float = 0.0
@export var flashback_text: String = ""
