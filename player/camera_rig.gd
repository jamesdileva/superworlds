class_name CameraRig
extends Node3D
## Sprint 02 (M1, Specs §2.2): third-person SpringArm camera with collision, speed-based
## pullback + FOV, mouse/right-stick look, and a first-person flight toggle (same movement,
## different camera — meshes hide in FP via PlayerController.set_first_person_visual).
## Yaw lives on this rig, pitch on PitchPivot; the rig is a child of the (non-rotating) body,
## so local yaw == world yaw and ground wish directions stay camera-relative.

@export var tuning: MovementTuning

var first_person: bool = false

var _target: PlayerController
var _yaw: float = 0.0
var _pitch: float = 0.0
var _trauma: float = 0.0 # M3 impact shake (trauma^2 noise offsets, decays over time)
var _shake_time: float = 0.0
var _noise: FastNoiseLite = FastNoiseLite.new()

@onready var _pitch_pivot: Node3D = $PitchPivot
@onready var _spring: SpringArm3D = $PitchPivot/SpringArm3D
@onready var _cam_3p: Camera3D = $PitchPivot/SpringArm3D/ThirdPersonCamera
@onready var _cam_1p: Camera3D = $PitchPivot/FirstPersonCamera


func _ready() -> void:
	if tuning == null:
		tuning = MovementTuning.new()
	_target = get_parent() as PlayerController
	if _target != null:
		_yaw = _target.global_rotation.y
	_pitch = deg_to_rad(-12.0)
	_apply_angles()
	_cam_3p.current = true


func _process(delta: float) -> void:
	if _target == null or _target.intent == null:
		return
	var intent: PlayerIntent = _target.intent
	var px: Vector2 = intent.consume_look_mouse_px()
	# M2: stick-look runs on player time so it doesn't crawl during slow-motion (mouse px is delta-free).
	var stick_rate: float = tuning.stick_look_speed_rad * delta * TimeService.get_player_compensation()

	_yaw -= px.x * tuning.mouse_sensitivity + intent.look_stick.x * stick_rate
	_pitch -= px.y * tuning.mouse_sensitivity + intent.look_stick.y * stick_rate
	_pitch = clampf(_pitch, deg_to_rad(tuning.pitch_min_deg), deg_to_rad(tuning.pitch_max_deg))
	_apply_angles()

	global_position = _target.global_position + Vector3.UP * 1.62

	var speed: float = _target.velocity.length() if _target.state == PlayerController.State.FLYING else Vector2(_target.velocity.x, _target.velocity.z).length()
	var ratio: float = clampf(speed / tuning.cruise_speed, 0.0, 1.0)
	_spring.spring_length = lerpf(tuning.camera_distance, tuning.camera_distance_cruise, ratio)
	_cam_3p.fov = tuning.flight_fov(ratio)
	_update_shake(delta)


## Add impact trauma (0..1+): shake amplitude is trauma^2, decays ~1.8/s (M3 impact package).
func add_shake(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _update_shake(delta: float) -> void:
	if _trauma <= 0.001:
		_cam_3p.h_offset = 0.0
		_cam_3p.v_offset = 0.0
		_cam_1p.h_offset = 0.0
		_cam_1p.v_offset = 0.0
		return
	_shake_time += delta * 30.0
	var s: float = _trauma * _trauma
	var h: float = _noise.get_noise_1d(_shake_time * 1.7) * 0.35 * s
	var v: float = _noise.get_noise_1d(_shake_time * 1.3 + 100.0) * 0.35 * s
	_cam_3p.h_offset = h
	_cam_3p.v_offset = v
	_cam_1p.h_offset = h
	_cam_1p.v_offset = v
	_trauma = maxf(_trauma - delta * 1.8, 0.0)


func set_first_person(on: bool) -> void:
	first_person = on
	_spring.visible = not on
	_cam_3p.current = not on
	_cam_1p.current = on
	if _target != null:
		_target.set_first_person_visual(on)


## Full camera look direction including pitch (flight steering reads this).
func get_look_direction() -> Vector3:
	var d: Vector3 = -_pitch_pivot.global_transform.basis.z
	if d.length() > 0.001:
		return d.normalized()
	return Vector3.FORWARD


func _apply_angles() -> void:
	rotation.y = _yaw
	_pitch_pivot.rotation.x = _pitch
