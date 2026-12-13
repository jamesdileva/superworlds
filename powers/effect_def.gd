class_name EffectDef
extends Resource
## Sprint 03 (M2, Specs §3.1): one node in an ability's ordered effect list.
## Adding a new effect KIND needs code in AbilityRunner; tuning a known kind is pure data.
## Level growth is M2-linear (`damage * (1 + (level-1) * damage_per_level)`) — swap the fields
## for `Curve` resources when balance needs shaped curves (documented deviation, sprint-03 doc).

enum Kind { MELEE_ARC, GROUND_SLAM, LASER_BEAM, AREA_BLAST, TIME_SLOWMO }

@export var kind: int = Kind.MELEE_ARC
@export var damage: float = 25.0
@export var damage_per_level: float = 0.1 # fractional growth per level above 1
@export var range_m: float = 3.0 # melee reach / laser length
@export var radius: float = 4.0 # slam/blast radius, melee sphere radius
@export var force: float = 12.0 # knockback impulse toward targets
@export var duration: float = 4.0 # TIME_SLOWMO only: base seconds (grows with damage_per_level)
@export var world_scale: float = 0.3 # TIME_SLOWMO only: Engine.time_scale while active
