class_name DampenerUnit
extends EnemyActor
## Sprint 08 (M7, Specs §6.3): keeps standoff distance and projects a suppression field from
## its carried emitter. Fairness contract (non-negotiable): visible emitter, exposure capped
## at 4 s x strength, then 8 s overheat; destroy the emitter and the field dies permanently.

const FIELD_RANGE_M: float = 9.0
const MAX_SUPPRESS_SEC: float = 4.0
const OVERHEAT_SEC: float = 8.0

var _emitter: DampenerEmitter
var _field_mesh: MeshInstance3D # M7 owner-note fix: visible field dome (was invisible)
var _field_mat: StandardMaterial3D
var _field_state: int = -1 # 0 faint, 1 suppressing, 2 overheated, 3 hidden
var _exposure_t: float = 0.0
var _overheat_t: float = 0.0
var _suppressing: bool = false
var _emitter_gone: bool = false


## Effectiveness shrinks 3% per player level, floor 40% (Specs §6.3).
static func strength_for_level(player_level: int) -> float:
	return clampf(1.0 - float(maxi(player_level - 1, 0)) * 0.03, 0.4, 1.0)


static func suppression_cap_sec(strength: float) -> float:
	return MAX_SUPPRESS_SEC * strength


func _ready() -> void:
	super()
	_emitter = DampenerEmitter.new()
	_emitter.name = "Emitter"
	_emitter.position = Vector3(0.0, 1.9, 0.5) # back pack (mesh pivot faces -Z)
	_mesh_pivot.add_child(_emitter)
	_emitter.destroyed.connect(_on_emitter_destroyed)
	_build_field_visual()


## Translucent dome telegraphing the field (owner note: field was invisible).
## Faint cyan when live, brighter while suppressing, red-dim on overheat, gone when destroyed.
func _build_field_visual() -> void:
	_field_mat = StandardMaterial3D.new()
	_field_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_field_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_field_mat.cull_mode = BaseMaterial3D.CULL_DISABLED # visible from inside the dome too
	_field_mat.albedo_color = Color(0.35, 0.95, 1.0, 0.06)
	_field_mesh = MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = FIELD_RANGE_M
	dome.height = FIELD_RANGE_M * 2.0
	dome.radial_segments = 24
	dome.rings = 12
	dome.material = _field_mat
	_field_mesh.mesh = dome
	_field_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_emitter.add_child(_field_mesh)


func _refresh_field_visual() -> void:
	if _field_mesh == null:
		return
	var state: int = 3
	if is_emitter_alive():
		state = 2 if _overheat_t > 0.0 else (1 if _suppressing else 0)
	if state == _field_state:
		return
	_field_state = state
	match state:
		0:
			_field_mesh.visible = true
			_field_mat.albedo_color = Color(0.35, 0.95, 1.0, 0.06)
		1:
			_field_mesh.visible = true
			_field_mat.albedo_color = Color(0.35, 0.95, 1.0, 0.16)
		2:
			_field_mesh.visible = true
			_field_mat.albedo_color = Color(1.0, 0.35, 0.25, 0.07)
		_:
			_field_mesh.visible = false


func is_emitter_alive() -> bool:
	return _emitter != null and not _emitter_gone and not _emitter.is_destroyed_emitter()


func is_overheated() -> bool:
	return _overheat_t > 0.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_update_field(delta)


func _update_attack(delta: float) -> void:
	# No shots: hold standoff, face the player, shove if crowded. The FIELD is the weapon.
	if _target == null:
		_set_state(State.IDLE)
		return
	_apply_gravity(delta)
	_face_toward(delta, _target_pos())
	_steer(delta, _separation(delta), 20.0)
	move_and_slide()
	if _dist_to_target() > def.attack_range * 2.0:
		_set_state(State.CHASE)
		return
	if _attack_cd <= 0.0 and _dist_to_target() <= def.attack_range:
		_melee_strike()
		_attack_cd = def.attack_cooldown


func _update_field(delta: float) -> void:
	if _state == State.DEAD or not is_emitter_alive():
		_release_suppression()
		_refresh_field_visual()
		return
	_overheat_t = maxf(_overheat_t - delta, 0.0)
	_emitter.set_overheated(_overheat_t > 0.0)
	if _target == null:
		_release_suppression()
		_refresh_field_visual()
		return
	var in_field: bool = _emitter.global_position.distance_to(_target.global_position) < FIELD_RANGE_M
	if in_field and _overheat_t <= 0.0:
		_exposure_t += delta
		var lvl: int = _target.ability_runner.level if _target.ability_runner != null else 1
		var strength: float = strength_for_level(lvl)
		_target.set_suppression(true, strength)
		_suppressing = true
		if _exposure_t >= suppression_cap_sec(strength):
			_overheat_t = OVERHEAT_SEC
			_exposure_t = 0.0
			_release_suppression()
			_burst_steam(_emitter.global_position)
	else:
		_exposure_t = maxf(_exposure_t - delta * 2.0, 0.0)
		if _suppressing:
			_release_suppression()
	_refresh_field_visual()


func _release_suppression() -> void:
	if _suppressing and _target != null:
		_target.set_suppression(false, 1.0)
	_suppressing = false


func _on_emitter_destroyed(_emitter_ref: DampenerEmitter) -> void:
	_emitter_gone = true
	_release_suppression()
	_burst_steam(global_position + Vector3.UP * 1.9)
	print("Dampener emitter destroyed — field down, unit fleeing")
	_set_state(State.FLEE)


func _burst_steam(pos: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 35.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 4.0
	pm.gravity = Vector3(0.0, 2.0, 0.0)
	p.process_material = pm
	var sphere := SphereMesh.new()
	sphere.radius = 0.09
	sphere.height = 0.18
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.85, 0.88, 0.7)
	sphere.material = mat
	p.draw_pass_1 = sphere
	p.position = pos
	get_tree().root.add_child(p)
	p.emitting = true
	var timer: SceneTreeTimer = get_tree().create_timer(1.2, true, false, true)
	timer.timeout.connect(p.queue_free)
