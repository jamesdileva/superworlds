class_name FlyingState
extends PlayerState
## Sprint 02 (M1, Specs §2.2): hover/cruise flight. Camera-directed steering with turn-rate
## limits, sprint = cruise boost, jump held = ascend, slide held = descend/brake.
## Cruise speed is capped by the chunk streamer (`max_safe_speed`) from M5 — until then the
## tuning cruise value is the cap (smooth clamp, never abrupt, per Specs §2.2).


func physics_update(delta: float) -> int:
	var c: PlayerController = controller

	if c.is_on_floor():
		c.velocity.y = -1.0
		return PlayerController.State.GROUNDED

	var cruising: bool = c.intent.sprint_held
	var target_speed: float = c.tuning.cruise_speed if cruising else c.tuning.hover_speed
	# M5 streaming cap (Specs §2.2): the chunk streamer bounds safe flight speed; clamp smoothly
	# via move_toward below (never an abrupt velocity cut). No streamer in range scenes -> no cap.
	if c.cached_streamer_speed_cap() < target_speed:
		target_speed = c.cached_streamer_speed_cap()
	var turn_rate: float = c.tuning.cruise_turn_rate_deg if cruising else c.tuning.hover_turn_rate_deg

	var wish: Vector3 = c.get_flight_wish_direction()
	var vertical: float = 0.0
	if c.intent.jump_held:
		vertical += c.tuning.flight_vertical_speed
	if c.intent.slide_held:
		vertical -= c.tuning.flight_vertical_speed

	var target_h: Vector3 = wish * target_speed
	if wish.length() > 0.01 and c.velocity.length() > 0.5:
		# Turn-rate limited steering: slerp current dir toward wish dir by at most turn_rate*delta.
		var cur_dir: Vector3 = c.velocity.normalized()
		var angle: float = cur_dir.angle_to(wish)
		var max_step: float = deg_to_rad(turn_rate) * delta
		var dir: Vector3 = wish
		if angle > max_step and angle > 0.0001:
			dir = cur_dir.slerp(wish, max_step / angle)
		target_h = dir * target_speed

	c.velocity = c.velocity.move_toward(target_h + Vector3.UP * vertical, c.tuning.flight_accel * delta)
	return PlayerController.State.FLYING
