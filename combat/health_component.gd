class_name HealthComponent
extends Node
## Sprint 04 (M3, Specs §4.1): damage math + signals for anything killable.
## Semantics (proven in FIRSTBLOOD, unit-tested here): clamps at zero, dies exactly once,
## ignores damage/healing while dead except via `reset()`. Owners call `reset()` in _ready.
## Applied damage emits `EventBus.impact_occurred` (ImpactService tiers hitstop/shake/sparks).

signal damaged(event: DamageEvent)
signal died
signal health_changed(current: float, maximum: float)

@export var max_health: float = 100.0

var current_health: float = 0.0

var _dead: bool = false


func reset() -> void:
	current_health = max_health
	_dead = false
	health_changed.emit(current_health, max_health)


func is_dead() -> bool:
	return _dead


## Applies a DamageEvent; returns actual damage dealt (0 when dead/invalid/zero).
func apply_damage(event: DamageEvent) -> float:
	if _dead or event == null or event.amount <= 0.0:
		return 0.0
	var dealt: float = minf(event.amount, current_health)
	current_health -= dealt
	damaged.emit(event)
	health_changed.emit(current_health, max_health)
	var owner_pos: Vector3 = Vector3.ZERO
	var parent_node := get_parent() as Node3D
	if parent_node != null:
		owner_pos = parent_node.global_position + Vector3.UP * 1.0
	EventBus.impact_occurred.emit(owner_pos, event.force_magnitude())
	if current_health <= 0.0:
		current_health = 0.0
		_dead = true
		died.emit()
	return dealt


## Save/load restore: sets current health directly, keeping dead-flag coherent.
func set_current_health(amount: float) -> void:
	current_health = clampf(amount, 0.0, max_health)
	_dead = current_health <= 0.0
	health_changed.emit(current_health, max_health)


func heal(amount: float) -> void:
	if _dead or amount <= 0.0:
		return
	current_health = minf(current_health + amount, max_health)
	health_changed.emit(current_health, max_health)
