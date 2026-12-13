class_name GroundedState
extends PlayerState
## Sprint 02 (M1): ground movement, jump, slide entry, vault/mantle detection (Specs §2.1).


func physics_update(delta: float) -> int:
	var c: PlayerController = controller

	c.apply_ground(delta)
	c.velocity.y = -1.0 # ground stick; floor snap in CharacterBody3D keeps contact

	if c.try_consume_jump(true):
		c.velocity.y = c.tuning.jump_velocity(c.get_gravity_strength())
		return PlayerController.State.AIRBORNE

	# Slide: momentum move (Specs: begins above 10 m/s — sprint speed qualifies, run does not).
	if c.intent.slide_pressed and c.horizontal_speed() >= c.tuning.slide_min_speed:
		var h: Vector3 = c.horizontal_velocity()
		if h.length() > 0.01:
			c.slide_direction = h.normalized()
			c.begin_parkour(PlayerController.ParkourMode.SLIDE, c.tuning.slide_duration)
			return PlayerController.State.PARKOUR

	# Vault / mantle: assisted hop toward the probed ledge top (low ray catches small ledges).
	var wish: Vector3 = c.get_wish_direction()
	var obstacle: Dictionary = c.get_forward_obstacle()
	if wish.length() > 0.1 and not obstacle.is_empty():
		var top: float = float(obstacle["top"])
		var rel: float = top - c.global_position.y
		if rel > 0.05 and rel <= c.tuning.vault_max_height:
			c.begin_scripted(PlayerController.ParkourMode.VAULT, c.scripted_landing_ahead(top), c.tuning.vault_duration)
			return PlayerController.State.PARKOUR
		elif rel > c.tuning.vault_max_height and rel <= c.tuning.mantle_max_height:
			c.begin_scripted(PlayerController.ParkourMode.MANTLE, c.scripted_landing_ahead(top), c.tuning.mantle_duration)
			return PlayerController.State.PARKOUR

	return PlayerController.State.GROUNDED
