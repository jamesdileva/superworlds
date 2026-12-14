class_name WorldDirectorTuning
extends Resource
## Sprint 09 (M8, Specs §8.2): encounter evaluator + weights. Script defaults ARE the `.tres`.

@export var eval_interval_sec: float = 30.0
@export var quiet_interval_sec: float = 60.0 # minimum calm between encounters
@export var fail_radius_m: float = 80.0 # fleeing this far from an encounter origin fails it
@export var weight_street_crime: float = 3.0
@export var weight_villain_agent: float = 2.0
@export var weight_rival_hero: float = 1.0
@export var weight_fight_club: float = 1.0
@export var blight_high_agent_multiplier: float = 2.0 # agent weight x2 in blighted districts
@export var heat_rival_multiplier: float = 1.5 # rival weight up when heat tier >= 2
