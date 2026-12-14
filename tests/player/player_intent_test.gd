# tests/player/player_intent_test.gd
extends GdUnitTestSuite
## Sprint 02 (M1, Specs §1) + Sprint 03 (M2 ability pulses): scramble transforms, fairness caps
## (<=4 s, >=6 s cooldown, never two hostile), button swap, blank, lag pipeline. Synthetic frames
## only — no real Input needed, which is exactly why the intent layer exists.

func _make_intent() -> PlayerIntent:
	return auto_free(PlayerIntent.new())


func _feed(intent: PlayerIntent, move: Vector2, jump_p: bool, slide_p: bool, slide_h: bool, sprint: bool, jump_h: bool, delta: float) -> void:
	intent.feed_frame(move, jump_p, slide_p, slide_h, sprint, jump_h, false, false, false, false, false, false, false, false, delta)


func test_invert_flips_forward_axis() -> void:
	var intent := _make_intent()
	assert_bool(intent.apply_scramble(PlayerIntent.ScrambleKind.INVERT, 2.0)).is_true()
	var result: Vector2 = intent.apply_move_scramble(Vector2(0.5, -1.0))
	assert_float(result.x).is_equal_approx(0.5, 0.0001)
	assert_float(result.y).is_equal_approx(1.0, 0.0001)


func test_rotate_defaults_to_180_degrees() -> void:
	var intent := _make_intent()
	assert_bool(intent.apply_scramble(PlayerIntent.ScrambleKind.ROTATE, 2.0)).is_true()
	var result: Vector2 = intent.apply_move_scramble(Vector2(1.0, 0.0))
	assert_float(result.x).is_equal_approx(-1.0, 0.0001)
	assert_float(result.y).is_equal_approx(0.0, 0.0001)


func test_second_hostile_rejected_while_active() -> void:
	var intent := _make_intent()
	assert_bool(intent.apply_scramble(PlayerIntent.ScrambleKind.SWAP, 2.0)).is_true()
	assert_bool(intent.apply_scramble(PlayerIntent.ScrambleKind.INVERT, 2.0)).is_false()
	assert_int(intent.active_kind()).is_equal(PlayerIntent.ScrambleKind.SWAP)


func test_duration_clamped_to_four_seconds() -> void:
	var intent := _make_intent()
	assert_bool(intent.apply_scramble(PlayerIntent.ScrambleKind.INVERT, 10.0)).is_true()
	assert_float(intent.active_remaining()).is_equal_approx(4.0, 0.0001)


func test_scramble_expires_then_cooldown_blocks_reapply() -> void:
	var intent := _make_intent()
	assert_bool(intent.apply_scramble(PlayerIntent.ScrambleKind.INVERT, 1.0)).is_true()
	intent.tick_scrambles(1.1)
	assert_int(intent.active_kind()).is_equal(PlayerIntent.ScrambleKind.NONE)
	# Same kind inside the 6 s cooldown window: rejected.
	assert_bool(intent.apply_scramble(PlayerIntent.ScrambleKind.INVERT, 1.0)).is_false()
	# A different kind is allowed during the cooldown.
	assert_bool(intent.apply_scramble(PlayerIntent.ScrambleKind.SWAP, 1.0)).is_true()
	intent.tick_scrambles(1.0) # expire swap
	intent.tick_scrambles(5.0) # finish invert cooldown
	intent.tick_scrambles(1.0)
	assert_bool(intent.apply_scramble(PlayerIntent.ScrambleKind.INVERT, 1.0)).is_true()


func test_swap_exchanges_jump_and_slide_pulses() -> void:
	var intent := _make_intent()
	var swapped: Vector2i = intent.scramble_buttons(true, false)
	assert_int(swapped.x).is_equal(1) # no scramble yet: jump stays jump
	assert_bool(intent.apply_scramble(PlayerIntent.ScrambleKind.SWAP, 2.0)).is_true()
	swapped = intent.scramble_buttons(true, false)
	assert_int(swapped.x).is_equal(0)
	assert_int(swapped.y).is_equal(1)
	# Through the full pipeline: a slide press arrives as a jump press.
	_feed(intent, Vector2.ZERO, false, true, false, false, false, 0.016)
	assert_bool(intent.jump_pressed).is_true()
	assert_bool(intent.slide_pressed).is_false()


func test_blank_suppresses_jump_output() -> void:
	var intent := _make_intent()
	assert_bool(intent.apply_scramble(PlayerIntent.ScrambleKind.BLANK, 2.0)).is_true()
	assert_bool(intent.allows_jump()).is_false()
	_feed(intent, Vector2.ZERO, true, false, false, true, false, 0.016)
	assert_bool(intent.jump_pressed).is_false()
	assert_bool(intent.jump_held).is_false() # Blank dead-slots held jump too (no flight through Blank)


func test_lag_delays_samples_by_param_seconds() -> void:
	var intent := _make_intent()
	assert_bool(intent.apply_scramble(PlayerIntent.ScrambleKind.LAG, 3.0, 0.2)).is_true()
	_feed(intent, Vector2(1.0, 0.0), false, false, false, false, false, 0.1)
	assert_float(intent.move_vector.x).is_equal_approx(0.0, 0.0001) # nothing released yet
	_feed(intent, Vector2(0.0, 1.0), false, false, false, false, false, 0.1)
	assert_float(intent.move_vector.x).is_equal_approx(0.0, 0.0001) # first sample still aging
	_feed(intent, Vector2(0.0, -1.0), false, false, false, false, false, 0.1)
	assert_float(intent.move_vector.x).is_equal_approx(1.0, 0.0001) # first sample released at 0.2 s
	assert_float(intent.move_vector.y).is_equal_approx(0.0, 0.0001)
