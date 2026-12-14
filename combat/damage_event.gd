class_name DamageEvent
extends RefCounted
## Sprint 04 (M3, Specs §4.1): the single damage contract. Producers build events, targets
## consume via `apply_damage_event(event)` -> HealthComponent. Force vector carries both
## knockback direction and impact tier (ImpactService reads magnitude for hitstop/shake).

enum Type { IMPACT, ENERGY, SONIC, PSYCHIC, TECH }

var source: Node
var target: Node
var amount: float = 0.0
var type: int = Type.IMPACT
var force_vector: Vector3 = Vector3.ZERO
var tags: Array[StringName] = []
## Sprint 05 (M4): where the hit landed (buildings route region damage by proximity to this).
## Optional/back-compat: events without it fall back to the target's own position.
var hit_position: Vector3 = Vector3.ZERO
var has_hit_position: bool = false


func _init(p_source: Node = null, p_target: Node = null, p_amount: float = 0.0, p_type: int = Type.IMPACT, p_force: Vector3 = Vector3.ZERO, p_tags: Array[StringName] = [], p_hit_position: Vector3 = Vector3.ZERO, p_has_hit: bool = false) -> void:
	source = p_source
	target = p_target
	amount = p_amount
	type = p_type
	force_vector = p_force
	tags = p_tags
	hit_position = p_hit_position
	has_hit_position = p_has_hit


func force_magnitude() -> float:
	return force_vector.length()


## Impact tier from force magnitude: 0 light, 1 heavy, 2 massive (thresholds from CombatTuning).
func force_tier(heavy_at: float, massive_at: float) -> int:
	var m: float = force_magnitude()
	if m >= massive_at:
		return 2
	if m >= heavy_at:
		return 1
	return 0
