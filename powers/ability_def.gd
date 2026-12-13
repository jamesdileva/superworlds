class_name AbilityDef
extends Resource
## Sprint 03 (M2, Specs §3.1): identity + costs + unlock + ordered effects for one ability.
## Rule from Specs §3.2: energy XOR cooldown per ability, never both (punch/slow-mo are
## cooldown-only, slam/laser/clap are energy+cooldown light gates kept simple in M2 data —
## costs live here so tuning never needs code).

@export var id: StringName = &""
@export var display_name: String = ""
@export var cost_energy: float = 0.0
@export var cooldown: float = 0.0
@export var unlock_level: int = 1
@export var effects: Array[EffectDef] = []
