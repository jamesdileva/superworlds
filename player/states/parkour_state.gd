class_name ParkourState
extends PlayerState
## Sprint 02 (M1): momentum parkour sub-modes living inside the Parkour state (Specs §2.1):
## SLIDE (momentum decay), VAULT/MANTLE (scripted hop arcs), WALLRUN (gravity-suspended wall ride).
## Feel simplifications are deliberate M1 stubs — refine after the owner playtest (see sprint-02 doc).


func physics_update(delta: float) -> int:
	var c: PlayerController = controller
	c.parkour_timer -= delta
	match c.parkour_mode:
		PlayerController.ParkourMode.SLIDE:
			return _update_slide(delta)
		PlayerController.ParkourMode.VAULT, PlayerController.ParkourMode.MANTLE:
			return _update_scripted(delta)
		PlayerController.ParkourMode.WALLRUN:
			return _update_wallrun(delta)
		_:
			return PlayerController.State.GROUNDED


func _update_slide(delta: float) -> int:
	var c: PlayerController = controller
	var speed: float = maxf(c.horizontal_speed() - c.tuning.slide_decel * delta, 0.0)
	c.set_horizontal(c.slide_direction * speed)
	c.velocity.y = -1.0

	if c.try_consume_jump(true):
		c.velocity.y = c.tuning.jump_velocity(c.get_gravity_strength())
		c.parkour_mode = PlayerController.ParkourMode.NONE
		return PlayerController.State.AIRBORNE
	if c.parkour_timer <= 0.0 or speed < 2.0:
		c.parkour_mode = PlayerController.ParkourMode.NONE
		return PlayerController.State.GROUNDED
	return PlayerController.State.PARKOUR


func _update_scripted(delta: float) -> int:
	var c: PlayerController = controller
	# Gate polish: pressing jump mid-hop cancels the scripted move into a normal jump.
	# (Previously the position-error velocity fed back when collision stalled the hop -> launch spike.)
	if c.jump_buffer_timer > 0.0:
		c.jump_buffer_timer = 0.0
		c.velocity.y = c.tuning.jump_velocity(c.get_gravity_strength()) * 0.9
		c.parkour_mode = PlayerController.ParkourMode.NONE
		return PlayerController.State.AIRBORNE
	var total: float = maxf(c.scripted_duration, 0.001)
	var t: float = clampf(1.0 - c.parkour_timer / total, 0.0, 1.0)
	var pos: Vector3 = c.scripted_from.lerp(c.scripted_to, t)
	pos.y += sin(PI * t) * 0.25 # hop bump over the lip
	var step: float = maxf(delta, 0.001)
	var commanded: Vector3 = Vector3(
		(pos.x - c.global_position.x) / step,
		(pos.y - c.global_position.y) / step,
		(pos.z - c.global_position.z) / step
	)
	# Clamp to ~2x the average scripted speed: catches up after a stall without launching.
	var max_speed: float = maxf(c.scripted_distance / total * 2.0, 10.0)
	c.velocity = commanded.limit_length(max_speed)

	if c.parkour_timer <= 0.0 or t >= 1.0:
		c.parkour_mode = PlayerController.ParkourMode.NONE
		return PlayerController.State.GROUNDED if c.is_on_floor() else PlayerController.State.AIRBORNE
	return PlayerController.State.PARKOUR


func _update_wallrun(_delta: float) -> int:
	var c: PlayerController = controller

	# Wall-jump out of the run.
	if c.jump_buffer_timer > 0.0:
		c.jump_buffer_timer = 0.0
		c.velocity.y = c.tuning.jump_velocity(c.get_gravity_strength()) * 0.85
		var speed: float = maxf(c.horizontal_speed(), c.tuning.run_speed)
		c.set_horizontal(c.wallrun_direction * speed * 0.6 - c.wallrun_normal * 7.0)
		c.parkour_mode = PlayerController.ParkourMode.NONE
		return PlayerController.State.AIRBORNE

	var ray: RayCast3D = c.ray_right if c.wallrun_side > 0 else c.ray_left
	var riding: bool = ray.is_colliding() and c.parkour_timer > 0.0 and c.horizontal_speed() > 4.0
	if not riding:
		# Fell off the wall (or timer expired): drop back to airborne, then land normally.
		c.parkour_mode = PlayerController.ParkourMode.NONE
		return PlayerController.State.GROUNDED if c.is_on_floor() else PlayerController.State.AIRBORNE

	var speed2: float = maxf(c.horizontal_speed(), c.tuning.run_speed)
	c.set_horizontal(c.wallrun_direction * speed2 - c.wallrun_normal * 1.0) # slight press into wall
	c.velocity.y = 0.0
	return PlayerController.State.PARKOUR
