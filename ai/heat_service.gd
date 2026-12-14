extends Node
## Sprint 08 (M7, Specs §6): police heat value + tiers 0–5. PoliceDirector is the only
## writer (plus debug keys); everything else reads. No class_name: autoload id IS the API.
## Heat resets on player death/load by design (Specs §6/§11); persistence lands with M10 save.

signal heat_changed(value: float, tier: int)
signal tier_changed(new_tier: int, old_tier: int)

@export var tuning: HeatTuning = preload("res://data/tuning/heat_tuning.tres")

var value: float = 0.0
var tier: int = 0
## Villain-path heat multiplier seam (M10 story flag flips this; 1.0 = hero/neutral).
var villain_multiplier: float = 1.0


func _ready() -> void:
	if tuning == null:
		tuning = HeatTuning.new()
		value = 0.0
		tier = tier_for_value(value, tuning)


## Pure tier math (unit-tested): 0 below T1, then 1..5 at tuning thresholds.
static func tier_for_value(v: float, tuning: HeatTuning) -> int:
	if tuning == null:
		return 0
	if v >= tuning.tier5_at:
		return 5
	if v >= tuning.tier4_at:
		return 4
	if v >= tuning.tier3_at:
		return 3
	if v >= tuning.tier2_at:
		return 2
	if v >= tuning.tier1_at:
		return 1
	return 0


## Adds heat (villain multiplier applied). Returns the new value.
func add_heat(amount: float) -> float:
	if amount <= 0.0:
		return value
	return set_heat(value + amount * villain_multiplier)


func set_heat(new_value: float) -> float:
	var clamped: float = clampf(new_value, 0.0, 100.0)
	var old_tier: int = tier
	value = clamped
	tier = tier_for_value(value, tuning)
	heat_changed.emit(value, tier)
	EventBus.heat_changed.emit(value, tier)
	if tier != old_tier:
		tier_changed.emit(tier, old_tier)
	return value


func reset() -> void:
	set_heat(0.0)
