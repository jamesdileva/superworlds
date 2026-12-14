class_name HeatTuning
extends Resource
## Sprint 08 (M7, Specs §6): heat thresholds, decay/hide model, spawn composition.
## Script defaults ARE the committed `.tres` values (unit-tested drift guard).

@export var tier1_at: float = 10.0 # patrol units, warnings
@export var tier2_at: float = 30.0 # armed squads, barricades
@export var tier3_at: float = 50.0 # dampener units
@export var tier4_at: float = 70.0 # mutants (post-slice)
@export var tier5_at: float = 90.0 # mind-controlled supers (post-slice)
@export var villain_multiplier: float = 1.5 # applied when the villain-path flag lands (M10)
@export var decay_unseen_per_sec: float = 1.0
@export var decay_far_per_sec: float = 3.0
@export var unseen_grace_sec: float = 20.0
@export var hide_decay_multiplier: float = 2.0
@export var hide_grace_sec: float = 5.0
@export var district_change_drop: float = 15.0
@export var witness_range_m: float = 35.0
@export var far_range_m: float = 50.0 # nearest cop beyond this -> far decay rate
@export var tier1_cops: int = 2
@export var tier2_armed: int = 2
@export var tier2_barricades: int = 2
@export var tier3_dampeners: int = 1
