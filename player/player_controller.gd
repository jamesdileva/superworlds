class_name PlayerController
extends CharacterBody3D
## Sprint 02 (M1, Specs §2): movement state machine host. Owns timers (coyote/buffer),
## shared movement helpers, facing, and state transitions; per-state motion lives in
## `player/states/*`. Reads ONLY `PlayerIntent` for input (AGENTS.md §5.3) and emits
## state changes on `EventBus` (never calls other systems directly).
##
## States: GROUNDED / PARKOUR / AIRBORNE / FLYING implemented. COMBAT_DASH, STUNNED and
## SUPPRESSED are reserved enum values (classes land with M2/M9) and are never entered in M1.

enum State { GROUNDED, PARKOUR, AIRBORNE, FLYING, COMBAT_DASH, STUNNED, SUPPRESSED }
enum ParkourMode { NONE, SLIDE, VAULT, MANTLE, WALLRUN }

@export var tuning: MovementTuning

var state: int = State.GROUNDED
var parkour_mode: int = ParkourMode.NONE
var parkour_timer: float = 0.0
var slide_direction: Vector3 = Vector3.ZERO
var scripted_from: Vector3 = Vector3.ZERO
var scripted_to: Vector3 = Vector3.ZERO
var scripted_duration: float = 0.0
var wallrun_direction: Vector3 = Vector3.ZERO
var wallrun_normal: Vector3 = Vector3.ZERO
var wallrun_side: int = 0 # -1 left wall, +1 right wall
var scripted_distance: float = 0.0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var airborne_hold_time: float = 0.0 # continuous jump-hold while airborne (flight engage gate)

@onready var intent: PlayerIntent = $PlayerIntent
@onready var ability_runner: AbilityRunner = $AbilityRunner
@onready var rig: CameraRig = $CameraRig
@onready var mesh_pivot: Node3D = $MeshPivot
@onready var ray_front: RayCast3D = $WallRayFront
@onready var ray_low: RayCast3D = $WallRayLow # gate polish: low ray catches ledges the y=1.0 front ray passes over
@onready var ray_left: RayCast3D = $WallRayLeft
@onready var ray_right: RayCast3D = $WallRayRight

var _states: Dictionary = {}
var _prev_vy: float = 0.0
var _was_on_floor: bool = true
var _health: HealthComponent
var customization: Customization
var _spawn_pos: Vector3 = Vector3.ZERO
var _spawn_captured: bool = false
var _suppressed: bool = false # M7 dampener field (flight+abilities off; see set_suppression)
var _suppression_strength: float = 1.0
var _stagger_t: float = 0.0 # M9 Backlash stagger (STUNNED state, brief input-free fall)
var _pre_stagger_state: int = State.GROUNDED


func _ready() -> void:
	if tuning == null:
		tuning = MovementTuning.new()
	_states = {
		State.GROUNDED: GroundedState.new(self),
		State.PARKOUR: ParkourState.new(self),
		State.AIRBORNE: AirborneState.new(self),
		State.FLYING: FlyingState.new(self),
	}
	GameState.register_player(self)
	# M3: player health (death respawn stub — proper GTA points arrive M7) + grab/throw.
	_health = HealthComponent.new()
	_health.max_health = 100.0
	add_child(_health)
	_health.died.connect(_on_player_died)
	_health.reset()
	var grabber := GrabController.new()
	grabber.name = "GrabController"
	add_child(grabber)
	# M10 customization component (visual state lives here; SaveSystem persists its dict).
	customization = Customization.new()
	customization.name = "Customization"
	add_child(customization)
	(_states[state] as PlayerState).enter()


func _exit_tree() -> void:
	GameState.unregister_player(self)


## M3 damage intake (enemies build DamageEvents against us). Small horizontal shove only —
## the player is the immovable fantasy; weight comes from impact feedback, not ragdolling.
func apply_damage_event(event: DamageEvent) -> void:
	if _health == null or event == null:
		return
	_health.apply_damage(event)
	velocity.x += event.force_vector.x * 0.25
	velocity.z += event.force_vector.z * 0.25


func is_dead() -> bool:
	return _health != null and _health.is_dead()


func get_current_health() -> float:
	return _health.current_health if _health != null else 0.0


func get_max_health() -> float:
	return _health.max_health if _health != null else 100.0


## SaveSystem restore entry (amount <= 0 revives at full via reset semantics in component).
func restore_health(amount: float) -> void:
	if _health == null:
		return
	if amount <= 0.0:
		_health.reset()
	else:
		_health.set_current_health(amount)


## M7 dampener field control (DampenerUnit calls this; HUDs read is_suppressed()).
func set_suppression(active: bool, strength: float = 1.0) -> void:
	_suppressed = active
	_suppression_strength = clampf(strength, 0.0, 1.0)


func is_suppressed() -> bool:
	return _suppressed


func suppression_strength() -> float:
	return _suppression_strength


## M9 Backlash stagger: brief STUNNED fall (input ignored, momentum decays). Boss calls this.
func add_stagger(duration_sec: float) -> void:
	if duration_sec <= 0.0:
		return
	if _stagger_t <= 0.0:
		_pre_stagger_state = state
		EventBus.player_state_changed.emit(self, state, State.STUNNED)
		state = State.STUNNED
	_stagger_t = maxf(_stagger_t, duration_sec)


func is_staggered() -> bool:
	return _stagger_t > 0.0


## Nearest of candidate points (pure, unit-tested). Returns `from` when candidates is empty.
static func nearest_respawn_pos(from: Vector3, candidates: Array[Vector3]) -> Vector3:
	if candidates.is_empty():
		return from
	var best: Vector3 = candidates[0]
	var best_d: float = from.distance_squared_to(best)
	for candidate: Vector3 in candidates:
		var d: float = from.distance_squared_to(candidate)
		if d < best_d:
			best_d = d
			best = candidate
	return best


func _on_player_died() -> void:
	# M7 GTA-style: nearest respawn marker wins over the scene spawn; heat resets (Specs §6/§9).
	var points: Array[Vector3] = []
	for found: Node in get_tree().get_nodes_in_group("respawn_points"):
		var marker := found as Node3D
		if marker != null:
			points.append(marker.global_position)
	# M10 mission checkpoint override (MissionRunner sets meta "respawn_override" per step).
	var destination: Vector3 = nearest_respawn_pos(global_position, points) if not points.is_empty() else _spawn_pos
	if has_meta("respawn_override"):
		destination = get_meta("respawn_override") as Vector3
	print("Player died — respawning at ", destination, " (heat reset)")
	global_position = destination + Vector3.UP * 0.4
	velocity = Vector3.ZERO
	state = State.GROUNDED
	parkour_mode = ParkourMode.NONE
	_suppressed = false
	_stagger_t = 0.0
	_health.reset()
	HeatService.reset()


func _physics_process(delta: float) -> void:
	if not _spawn_captured:
		_spawn_pos = global_position
		_spawn_captured = true
	# M2 slow-mo compensation (TimeService spike): states/timers run on player-time delta;
	# velocity is scaled by the same factor for the move call only, so displacement matches
	# player-time math while the world crawls. Restored immediately after.
	var comp: float = TimeService.get_player_compensation()
	var sdelta: float = delta * comp
	intent.poll(sdelta)
	_tick_timers(sdelta)

	# M9 stagger branch: fall/decay only (no state machines, no facing updates) until it expires.
	if _stagger_t > 0.0:
		_stagger_t -= sdelta
		_prev_vy = velocity.y
		set_horizontal(horizontal_velocity().move_toward(Vector3.ZERO, 30.0 * sdelta))
		if is_on_floor():
			velocity.y = -1.0
		else:
			velocity.y = maxf(velocity.y - get_gravity_strength() * sdelta, -50.0)
		var stagger_saved: Vector3 = velocity
		velocity = stagger_saved * comp
		move_and_slide()
		velocity = stagger_saved
		_check_landing()
		if _stagger_t <= 0.0:
			var restored: int = _pre_stagger_state if _pre_stagger_state != State.FLYING else State.AIRBORNE
			EventBus.player_state_changed.emit(self, state, restored)
			state = restored
			if _states.has(state):
				(_states[state] as PlayerState).enter()
		return

	_prev_vy = velocity.y

	var prev_state: int = state
	var next: int = (_states[state] as PlayerState).physics_update(sdelta)
	var saved_velocity: Vector3 = velocity
	velocity = saved_velocity * comp
	move_and_slide()
	velocity = saved_velocity
	_check_landing()

	if next != state:
		if _states.has(next):
			(_states[state] as PlayerState).exit()
			state = next
			if state == State.AIRBORNE:
				airborne_hold_time = 0.0
			(_states[state] as PlayerState).enter()
			EventBus.player_state_changed.emit(self, prev_state, state)
		else:
			push_warning("PlayerController: reserved state %d has no M1 implementation; staying in %d" % [next, state])

	# M7 dampener: suppression forcibly exits flight (falls to airborne, no pop).
	if _suppressed and state == State.FLYING:
		(_states[state] as PlayerState).exit()
		state = State.AIRBORNE
		airborne_hold_time = 0.0
		(_states[state] as PlayerState).enter()
		EventBus.player_state_changed.emit(self, State.FLYING, State.AIRBORNE)
		velocity.y = minf(velocity.y, 0.0)

	_update_facing(delta)
	if intent.cam_mode_pressed:
		rig.set_first_person(not rig.first_person)


func _tick_timers(delta: float) -> void:
	if intent.jump_pressed:
		jump_buffer_timer = tuning.input_buffer_time
	else:
		jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
	if is_on_floor():
		coyote_timer = tuning.coyote_time
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)


func _check_landing() -> void:
	var on_floor_now: bool = is_on_floor()
	if not _was_on_floor and on_floor_now and _prev_vy <= -tuning.hard_land_speed:
		EventBus.player_hard_landed.emit(self, -_prev_vy)
	_was_on_floor = on_floor_now


# --- Shared movement helpers (used by states) ---

func get_gravity_strength() -> float: # NOT get_gravity(): PhysicsBody3D owns that name (returns Vector3)
	return float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * tuning.gravity_scale


## Camera-yaw-relative wish direction on the ground plane (length <= 1, analog stick preserved).
## While the power wheel is held the player is rooted (M2 owner note: holding S/back to aim the
## wheel must not walk you backward or spin your facing); quadrant aim still reads raw intent.
func get_wish_direction() -> Vector3:
	if intent != null and intent.wheel_held:
		return Vector3.ZERO
	var basis_yaw: Basis = rig.global_transform.basis
	var forward: Vector3 = -basis_yaw.z
	forward.y = 0.0
	if forward.length() > 0.001:
		forward = forward.normalized()
	var right: Vector3 = basis_yaw.x
	right.y = 0.0
	if right.length() > 0.001:
		right = right.normalized()
	var wish: Vector3 = right * intent.move_vector.x - forward * intent.move_vector.y
	if wish.length() > 1.0:
		wish = wish.normalized()
	return wish


## Full-3D flight wish: camera look direction (with pitch) + strafing on the yaw plane.
func get_flight_wish_direction() -> Vector3:
	if intent != null and intent.wheel_held:
		return Vector3.ZERO
	var look: Vector3 = rig.get_look_direction()
	var right: Vector3 = rig.global_transform.basis.x
	right.y = 0.0
	if right.length() > 0.001:
		right = right.normalized()
	var wish: Vector3 = look * (-intent.move_vector.y) + right * intent.move_vector.x
	if wish.length() > 1.0:
		wish = wish.normalized()
	return wish


func horizontal_velocity() -> Vector3:
	return Vector3(velocity.x, 0.0, velocity.z)


func horizontal_speed() -> float:
	return horizontal_velocity().length()


func set_horizontal(v: Vector3) -> void:
	velocity.x = v.x
	velocity.z = v.z


## Analog target speed: stick magnitude lerps walk->run; sprint held boosts to sprint speed.
func ground_target_speed() -> float:
	var analog: float = clampf(intent.move_vector.length(), 0.0, 1.0)
	if analog < 0.05:
		return 0.0
	if intent.sprint_held and analog > 0.5:
		return tuning.sprint_speed
	return lerpf(tuning.walk_speed, tuning.run_speed, analog)


func apply_horizontal(delta: float, wish: Vector3, target_speed: float, accel: float) -> void:
	set_horizontal(horizontal_velocity().move_toward(wish * target_speed, accel * delta))


func apply_ground(delta: float) -> void:
	var wish: Vector3 = get_wish_direction()
	var rate: float = tuning.ground_accel if wish.length() > 0.05 else tuning.ground_decel
	apply_horizontal(delta, wish, ground_target_speed(), rate)


## Consumes the buffered jump when grounded (or within coyote time if allowed).
func try_consume_jump(allow_coyote: bool) -> bool:
	if jump_buffer_timer <= 0.0:
		return false
	if is_on_floor() or (allow_coyote and coyote_timer > 0.0):
		jump_buffer_timer = 0.0
		coyote_timer = 0.0
		return true
	return false


func facing_direction() -> Vector3:
	var f: Vector3 = -mesh_pivot.global_transform.basis.z
	f.y = 0.0
	if f.length() > 0.001:
		return f.normalized()
	return Vector3.FORWARD


## Forward obstacle probe (gate polish): low ray first (catches sub-1.0 m ledges the chest-height
## front ray passes over), then front ray. Returns {"hit": Vector3, "top": float} or {} when clear.
func get_forward_obstacle() -> Dictionary:
	var hit_ray: RayCast3D = null
	if ray_low.is_colliding():
		hit_ray = ray_low
	elif ray_front.is_colliding():
		hit_ray = ray_front
	else:
		return {}
	var hit: Vector3 = hit_ray.get_collision_point()
	return {"hit": hit, "top": probe_top_at(hit)}


## Global Y of the top face at a point (vertical probe), or -INF when nothing is there.
func probe_top_at(hit: Vector3) -> float:
	var from := Vector3(hit.x, global_position.y + tuning.mantle_max_height + 1.0, hit.z)
	var to := Vector3(hit.x, global_position.y - 1.0, hit.z)
	var params := PhysicsRayQueryParameters3D.create(from, to, 1)
	var result: Dictionary = get_world_3d().direct_space_state.intersect_ray(params)
	if result.is_empty():
		return -INF
	return (result["position"] as Vector3).y


## Where a vault/mantle hop should land: just past the probed edge, on top of it.
func scripted_landing_ahead(top_y: float) -> Vector3:
	var hit: Vector3 = ray_front.get_collision_point()
	if ray_low.is_colliding():
		hit = ray_low.get_collision_point()
	var dir: Vector3 = get_wish_direction()
	if dir.length() < 0.05:
		dir = facing_direction()
	var to: Vector3 = Vector3(hit.x, top_y, hit.z) + dir * 0.9
	to.y = top_y + 0.05
	return to


func begin_parkour(mode: int, duration: float) -> void:
	parkour_mode = mode
	parkour_timer = duration


func begin_scripted(mode: int, to_pos: Vector3, duration: float) -> void:
	scripted_from = global_position
	scripted_to = to_pos
	scripted_distance = scripted_from.distance_to(scripted_to)
	scripted_duration = maxf(duration, 0.05)
	parkour_mode = mode
	parkour_timer = scripted_duration


## Wall-run entry test (airborne states): side ray contact + speed + pressing into the wall.
func try_enter_wallrun() -> bool:
	if horizontal_speed() < tuning.run_speed * 0.7:
		return false
	var ray: RayCast3D = null
	var side: int = 0
	if ray_right.is_colliding():
		ray = ray_right
		side = 1
	elif ray_left.is_colliding():
		ray = ray_left
		side = -1
	else:
		return false
	var normal: Vector3 = ray.get_collision_normal()
	var wish: Vector3 = get_wish_direction()
	if wish.length() < 0.1 or wish.dot(normal) > -0.15:
		return false # not pressing toward the wall
	var h: Vector3 = horizontal_velocity()
	var tangent: Vector3 = h - normal * h.dot(normal)
	if tangent.length() < 0.1:
		return false
	wallrun_direction = tangent.normalized()
	wallrun_normal = normal
	wallrun_side = side
	begin_parkour(ParkourMode.WALLRUN, tuning.wallrun_duration)
	velocity.y = 0.0
	return true


func set_first_person_visual(on: bool) -> void:
	mesh_pivot.visible = not on


## M5: streaming speed cap from the scene ChunkStreamer (INF-ish when no streamer exists).
var _streamer_cache: Node = null


func cached_streamer_speed_cap() -> float:
	if _streamer_cache == null or not is_instance_valid(_streamer_cache):
		_streamer_cache = get_tree().get_first_node_in_group("chunk_streamer")
	if _streamer_cache != null and _streamer_cache.has_method("max_safe_speed"):
		return float(_streamer_cache.call("max_safe_speed"))
	return 9999.0


func state_name() -> String:
	var base: String = "?"
	match state:
		State.GROUNDED:
			base = "Grounded"
		State.PARKOUR:
			base = "Parkour"
		State.AIRBORNE:
			base = "Airborne"
		State.FLYING:
			base = "Flying"
		State.COMBAT_DASH:
			base = "CombatDash"
		State.STUNNED:
			base = "Stunned"
		State.SUPPRESSED:
			base = "Suppressed"
	if state == State.PARKOUR:
		match parkour_mode:
			ParkourMode.SLIDE:
				base += "/Slide"
			ParkourMode.VAULT:
				base += "/Vault"
			ParkourMode.MANTLE:
				base += "/Mantle"
			ParkourMode.WALLRUN:
				base += "/WallRun"
	return base


func _update_facing(delta: float) -> void:
	var dir: Vector3 = get_wish_direction()
	if dir.length() < 0.05:
		dir = horizontal_velocity()
	if dir.length() > 0.5:
		var target_yaw: float = atan2(-dir.x, -dir.z)
		var weight: float = 1.0 - exp(-12.0 * delta)
		mesh_pivot.rotation.y = lerp_angle(mesh_pivot.rotation.y, target_yaw, weight)
