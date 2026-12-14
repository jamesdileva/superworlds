class_name ConductorBoss
extends CharacterBody3D
## Sprint 10 (M9, Specs §8.6): the Conductor. Self-building hover boss (like the emitter):
## arena builders just add_child it. Three phases by HP fraction:
##   P1 Static — telegraphed scrambles every 8-10 s + controlled-civilian minions.
##   P2 Echo   — + Backlash mirror-shell aura cycles (below).
##   P3 Chorus — faster scrambles, psychic pulses, controlled-super reinforcement.
## Backlash: hitting the boss during the aura reflects 5% of PLAYER max HP back (floored at
## 10% remaining, never lethal), staggers the player 0.6 s, boss takes only 30% — but moving
## fast inside the aura charges Reversal; full charge shatters the shell into a 3 s stagger
## with x1.5 damage taken. Destroying arena relays staggers him 2 s in any phase.

signal defeated(boss: ConductorBoss)
signal telegraph_changed(text: String)
signal phase_changed(phase: int)

const TUNING_PATH: String = "res://data/tuning/boss_tuning.tres"

@export var tuning: BossTuning = preload("res://data/tuning/boss_tuning.tres")

var _health: HealthComponent
var _player: PlayerController
var _phase: int = 1
var _dead: bool = false
var _stagger_t: float = 0.0
var _scramble_t: float = 9.0
var _telegraph_t: float = 0.0
var _pending_kind: int = -1
var _minion_t: float = 25.0
var _backlash_cycle_t: float = 10.0
var _backlash_active_t: float = 0.0
var _reversal_charge: float = 0.0
var _pulse_t: float = 14.0
var _pulse_ring_t: float = -1.0
var _super_t: float = 30.0
var _teleport_t: float = 14.0
var _hover_t: float = 0.0
var _orbit_angle: float = 0.0
var _mesh_pivot: Node3D
var _antenna_mat: StandardMaterial3D
var _aura_mesh: MeshInstance3D
var _aura_mat: StandardMaterial3D
var _pulse_ring: MeshInstance3D
var _minions: Array[EnemyActor] = []


## Accessibility-aware scramble duration (pure, unit-tested). WARNING_ONLY = 0 (never applied).
static func scramble_duration_for(mode: int, villain_rank: int, tuning: BossTuning) -> float:
	if tuning == null or mode == 2: # GameState.ScrambleMode.WARNING_ONLY
		return 0.0
	var dur: float = tuning.scramble_duration_base * (1.0 + 0.15 * float(maxi(villain_rank - 1, 0)))
	if mode == 1: # REDUCED
		dur *= 0.5
	return minf(dur, PlayerIntent.MAX_SCRAMBLE_DURATION)


## Backlash reflect amount with the 10% health floor (pure, unit-tested).
static func reflect_damage_amount(player_hp: float, player_max_hp: float, tuning: BossTuning) -> float:
	if tuning == null or player_max_hp <= 0.0:
		return 0.0
	var raw: float = tuning.reflect_frac_of_player_max_hp * player_max_hp
	var floor_hp: float = tuning.health_floor_frac * player_max_hp
	return minf(raw, maxf(player_hp - floor_hp, 0.0))


func _ready() -> void:
	if tuning == null:
		tuning = BossTuning.new()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 5
	_build_body()
	_health = HealthComponent.new()
	_health.max_health = tuning.max_health
	add_child(_health)
	_health.damaged.connect(_on_damaged)
	_health.died.connect(_on_defeated)
	_health.reset()
	_scramble_t = randf_range(tuning.scramble_p1_min_sec, tuning.scramble_p1_max_sec)
	_resolve_player()


func get_phase() -> int:
	return _phase


func get_health_frac() -> float:
	if _health == null or tuning.max_health <= 0.0:
		return 1.0
	return clampf(_health.current_health / tuning.max_health, 0.0, 1.0)


func is_backlash_active() -> bool:
	return _backlash_active_t > 0.0


func get_reversal_charge() -> float:
	return clampf(_reversal_charge, 0.0, 1.0)


func is_staggered_boss() -> bool:
	return _stagger_t > 0.0


## Arena debug/probe API: jump straight into a live Backlash aura (phase 2 starts).
func debug_force_backlash() -> void:
	if _phase < 2:
		_phase = 2
		phase_changed.emit(_phase)
	_start_backlash()


## Relay destroyed (arena connects RelayObjective.destroyed): stagger + scramble reset.
func on_relay_destroyed(_relay: Object) -> void:
	if _dead:
		return
	_stagger_t = maxf(_stagger_t, tuning.relay_stagger_sec)
	_scramble_t = maxf(_scramble_t, tuning.scramble_p1_min_sec)
	telegraph_changed.emit("Relay down — Conductor staggered!")
	print("Conductor staggered by relay destruction")


func apply_damage_event(event: DamageEvent) -> void:
	if _dead or event == null:
		return
	_resolve_player()
	var amount: float = event.amount
	var from_player: bool = _player != null and event.source == _player
	if from_player and _backlash_active_t > 0.0:
		amount *= tuning.backlash_resist_factor
		_apply_reflect()
	if _stagger_t > 0.0:
		amount *= tuning.vulnerable_damage_multiplier
	if amount <= 0.0:
		return
	var scaled := DamageEvent.new(event.source, event.target, amount, event.type, event.force_vector, event.tags, event.hit_position, event.has_hit_position)
	_health.apply_damage(scaled)
	velocity += event.force_vector * 0.12 # immense mass fantasy: barely budges


func _apply_reflect() -> void:
	if _player == null or _player.is_dead():
		return
	var dmg: float = reflect_damage_amount(_player.get_current_health(), _player.get_max_health(), tuning)
	if dmg <= 0.0:
		return
	_player.apply_damage_event(DamageEvent.new(self, _player, dmg, DamageEvent.Type.PSYCHIC, Vector3.ZERO, [&"backlash"]))
	_player.add_stagger(tuning.player_stagger_sec)


func _on_damaged(_event: DamageEvent) -> void:
	if _dead:
		return
	var frac: float = get_health_frac()
	var new_phase: int = _phase
	if frac <= tuning.phase3_at_frac:
		new_phase = 3
	elif frac <= tuning.phase2_at_frac:
		new_phase = maxi(_phase, 2)
	if new_phase > _phase:
		_enter_phase(new_phase)


func _enter_phase(new_phase: int) -> void:
	_phase = new_phase
	phase_changed.emit(_phase)
	_stagger_t = maxf(_stagger_t, 1.5)
	var names: Array[String] = ["", "Static", "Echo", "Chorus"]
	telegraph_changed.emit("Phase %d: %s" % [_phase, names[_phase]])
	_burst(global_position + Vector3.UP * 1.5, Color(0.72, 0.4, 1.0), 30)
	print("Conductor phase ", _phase, " (", names[_phase], ")")
	if _phase == 2:
		_backlash_cycle_t = 6.0 # first aura arrives soon after the transition stagger


func _on_defeated() -> void:
	_dead = true
	if _aura_mesh != null:
		_aura_mesh.visible = false
	telegraph_changed.emit("The Conductor falls silent...")
	_burst(global_position + Vector3.UP * 1.5, Color(0.85, 0.7, 1.0), 40)
	TimeService.request_slowmo(0.3, 1.5) # celebratory beat (queues past any hitstop)
	defeated.emit(self)
	WorldDirector.on_boss_defeated()
	print("Conductor defeated")


func _physics_process(delta: float) -> void:
	if _dead:
		velocity.y = maxf(velocity.y - 9.8 * delta, -30.0)
		move_and_slide()
		if _mesh_pivot != null:
			_mesh_pivot.rotation.x = move_toward(_mesh_pivot.rotation.x, -PI * 0.5, delta * 3.0)
			_mesh_pivot.position.y = move_toward(_mesh_pivot.position.y, 0.5, delta * 2.0)
		return
	_resolve_player()
	_hover_t += delta
	if _stagger_t > 0.0:
		_stagger_t -= delta
		_hover_move(delta, true)
		_tick_pulse_ring(delta)
		return
	_tick_scramble_cycle(delta)
	_tick_backlash(delta)
	_tick_minions(delta)
	if _phase >= 3:
		_tick_pulse(delta)
		_tick_super(delta)
	_teleport_t -= delta
	if _teleport_t <= 0.0:
		_teleport_t = randf_range(tuning.teleport_interval_sec, tuning.teleport_interval_sec + 6.0)
		_orbit_angle += PI + randf_range(-0.6, 0.6)
		_burst(global_position, Color(0.72, 0.4, 1.0), 14)
	_hover_move(delta)
	_tick_pulse_ring(delta)


func _tick_scramble_cycle(delta: float) -> void:
	if _telegraph_t > 0.0:
		_telegraph_t -= delta
		if _telegraph_t <= 0.0:
			_apply_pending_scramble()
		return
	_scramble_t -= delta
	if _scramble_t > 0.0:
		return
	var pool: Array[int] = [PlayerIntent.ScrambleKind.SWAP, PlayerIntent.ScrambleKind.INVERT, PlayerIntent.ScrambleKind.ROTATE]
	if _phase >= 3:
		pool.append(PlayerIntent.ScrambleKind.LAG)
	_pending_kind = pool[randi_range(0, pool.size() - 1)]
	_telegraph_t = tuning.telegraph_sec
	AudioService.play_at(&"telegraph", global_position, -10.0) # M11 procedural cue
	if _antenna_mat != null:
		_antenna_mat.albedo_color = Color(1.0, 0.55, 0.9)
	var kind_name: String = "scramble"
	if _player != null:
		kind_name = _player.intent.kind_name(_pending_kind)
	telegraph_changed.emit("INCOMING: %s scramble — break line of sight!" % kind_name)


func _apply_pending_scramble() -> void:
	if _antenna_mat != null:
		_antenna_mat.albedo_color = Color(0.72, 0.4, 1.0)
	telegraph_changed.emit("")
	if _player == null:
		return
	var mode: int = GameState.scramble_mode
	var dur: float = scramble_duration_for(mode, WorldDirector.rank, tuning)
	if dur > 0.0:
		var param: float = 0.0
		if _pending_kind == PlayerIntent.ScrambleKind.ROTATE:
			param = 90.0 if mode == GameState.ScrambleMode.REDUCED else 180.0
		elif _pending_kind == PlayerIntent.ScrambleKind.LAG:
			param = 0.1 if mode == GameState.ScrambleMode.REDUCED else PlayerIntent.DEFAULT_LAG_SEC
		_player.intent.apply_scramble(_pending_kind, dur, param)
	_scramble_t = randf_range(
		tuning.scramble_p1_min_sec if _phase < 3 else tuning.scramble_p3_min_sec,
		tuning.scramble_p1_max_sec if _phase < 3 else tuning.scramble_p3_max_sec
	)
	_pending_kind = -1


func _tick_backlash(delta: float) -> void:
	if _phase < 2:
		return
	if _backlash_active_t > 0.0:
		_backlash_active_t -= delta
		if _player != null:
			var p_speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
			if p_speed > 4.0:
				_reversal_charge += delta / maxf(tuning.reversal_move_sec, 0.01)
		if _reversal_charge >= 1.0:
			_break_backlash()
		elif _backlash_active_t <= 0.0:
			_end_backlash()
	else:
		_backlash_cycle_t -= delta
		if _backlash_cycle_t <= 0.0:
			_start_backlash()


func _start_backlash() -> void:
	_backlash_active_t = tuning.backlash_duration_sec
	_reversal_charge = 0.0
	if _aura_mesh != null:
		_aura_mesh.visible = true
	telegraph_changed.emit("BACKLASH — don't attack! Keep MOVING to charge Reversal")
	print("Conductor Backlash aura up")


func _end_backlash() -> void:
	_backlash_active_t = 0.0
	_reversal_charge = 0.0
	_backlash_cycle_t = maxf(tuning.backlash_interval_sec - tuning.backlash_duration_sec, 2.0)
	if _aura_mesh != null:
		_aura_mesh.visible = false
	telegraph_changed.emit("")


func _break_backlash() -> void:
	_end_backlash()
	_stagger_t = tuning.reversal_stagger_sec
	_burst(global_position + Vector3.UP * 1.5, Color(0.72, 0.4, 1.0), 36)
	telegraph_changed.emit("REVERSED — shell shattered! Hit him NOW")
	print("Reversal! Conductor staggered")


func _tick_minions(delta: float) -> void:
	_minion_t -= delta
	if _minion_t > 0.0:
		return
	_minion_t = tuning.minion_spawn_interval_sec
	var alive: int = 0
	for m: EnemyActor in _minions:
		if is_instance_valid(m) and not m.is_dead():
			alive += 1
	if alive >= tuning.minion_cap or _player == null:
		return
	for i in 2:
		var pos: Vector3 = _ground_ring_pos(global_position, 13.0)
		var minion: EnemyActor = EnemyFactory.make_enemy(EnemyFactory.load_def(&"controlled_civilian"), pos)
		_spawn_parent().add_child(minion)
		_minions.append(minion)
		minion.died.connect(_grant_xp_for_minion)


func _grant_xp_for_minion(enemy: EnemyActor) -> void:
	if _player != null and _player.ability_runner != null and enemy != null and enemy.def != null:
		_player.ability_runner.gain_xp(enemy.def.xp_reward)


func _tick_super(delta: float) -> void:
	_super_t -= delta
	if _super_t > 0.0:
		return
	_super_t = tuning.super_spawn_interval_sec
	for m: EnemyActor in _minions:
		if is_instance_valid(m) and not m.is_dead() and m.def != null and m.def.id == &"controlled_super":
			return # one active super at a time
	var pos: Vector3 = _ground_ring_pos(global_position, 15.0)
	var sup: EnemyActor = EnemyFactory.make_enemy(EnemyFactory.load_def(&"controlled_super"), pos)
	_spawn_parent().add_child(sup)
	_minions.append(sup)
	sup.died.connect(_grant_xp_for_minion)
	telegraph_changed.emit("A controlled super joins the Chorus!")
	print("Controlled super deployed")


func _tick_pulse(delta: float) -> void:
	_pulse_t -= delta
	if _pulse_ring_t >= 0.0:
		_pulse_ring_t += delta
		if _pulse_ring != null:
			var grow: float = (_pulse_ring_t / tuning.telegraph_sec) if _pulse_ring_t < tuning.telegraph_sec else 1.0
			var s: float = lerpf(0.2, tuning.pulse_radius, clampf(grow, 0.0, 1.0))
			_pulse_ring.visible = true
			_pulse_ring.scale = Vector3(s, 1.0, s)
		if _pulse_ring_t >= tuning.telegraph_sec:
			_pulse_ring_t = -1.0
			if _pulse_ring != null:
				_pulse_ring.visible = false
			_fire_pulse()
	elif _pulse_t <= tuning.telegraph_sec and _pulse_ring_t < 0.0:
		_pulse_ring_t = 0.0
		_pulse_ring.global_position = Vector3(global_position.x, 0.15, global_position.z)
		telegraph_changed.emit("PSYCHIC PULSE — get airborne or get clear!")
		print("Conductor charging psychic pulse")


func _fire_pulse() -> void:
	_pulse_t = tuning.pulse_interval_sec
	if _player == null or _player.is_dead():
		return
	var flat_to_player: Vector3 = _player.global_position - global_position
	flat_to_player.y = 0.0
	var grounded: bool = _player.is_on_floor()
	if flat_to_player.length() <= tuning.pulse_radius and grounded:
		var dir: Vector3 = flat_to_player.normalized() if flat_to_player.length() > 0.01 else Vector3.UP
		_player.apply_damage_event(DamageEvent.new(self, _player, tuning.pulse_damage, DamageEvent.Type.PSYCHIC, dir * 10.0 + Vector3.UP * 6.0, [&"pulse"]))
		print("Psychic pulse hit the player")
	else:
		print("Psychic pulse dodged (airborne or clear)")
	telegraph_changed.emit("")


func _tick_pulse_ring(_delta: float) -> void:
	pass # ring growth handled in _tick_pulse


func _hover_move(delta: float, dampened: bool = false) -> void:
	if _player == null:
		velocity = velocity.move_toward(Vector3.ZERO, 20.0 * delta)
		move_and_slide()
		return
	_orbit_angle += delta * 0.07
	var anchor: Vector3 = _player.global_position + Vector3(cos(_orbit_angle), 0.0, sin(_orbit_angle)) * tuning.hover_preferred_range
	anchor.y = _player.global_position.y + 2.1 + sin(_hover_t * 1.7) * 0.3
	var desired: Vector3 = (anchor - global_position).limit_length(tuning.hover_speed * (0.25 if dampened else 1.0))
	velocity = velocity.move_toward(desired, 22.0 * delta)
	move_and_slide()
	var to_player: Vector3 = _player.global_position - global_position
	to_player.y = 0.0
	if to_player.length() > 0.1 and _mesh_pivot != null:
		var target_yaw: float = atan2(-to_player.x, -to_player.z)
		_mesh_pivot.rotation.y = lerp_angle(_mesh_pivot.rotation.y, target_yaw, clampf(delta * 3.0, 0.0, 1.0))


func _ground_ring_pos(center: Vector3, radius: float) -> Vector3:
	var angle: float = randf() * TAU
	var flat: Vector3 = center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
	var params := PhysicsRayQueryParameters3D.create(flat + Vector3.UP * 30.0, flat + Vector3.DOWN * 40.0, 1)
	var result: Dictionary = get_world_3d().direct_space_state.intersect_ray(params)
	if result.is_empty():
		return flat + Vector3.UP * 0.3
	return (result["position"] as Vector3) + Vector3.UP * 0.2


func _spawn_parent() -> Node:
	if _player != null and _player.get_parent() != null:
		return _player.get_parent()
	return get_tree().root


func _resolve_player() -> void:
	if _player == null:
		_player = GameState.get_first_player() as PlayerController


func _burst(pos: Vector3, color: Color, amount: int) -> void:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.ZERO
	pm.spread = 180.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 6.0
	pm.gravity = Vector3(0.0, -3.0, 0.0)
	p.process_material = pm
	var sphere := SphereMesh.new()
	sphere.radius = 0.07
	sphere.height = 0.14
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	sphere.material = mat
	p.draw_pass_1 = sphere
	p.position = pos
	get_tree().root.add_child(p)
	p.emitting = true
	var timer: SceneTreeTimer = get_tree().create_timer(1.1, true, false, true)
	timer.timeout.connect(p.queue_free)


func _build_body() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.5
	capsule.height = 2.0
	shape.shape = capsule
	add_child(shape)
	_mesh_pivot = Node3D.new()
	_mesh_pivot.name = "MeshPivot"
	add_child(_mesh_pivot)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.32, 0.22, 0.42)
	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.5
	body_mesh.height = 2.0
	body_mesh.material = body_mat
	body.mesh = body_mesh
	_mesh_pivot.add_child(body)
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.22, 0.16, 0.3)
	var head := MeshInstance3D.new()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.55, 0.55, 0.55)
	head_mesh.material = head_mat
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.25, 0.0)
	_mesh_pivot.add_child(head)
	var collar := MeshInstance3D.new()
	var collar_mesh := TorusMesh.new()
	collar_mesh.inner_radius = 0.42
	collar_mesh.outer_radius = 0.68
	collar_mesh.material = body_mat
	collar.mesh = collar_mesh
	collar.position = Vector3(0.0, 0.85, 0.0)
	collar.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_mesh_pivot.add_child(collar)
	_antenna_mat = StandardMaterial3D.new()
	_antenna_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_antenna_mat.albedo_color = Color(0.72, 0.4, 1.0)
	var antenna := MeshInstance3D.new()
	var ant_mesh := SphereMesh.new()
	ant_mesh.radius = 0.22
	ant_mesh.height = 0.44
	ant_mesh.material = _antenna_mat
	antenna.mesh = ant_mesh
	antenna.position = Vector3(0.0, 1.85, 0.0)
	_mesh_pivot.add_child(antenna)
	# Backlash mirror shell (visible dome while aura is up)
	_aura_mat = StandardMaterial3D.new()
	_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_aura_mat.albedo_color = Color(0.85, 0.45, 1.0, 0.18)
	_aura_mesh = MeshInstance3D.new()
	var aura_sphere := SphereMesh.new()
	aura_sphere.radius = 2.3
	aura_sphere.height = 4.6
	aura_sphere.material = _aura_mat
	_aura_mesh.mesh = aura_sphere
	_aura_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_mesh.visible = false
	add_child(_aura_mesh)
	# Pulse telegraph ring (ground-projected, grows during telegraph)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(1.0, 0.45, 0.85, 0.35)
	_pulse_ring = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.85
	ring_mesh.outer_radius = 1.0
	ring_mesh.material = ring_mat
	_pulse_ring.mesh = ring_mesh
	_pulse_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pulse_ring.visible = false
	add_child(_pulse_ring)
