class_name EnemyActor
extends CharacterBody3D
## Sprint 04 (M3, Specs §4.3): archetype-driven enemy. Behavior is data (EnemyDef) + the
## state machine below (idle/chase/attack/flee/staggered/held/thrown/dead), sectioned in this
## one actor script — the player needed per-state scripts; enemies share one skeleton across
## archetypes, so sections-per-state is the practical split here (noted in sprint-04 doc).
## Cop attacks are telegraphed hitscan bursts; thugs rush melee and flee when hurt.

signal died(enemy: EnemyActor)
## Sprint 08 (M7): every applied hit (PoliceDirector attributes heat from event.source).
signal damaged_by(event: DamageEvent)

const TUNING: CombatTuning = preload("res://data/tuning/combat_tuning.tres")
const AGGRO_RANGE: float = 14.0
const CRIT_FLEE_LOST_RANGE: float = 18.0

enum State { IDLE, CHASE, ATTACK, FLEE, STAGGERED, HELD, THROWN, DEAD }

@export var def: EnemyDef

var _health: HealthComponent
var _state: int = State.IDLE
var _target: PlayerController
var _target_refresh_t: float = 0.0
var _origin: Vector3 = Vector3.ZERO
var _stagger_t: float = 0.0
var _attack_cd: float = 0.0
var _aim_t: float = 0.0
var _respawn_t: float = 0.0
var _throw_impact_done: bool = false
var _separation_cache: Array[Node3D] = []
var _separation_refresh_t: float = 0.0

@onready var _mesh_pivot: Node3D = $MeshPivot


func _ready() -> void:
	if def == null:
		def = EnemyDef.new()
	_origin = global_position
	add_to_group("enemies")
	_health = HealthComponent.new()
	_health.max_health = def.max_health
	add_child(_health)
	_health.damaged.connect(_on_damaged)
	_health.died.connect(_on_died)
	_health.reset()
	_resolve_target()


func get_current_health() -> float:
	return _health.current_health if _health != null else 0.0


func is_dead() -> bool:
	return _state == State.DEAD


func state_name() -> String:
	match _state:
		State.IDLE:
			return "Idle"
		State.CHASE:
			return "Chase"
		State.ATTACK:
			return "Attack"
		State.FLEE:
			return "Flee"
		State.STAGGERED:
			return "Staggered"
		State.HELD:
			return "Held"
		State.THROWN:
			return "Thrown"
		State.DEAD:
			return "Dead"
	return "?"


## Damage contract (runner + thrown-impact + arena calls). Health math lives in the component;
## knockback/stagger reactions live here.
func apply_damage_event(event: DamageEvent) -> void:
	if _state == State.DEAD or event == null:
		return
	_health.apply_damage(event)


## GrabController API.
func set_held(held: bool) -> void:
	if held:
		_set_state(State.HELD)
		velocity = Vector3.ZERO
	else:
		release_throw()


func release_throw() -> void:
	_throw_impact_done = false
	_set_state(State.THROWN)


func _on_damaged(event: DamageEvent) -> void:
	damaged_by.emit(event) # before any early-out: heat attribution counts held hits too
	if _state == State.HELD or _state == State.DEAD:
		return # held enemies take damage but don't flail (grabber owns their transform)
	velocity += event.force_vector
	var scaled: float = clampf(event.force_magnitude() / TUNING.force_heavy_threshold, 0.5, 2.0)
	_stagger_t = TUNING.stagger_base_duration * scaled
	if _state != State.FLEE:
		_set_state(State.STAGGERED)
	if _should_flee():
		_set_state(State.FLEE)


func _on_died() -> void:
	_set_state(State.DEAD)
	_respawn_t = 4.0
	velocity.y = maxf(velocity.y, 2.5)
	died.emit(self)


func _should_flee() -> bool:
	return def.flee_health_frac > 0.0 and _health.current_health <= def.max_health * def.flee_health_frac


func _set_state(next: int) -> void:
	if next == _state:
		return
	_state = next
	if next == State.ATTACK:
		_aim_t = 0.0


func _resolve_target() -> void:
	_target = GameState.get_first_player() as PlayerController


func _target_pos() -> Vector3:
	return _target.global_position + Vector3.UP * 1.2 if _target != null else global_position


func _dist_to_target() -> float:
	return global_position.distance_to(_target_pos()) if _target != null else INF


func _physics_process(delta: float) -> void:
	if _state == State.HELD:
		return # GrabController drives global_position directly
	if _target == null:
		_target_refresh_t -= delta
		if _target_refresh_t <= 0.0:
			_resolve_target()
			_target_refresh_t = 0.5

	_attack_cd = maxf(_attack_cd - delta, 0.0)
	match _state:
		State.IDLE:
			_update_idle(delta)
		State.CHASE:
			_update_chase(delta)
		State.ATTACK:
			_update_attack(delta)
		State.FLEE:
			_update_flee(delta)
		State.STAGGERED:
			_update_staggered(delta)
		State.THROWN:
			_update_thrown(delta)
		State.DEAD:
			_update_dead(delta)


func _apply_gravity(delta: float) -> void:
	velocity.y = maxf(velocity.y - 9.8 * delta, -50.0)


func _steer(delta: float, desired: Vector3, accel: float = 30.0) -> void:
	var h: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var moved: Vector3 = h.move_toward(desired, accel * delta)
	velocity.x = moved.x
	velocity.z = moved.z


func _face_toward(delta: float, to_pos: Vector3) -> void:
	var dir: Vector3 = to_pos - global_position
	dir.y = 0.0
	if dir.length() < 0.05:
		return
	var target_yaw: float = atan2(-dir.x, -dir.z)
	_mesh_pivot.rotation.y = lerp_angle(_mesh_pivot.rotation.y, target_yaw, clampf(delta * 8.0, 0.0, 1.0))


func _separation(delta: float) -> Vector3:
	_separation_refresh_t -= delta
	if _separation_refresh_t <= 0.0:
		_separation_cache.clear()
		for n: Node in get_tree().get_nodes_in_group("enemies"):
			var nd := n as Node3D
			if nd != null and nd != self:
				_separation_cache.append(nd)
		_separation_refresh_t = 0.5
	var push: Vector3 = Vector3.ZERO
	for other: Node3D in _separation_cache:
		if not is_instance_valid(other):
			continue
		var away: Vector3 = global_position - other.global_position
		away.y = 0.0
		var d: float = away.length()
		if d > 0.01 and d < 1.2:
			push += away.normalized() * (1.2 - d) * 6.0
	return push


func _has_los_to_target() -> bool:
	if _target == null:
		return false
	var from: Vector3 = global_position + Vector3.UP * 1.4
	var to: Vector3 = _target_pos()
	var params := PhysicsRayQueryParameters3D.create(from, to, 1)
	params.exclude = [get_rid(), _target.get_rid()]
	var result: Dictionary = get_world_3d().direct_space_state.intersect_ray(params)
	return result.is_empty()


func _update_idle(delta: float) -> void:
	_apply_gravity(delta)
	# Leash (owner report: "invisible enemies"): fled/stuck actors walk home instead of
	# standing stranded at arena edges — alive in the HUD count but nowhere to be found.
	var home_dist: float = global_position.distance_to(_origin)
	if home_dist > 12.0:
		var to_home: Vector3 = _origin - global_position
		to_home.y = 0.0
		_steer(delta, to_home.normalized() * def.move_speed * 0.7)
		_face_toward(delta, _origin)
	else:
		_steer(delta, Vector3.ZERO, 20.0)
	move_and_slide()
	if _target != null and _dist_to_target() <= AGGRO_RANGE:
		_set_state(State.CHASE)


func _update_chase(delta: float) -> void:
	if _target == null:
		_set_state(State.IDLE)
		return
	if _should_flee():
		_set_state(State.FLEE)
		return
	_apply_gravity(delta)
	var to_target: Vector3 = _target_pos() - global_position
	to_target.y = 0.0
	var dist: float = _dist_to_target()
	var desired: Vector3 = Vector3.ZERO
	if def.ranged:
		if dist > def.preferred_range + 1.0:
			desired = to_target.normalized() * def.move_speed
		elif dist < def.preferred_range - 2.0:
			desired = -to_target.normalized() * def.move_speed * 0.6
	else:
		if dist > def.preferred_range:
			desired = to_target.normalized() * def.move_speed
	desired += _separation(delta)
	_steer(delta, desired)
	_face_toward(delta, _target_pos())
	move_and_slide()
	if dist <= def.attack_range:
		_set_state(State.ATTACK)


func _update_attack(delta: float) -> void:
	if _target == null:
		_set_state(State.IDLE)
		return
	if _should_flee():
		_set_state(State.FLEE)
		return
	_apply_gravity(delta)
	_face_toward(delta, _target_pos())
	var dist: float = _dist_to_target()
	if def.ranged:
		_steer(delta, Vector3.ZERO, 20.0)
		move_and_slide()
		if dist > def.attack_range or not _has_los_to_target():
			_set_state(State.CHASE)
			return
		_aim_t += delta
		if _attack_cd <= 0.0 and _aim_t >= def.attack_aim_time:
			_fire_at_target()
			_attack_cd = def.attack_cooldown
			_aim_t = 0.0
	else:
		_steer(delta, _separation(delta), 20.0)
		move_and_slide()
		if dist > def.attack_range * 1.4:
			_set_state(State.CHASE)
			return
		if _attack_cd <= 0.0 and dist <= def.attack_range * 1.15:
			_melee_strike()
			_attack_cd = def.attack_cooldown


func _melee_strike() -> void:
	if _target == null:
		return
	var dir: Vector3 = (_target_pos() - global_position)
	dir.y = 0.0
	dir = dir.normalized()
	var event := DamageEvent.new(self, _target, def.attack_damage, DamageEvent.Type.IMPACT, dir * 8.0, [&"melee"])
	_target.apply_damage_event(event)
	velocity += dir * 2.0 # lunge tick


func _fire_at_target() -> void:
	if _target == null:
		return
	# Hitscan with aim error: offset the aim point; damage lands if the shot still connects.
	var aim: Vector3 = _target_pos() + Vector3(randf_range(-0.5, 0.5), randf_range(-0.3, 0.3), randf_range(-0.5, 0.5))
	var dir: Vector3 = (aim - (global_position + Vector3.UP * 1.4)).normalized()
	var event := DamageEvent.new(self, _target, def.attack_damage, DamageEvent.Type.ENERGY, dir * 4.0, [&"shot"])
	_target.apply_damage_event(event)


func _update_flee(delta: float) -> void:
	if _target == null:
		_set_state(State.IDLE)
		return
	_apply_gravity(delta)
	var away: Vector3 = global_position - _target_pos()
	away.y = 0.0
	_steer(delta, away.normalized() * def.move_speed * 1.15 + _separation(delta))
	_face_toward(delta, global_position + away)
	move_and_slide()
	if _dist_to_target() > CRIT_FLEE_LOST_RANGE:
		_set_state(State.IDLE)


func _update_staggered(delta: float) -> void:
	_stagger_t -= delta
	_apply_gravity(delta)
	_steer(delta, Vector3.ZERO, 25.0)
	move_and_slide()
	if _stagger_t <= 0.0:
		_set_state(State.CHASE if _target != null and _dist_to_target() <= AGGRO_RANGE else State.IDLE)


func _update_thrown(delta: float) -> void:
	_apply_gravity(delta)
	_steer(delta, Vector3(velocity.x, 0.0, velocity.z) * 0.98, 2.0) # light air drag feel
	move_and_slide()
	if _throw_impact_done:
		return
	var h_speed: float = Vector2(velocity.x, velocity.z).length()
	if (is_on_wall() or is_on_floor()) and (h_speed > 6.0 or velocity.y < -8.0):
		_throw_impact_done = true
		var impact_amount: float = maxf(h_speed, absf(velocity.y)) * 1.3
		var self_event := DamageEvent.new(null, self, impact_amount, DamageEvent.Type.IMPACT, Vector3.DOWN * impact_amount)
		_health.apply_damage(self_event)
		_splash_others(impact_amount * 0.4)
		if _state != State.DEAD:
			_set_state(State.STAGGERED)
			_stagger_t = 0.35
	elif is_on_floor():
		_set_state(State.CHASE if _target != null else State.IDLE)


func _splash_others(amount: float) -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = 1.6
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = sphere
	params.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 0.8)
	params.collision_mask = 4
	params.collide_with_bodies = true
	params.exclude = [get_rid()]
	var hits: Array[Dictionary] = get_world_3d().direct_space_state.intersect_shape(params, 16)
	for hit: Dictionary in hits:
		var collider: Object = hit["collider"] as Object
		if collider != null and collider.has_method("apply_damage_event"):
			collider.call("apply_damage_event", DamageEvent.new(self, collider as Node, amount, DamageEvent.Type.IMPACT, Vector3.UP * 6.0, [&"thrown_impact"]))


func _update_dead(delta: float) -> void:
	_respawn_t -= delta
	_apply_gravity(delta)
	_steer(delta, Vector3.ZERO, 20.0)
	move_and_slide()
	if _mesh_pivot != null:
		_mesh_pivot.rotation.x = move_toward(_mesh_pivot.rotation.x, -PI * 0.5, delta * 6.0)
		_mesh_pivot.position.y = move_toward(_mesh_pivot.position.y, 0.4, delta * 3.0) # rest ON floor, not half-buried
	if _respawn_t <= 0.0:
		_respawn()


func _respawn() -> void:
	global_position = _origin
	velocity = Vector3.ZERO
	_health.reset()
	if _mesh_pivot != null:
		_mesh_pivot.rotation = Vector3.ZERO
		_mesh_pivot.position = Vector3.ZERO
	_set_state(State.IDLE)
