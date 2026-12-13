class_name GrabController
extends Node
## Sprint 04 (M3): player grab/throw. Press grab near a front-facing enemy to hold it in front
## of the player (its transform is driven here; punching a held enemy is encouraged); press
## again to throw it facing+up. Thrown impacts are resolved by EnemyActor (self + splash damage).
## Reads intent only via the owner's poll (parent-first physics order makes fields fresh).

var _player: PlayerController
var _held: EnemyActor


func _ready() -> void:
	_player = get_parent() as PlayerController


func has_held() -> bool:
	return _held != null


func _physics_process(_delta: float) -> void:
	if _player == null or _player.intent == null:
		return
	if _player.is_dead():
		if _held != null:
			_held.velocity = Vector3.ZERO
			_held.release_throw()
			_held = null
		return
	if _player.intent.grab_pressed:
		if _held != null:
			_throw_held()
		else:
			_try_grab()
	if _held != null:
		if not is_instance_valid(_held) or _held.is_dead():
			_held = null
		else:
			_held.global_position = _hold_pos()
			_held.velocity = Vector3.ZERO


func _hold_pos() -> Vector3:
	return _player.global_position + Vector3.UP * 1.3 + _player.facing_direction() * 1.2


func _try_grab() -> void:
	var facing: Vector3 = _player.facing_direction()
	var chest: Vector3 = _player.global_position + Vector3.UP * 1.2
	var best: EnemyActor = null
	var best_d: float = 2.4
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		var e := n as EnemyActor
		if e == null or e.is_dead():
			continue
		var to_e: Vector3 = (e.global_position + Vector3.UP * 1.0) - chest
		var d: float = to_e.length()
		if d > 2.4 or d < 0.01:
			continue
		var flat: Vector3 = to_e
		flat.y = 0.0
		if flat.normalized().dot(facing) < 0.25:
			continue
		if d < best_d:
			best_d = d
			best = e
	if best != null:
		_held = best
		best.set_held(true)
		print("Grabbed ", best.def.display_name if best.def != null else "enemy")


func _throw_held() -> void:
	var e: EnemyActor = _held
	_held = null
	e.velocity = _player.facing_direction() * 17.0 + Vector3.UP * 6.0
	e.release_throw()
	print("Threw ", e.def.display_name if e.def != null else "enemy")
