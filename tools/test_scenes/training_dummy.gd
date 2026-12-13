class_name TrainingDummy
extends CharacterBody3D
## Sprint 03 (M2): power-arena target. Knockback physics body with flash-on-hit, death fall-over,
## timed respawn at origin, and an optional X-axis patrol (slow-mo spike proxy: patrol speed must
## scale with Engine.time_scale while the compensated player does not).
## `take_damage(amount, dir, force)` is the contract AbilityRunner calls via has_method.

signal died(dummy: TrainingDummy)

@export var max_health: float = 60.0
@export var xp_reward: float = 60.0
@export var patrol: bool = false
@export var patrol_speed: float = 2.0

var health: float = 0.0

var _dead: bool = false
var _respawn_t: float = 0.0
var _flash_t: float = 0.0
var _origin: Vector3 = Vector3.ZERO
var _patrol_dir: float = 1.0
var _mesh_pivot: Node3D
var _body_mesh: MeshInstance3D


func _ready() -> void:
	health = max_health
	_origin = global_position
	_mesh_pivot = $MeshPivot
	_body_mesh = $MeshPivot/BodyMesh


func take_damage(amount: float, dir: Vector3, force: float) -> void:
	if _dead:
		return
	health -= amount
	var flat_dir: Vector3 = dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD
	velocity += flat_dir * force + Vector3.UP * force * 0.35
	_flash_t = 0.12
	if _body_mesh != null:
		_body_mesh.scale = Vector3(1.18, 0.78, 1.18)
	if health <= 0.0:
		_die()


func _die() -> void:
	_dead = true
	_respawn_t = 3.0
	velocity.y = maxf(velocity.y, 3.0)
	died.emit(self)


func _physics_process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0 and _body_mesh != null:
			_body_mesh.scale = Vector3.ONE

	if _dead:
		_respawn_t -= delta
		velocity.y -= 9.8 * delta
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		move_and_slide()
		if _mesh_pivot != null:
			_mesh_pivot.rotation.x = move_toward(_mesh_pivot.rotation.x, -PI * 0.5, delta * 6.0)
		if _respawn_t <= 0.0:
			_respawn()
		return

	velocity.y -= 9.8 * delta
	if patrol:
		velocity.x = _patrol_dir * patrol_speed
		velocity.z = 0.0
		if absf(global_position.x - _origin.x) > 4.5:
			_patrol_dir = -_patrol_dir
		if _mesh_pivot != null:
			_mesh_pivot.rotation.y = lerp_angle(_mesh_pivot.rotation.y, 0.0 if _patrol_dir > 0.0 else PI, delta * 8.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)
	move_and_slide()


func _respawn() -> void:
	_dead = false
	health = max_health
	global_position = _origin
	velocity = Vector3.ZERO
	if _mesh_pivot != null:
		_mesh_pivot.rotation = Vector3.ZERO
	if _body_mesh != null:
		_body_mesh.scale = Vector3.ONE
