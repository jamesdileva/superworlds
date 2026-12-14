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
var _speed_lines: GPUParticles3D # M6 flight speed streaks (emitting past cruise ratio)
var _env_cache: Environment
var _grade_saved: bool = false # M6 slow-mo grade: saved scene adjustments while slow-mo active
var _saved_brightness: float = 1.0
var _saved_contrast: float = 1.0
var _saved_saturation: float = 1.0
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
	_build_speed_lines()
	TimeService.slowmo_changed.connect(_on_slowmo_changed)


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
	if _speed_lines != null:
		_speed_lines.emitting = ratio > 0.65 and not first_person
	_update_shake(delta)


## Add impact trauma (0..1+): shake amplitude is trauma^2, decays ~1.8/s (M3 impact package).
## Scaled by GameState.shake_scale (M9 accessibility).
func add_shake(amount: float) -> void:
	_trauma = clampf(_trauma + amount * GameState.shake_scale, 0.0, 1.0)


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


## M6 flight speed lines: world-space streak particles streaming past the camera at cruise.
func _build_speed_lines() -> void:
	_speed_lines = GPUParticles3D.new()
	_speed_lines.amount = 40
	_speed_lines.lifetime = 0.35
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 2.0
	pm.direction = Vector3(0.0, 0.0, 1.0) # backward past the camera (local -Z is forward)
	pm.spread = 8.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 22.0
	pm.gravity = Vector3.ZERO
	_speed_lines.process_material = pm
	var streak := BoxMesh.new()
	streak.size = Vector3(0.015, 0.015, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.5)
	streak.material = mat
	_speed_lines.draw_pass_1 = streak
	_speed_lines.emitting = false
	_cam_3p.add_child(_speed_lines)


## M6 slow-mo look: desaturate + slight contrast while TimeService slow-mo runs (restores after).
func _on_slowmo_changed(active: bool, _scale: float) -> void:
	var env: Environment = _find_environment()
	if env == null:
		return
	if active:
		if not _grade_saved:
			_saved_brightness = env.adjustment_brightness
			_saved_contrast = env.adjustment_contrast
			_saved_saturation = env.adjustment_saturation
			_grade_saved = true
		env.adjustment_enabled = true
		env.adjustment_saturation = 0.45
		env.adjustment_brightness = 1.05
		env.adjustment_contrast = 1.18
	elif _grade_saved:
		env.adjustment_brightness = _saved_brightness
		env.adjustment_contrast = _saved_contrast
		env.adjustment_saturation = _saved_saturation
		_grade_saved = false


func _find_environment() -> Environment:
	if _env_cache != null:
		return _env_cache
	for found: Node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var we := found as WorldEnvironment
		if we != null and we.environment != null:
			_env_cache = we.environment
			return _env_cache
	return null
