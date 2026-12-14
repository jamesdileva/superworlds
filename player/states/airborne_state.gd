class_name AirborneState
extends PlayerState
## Sprint 02 (M1): gravity arc, air control, coyote-time jumps, ledge mantle assist,
## wall-run entry, and flight engagement (hold jump — see sprint-02 doc).


func physics_update(delta: float) -> int:
	var c: PlayerController = controller

	c.velocity.y = maxf(c.velocity.y - c.get_gravity_strength() * delta, -80.0)

	var wish: Vector3 = c.get_wish_direction()
	if wish.length() > 0.05:
		c.apply_horizontal(delta, wish, maxf(c.ground_target_speed(), c.tuning.run_speed * 0.5), c.tuning.air_accel)

	# Coyote-time jump (buffer managed by controller timers).
	if c.try_consume_jump(true):
		c.velocity.y = c.tuning.jump_velocity(c.get_gravity_strength())
		return PlayerController.State.AIRBORNE

	# Flight engagement (gate polish): jump must be HELD continuously airborne beyond the
	# tuning hold time (and no longer rising fast) — taps/short holds just jump, no accidental fly-by.
	if c.intent.jump_held:
		c.airborne_hold_time += delta
	else:
		c.airborne_hold_time = 0.0
	if c.airborne_hold_time >= c.tuning.flight_takeoff_hold_time and c.velocity.y <= 3.0 and not c.is_suppressed():
		c.velocity.y = maxf(c.velocity.y, c.tuning.takeoff_pop_velocity)
		return PlayerController.State.FLYING

	if c.try_enter_wallrun():
		return PlayerController.State.PARKOUR

	# Mantle assist: falling toward a ledge top within mantle range.
	var obstacle: Dictionary = c.get_forward_obstacle()
	if c.velocity.y < 2.0 and wish.length() > 0.1 and not obstacle.is_empty():
		var top: float = float(obstacle["top"])
		var rel: float = top - c.global_position.y
		if rel > 0.05 and rel <= c.tuning.mantle_max_height:
			c.begin_scripted(PlayerController.ParkourMode.MANTLE, c.scripted_landing_ahead(top), c.tuning.mantle_duration)
			return PlayerController.State.PARKOUR

	if c.is_on_floor():
		return PlayerController.State.GROUNDED
	return PlayerController.State.AIRBORNE
