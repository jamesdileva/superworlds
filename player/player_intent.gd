class_name PlayerIntent
extends Node
## Sprint 02 (M1, Specs §1): the ONLY place gameplay-side code reads raw `Input`.
## The controller calls `poll(delta)` once per physics frame; everything downstream
## reads the output fields below. This is what makes control scrambles (M9 boss),
## cutscenes, and tests able to feed fake intent.
##
## Output conventions:
## - `move_vector`: Input.get_vector convention — x = strafe right(+), y = back(+) / forward(-).
## - `look_stick`: x = right(+), y = down(+) (same get_vector convention), persistent held state.
## - Mouse look accumulates in `_mouse_px` (captured mouse only); read via `consume_look_mouse_px()`.
## - Pulses (`*_pressed`) are true for exactly one poll per press.
##
## Scramble semantics (Specs §1 fairness: <=4 s, >=6 s per-type cooldown, never two hostile at once):
## - SWAP:  jump <-> slide pulses exchanged.
## - INVERT: move y-flip + look stick negated (whole control scheme reversed).
## - ROTATE: move vector rotated by `param` degrees (default 180).
## - LAG: move/buttons delayed by `param` seconds (default 0.2). Camera-mode pulse is NOT lagged.
## - BLANK: jump output suppressed (dead slot). Look stick is never blanked.
## Lag clock advances inside `feed_frame()`; cooldown/expiry advance in `tick_scrambles()` (poll calls both).

signal scramble_changed(active_kind: int, remaining: float)

const MAX_SCRAMBLE_DURATION: float = 4.0
const SCRAMBLE_COOLDOWN: float = 6.0
const DEFAULT_ROTATE_DEG: float = 180.0
const DEFAULT_LAG_SEC: float = 0.2

enum ScrambleKind { NONE, SWAP, INVERT, ROTATE, LAG, BLANK }

# --- Outputs (read by controller/rig after poll) ---
var move_vector: Vector2 = Vector2.ZERO
var look_stick: Vector2 = Vector2.ZERO
var jump_pressed: bool = false
var jump_held: bool = false
var slide_pressed: bool = false
var slide_held: bool = false # flight descend/brake reads held state
var sprint_held: bool = false
var cam_mode_pressed: bool = false
# Sprint 03 (M2) ability pulses — SWAP scramble does not touch these (documented: swap is jump/slide only).
var punch_pressed: bool = false
var slam_pressed: bool = false
var laser_pressed: bool = false
var clap_pressed: bool = false
var slowmo_pressed: bool = false
var wheel_held: bool = false
var grab_pressed: bool = false # Sprint 04 (M3)
var interact_pressed: bool = false # Sprint 11 (M10 dialogue/pickups)

var _mouse_px: Vector2 = Vector2.ZERO
var _time: float = 0.0
var _active_kind: int = ScrambleKind.NONE
var _active_remaining: float = 0.0
var _active_param: float = 0.0
var _cooldowns: Dictionary = {} # ScrambleKind -> seconds remaining
var _lag_queue: Array[Dictionary] = []


## Sample real input, advance scramble timers, push one frame through the pipeline.
func poll(delta: float) -> void:
	tick_scrambles(delta)
	var raw_move: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var raw_look: Vector2 = Input.get_vector("look_left", "look_right", "look_up", "look_down")
	look_stick = -raw_look if _active_kind == ScrambleKind.INVERT else raw_look
	feed_frame(
		raw_move,
		Input.is_action_just_pressed("jump"),
		Input.is_action_just_pressed("slide"),
		Input.is_action_pressed("slide"),
		Input.is_action_pressed("sprint"),
		Input.is_action_pressed("jump"),
		Input.is_action_just_pressed("ability_punch"),
		Input.is_action_just_pressed("ability_slam"),
		Input.is_action_just_pressed("ability_laser"),
		Input.is_action_just_pressed("ability_clap"),
		Input.is_action_just_pressed("ability_slowmo"),
		Input.is_action_pressed("power_wheel"),
		Input.is_action_just_pressed("grab"),
		Input.is_action_just_pressed("interact"),
		delta
	)
	cam_mode_pressed = Input.is_action_just_pressed("cam_first_person")


## Push one synthetic or real input frame through the scramble pipeline and set outputs.
## Advances the lag clock by `delta`. Lagged frames keep previous outputs until a sample releases.
func feed_frame(move_in: Vector2, jump_pulse_in: bool, slide_pulse_in: bool, slide_held_in: bool, sprint_in: bool, jump_held_in: bool, punch_in: bool, slam_in: bool, laser_in: bool, clap_in: bool, slowmo_in: bool, wheel_held_in: bool, grab_in: bool, interact_in: bool, delta: float) -> void:
	_time += delta
	var sample: Dictionary = {
		"move": move_in, "jump": jump_pulse_in, "slide": slide_pulse_in, "slide_held": slide_held_in,
		"sprint": sprint_in, "jump_held": jump_held_in,
		"punch": punch_in, "slam": slam_in, "laser": laser_in, "clap": clap_in, "slowmo": slowmo_in,
		"wheel": wheel_held_in, "grab": grab_in, "interact": interact_in, "t": _time,
	}
	if _active_kind == ScrambleKind.LAG:
		_lag_queue.append(sample)
		var released: Dictionary = {}
		while not _lag_queue.is_empty():
			var head: Dictionary = _lag_queue[0]
			if _time - float(head["t"]) >= _active_param:
				released = head
				_lag_queue.pop_front()
			else:
				break
		if released.is_empty():
			return # previous outputs persist: that stale-input feel IS the lag scramble
		sample = released

	move_vector = apply_move_scramble(sample["move"] as Vector2)
	var swapped: Vector2i = scramble_buttons(bool(sample["jump"]), bool(sample["slide"]))
	jump_pressed = swapped.x == 1 and allows_jump()
	slide_pressed = swapped.y == 1
	slide_held = bool(sample["slide_held"])
	sprint_held = bool(sample["sprint"])
	jump_held = bool(sample["jump_held"]) and allows_jump() # Blank dead-slots held jump too (no flight-engage through Blank)
	punch_pressed = bool(sample["punch"])
	slam_pressed = bool(sample["slam"])
	laser_pressed = bool(sample["laser"])
	clap_pressed = bool(sample["clap"])
	slowmo_pressed = bool(sample["slowmo"])
	wheel_held = bool(sample["wheel"])
	grab_pressed = bool(sample["grab"])
	interact_pressed = bool(sample["interact"])


## Advance scramble cooldowns and active-effect expiry.
func tick_scrambles(delta: float) -> void:
	var finished: Array = []
	for kind in _cooldowns.keys():
		_cooldowns[kind] = float(_cooldowns[kind]) - delta
		if float(_cooldowns[kind]) <= 0.0:
			finished.append(kind)
	for kind in finished:
		_cooldowns.erase(kind)

	if _active_kind != ScrambleKind.NONE:
		_active_remaining -= delta
		if _active_remaining <= 0.0:
			var ended: int = _active_kind
			_cooldowns[ended] = SCRAMBLE_COOLDOWN # per-type cooldown starts at expiry (Specs §1)
			_active_kind = ScrambleKind.NONE
			_active_remaining = 0.0
			_active_param = 0.0
			if ended == ScrambleKind.LAG:
				_lag_queue.clear()
			scramble_changed.emit(ScrambleKind.NONE, 0.0)


## Try to start a scramble. Returns false (effect NOT applied) when: another scramble is
## active, this kind is on cooldown, or the duration is non-positive. Duration is clamped to 4 s.
## `param`: ROTATE = degrees (default 180), LAG = seconds (default 0.2); ignored otherwise.
func apply_scramble(kind: int, duration_sec: float, param: float = 0.0) -> bool:
	if kind == ScrambleKind.NONE or duration_sec <= 0.0:
		return false
	if _active_kind != ScrambleKind.NONE or _cooldowns.has(kind):
		return false
	_active_kind = kind
	_active_remaining = minf(duration_sec, MAX_SCRAMBLE_DURATION)
	_active_param = param
	if kind == ScrambleKind.ROTATE and _active_param == 0.0:
		_active_param = DEFAULT_ROTATE_DEG
	if kind == ScrambleKind.LAG and _active_param == 0.0:
		_active_param = DEFAULT_LAG_SEC
	scramble_changed.emit(_active_kind, _active_remaining)
	return true


func active_kind() -> int:
	return _active_kind


func active_remaining() -> float:
	return _active_remaining


## Move-vector transform for the currently active scramble (INVERT / ROTATE only).
func apply_move_scramble(v: Vector2) -> Vector2:
	match _active_kind:
		ScrambleKind.INVERT:
			return Vector2(v.x, -v.y)
		ScrambleKind.ROTATE:
			return v.rotated(deg_to_rad(_active_param))
		_:
			return v


## Button-swap transform: returns (jump, slide) as 0/1 after SWAP scrambling.
func scramble_buttons(jump_pulse: bool, slide_pulse: bool) -> Vector2i:
	if _active_kind == ScrambleKind.SWAP:
		return Vector2i(1 if slide_pulse else 0, 1 if jump_pulse else 0)
	return Vector2i(1 if jump_pulse else 0, 1 if slide_pulse else 0)


## False while BLANK is active (jump slot dead).
func allows_jump() -> bool:
	return _active_kind != ScrambleKind.BLANK


func kind_name(kind: int) -> String:
	match kind:
		ScrambleKind.SWAP:
			return "Swap"
		ScrambleKind.INVERT:
			return "Invert"
		ScrambleKind.ROTATE:
			return "Rotate"
		ScrambleKind.LAG:
			return "Lag"
		ScrambleKind.BLANK:
			return "Blank"
		_:
			return "None"


## Returns accumulated captured-mouse pixels since last read, then clears the accumulator.
func consume_look_mouse_px() -> Vector2:
	var result: Vector2 = _mouse_px
	_mouse_px = Vector2.ZERO
	return result


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_px += motion.relative
		return
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event.is_action_pressed("ui_cancel") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
