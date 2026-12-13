class_name HeroDef
extends Resource
## Sprint 03 (M2, Specs §3.1): a hero is data — ability list + energy/XP economy.
## The speedster hero later is a second HeroDef (.tres) plus any new EffectDef kinds.

@export var id: StringName = &"flier_bruiser"
@export var display_name: String = "Flier/Bruiser"
@export var max_energy: float = 100.0
@export var energy_regen_out_of_combat: float = 5.0 # per second (Specs §3.2)
@export var energy_regen_in_combat: float = 2.0
@export var xp_per_level_base: float = 100.0 # xp needed = base * current level (M2 stub curve)
@export var abilities: Array[AbilityDef] = []
