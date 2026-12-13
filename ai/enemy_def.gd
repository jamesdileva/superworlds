class_name EnemyDef
extends Resource
## Sprint 04 (M3, Specs §4.3): enemy archetype as data. New enemy types = new .tres (plus any
## new behavior flags in EnemyActor when a type needs a genuinely new verb).

@export var id: StringName = &""
@export var display_name: String = ""
@export var max_health: float = 50.0
@export var move_speed: float = 4.0
@export var ranged: bool = false
@export var preferred_range: float = 1.6 # melee stop distance / cop standoff distance
@export var attack_range: float = 1.8
@export var attack_damage: float = 12.0
@export var attack_cooldown: float = 0.9
@export var attack_aim_time: float = 0.5 # ranged telegraph before firing
@export var xp_reward: float = 40.0
@export var flee_health_frac: float = 0.0 # flee below this HP fraction (0 = never)
@export var color: Color = Color(0.7, 0.35, 0.3)
