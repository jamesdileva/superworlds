extends Node
## Sprint 04 (M3, Specs §4.2): listens for `EventBus.impact_occurred` and applies the impact
## package by force tier — hitstop (TimeService), camera shake (rig trauma), spark bursts.
## No timescale is touched outside TimeService (AGENTS.md §5.4).
## Sprint 12 (M11): burst emitters are POOLED (preallocated, reused) — building collapse
## dust + combat sparks no longer allocate particles per hit. AudioService adds thud layers.

@export var tuning: CombatTuning = preload("res://data/tuning/combat_tuning.tres")

const TIER_COLORS: Array[Color] = [Color(1.0, 0.85, 0.45), Color(1.0, 0.6, 0.25), Color(1.0, 0.45, 0.3)]
const POOL_SIZE: int = 10
const POOL_MAX: int = 24

var _pool: Array[GPUParticles3D] = []
var _pool_mats: Array[StandardMaterial3D] = []
var _pool_next: int = 0


func _ready() -> void:
	if tuning == null:
		tuning = CombatTuning.new()
	EventBus.impact_occurred.connect(_on_impact)
	for i in POOL_SIZE:
		_pool.append(_make_emitter())


func _on_impact(position: Vector3, force_magnitude: float) -> void:
	var tier: int = 0
	if force_magnitude >= tuning.force_massive_threshold:
		tier = 2
	elif force_magnitude >= tuning.force_heavy_threshold:
		tier = 1
	var hitstop_sec: float = [tuning.hitstop_light_sec, tuning.hitstop_heavy_sec, tuning.hitstop_massive_sec][tier] * GameState.hitstop_scale
	TimeService.request_hitstop(hitstop_sec)
	var shake_amount: float = [tuning.shake_light, tuning.shake_heavy, tuning.shake_massive][tier]
	var player := GameState.get_first_player() as PlayerController
	if player != null and player.rig != null:
		player.rig.add_shake(shake_amount)
	var sparks: int = [tuning.sparks_light, tuning.sparks_heavy, tuning.sparks_massive][tier]
	_burst(position, TIER_COLORS[tier], sparks)


## Pooled burst (public: DestructibleBuilding dust routes here too, Sprint 12).
func spawn_burst(pos: Vector3, color: Color, amount: int) -> void:
	_burst(pos, color, amount)


func _burst(pos: Vector3, color: Color, amount: int) -> void:
	var idx: int = _acquire_emitter()
	if idx < 0:
		return
	var p: GPUParticles3D = _pool[idx]
	_pool_mats[idx].albedo_color = color
	p.amount = amount
	p.global_position = pos
	p.restart()


func _acquire_emitter() -> int:
	for i in _pool.size():
		var try_idx: int = (_pool_next + i) % _pool.size()
		if not _pool[try_idx].emitting:
			_pool_next = (try_idx + 1) % _pool.size()
			return try_idx
	if _pool.size() < POOL_MAX:
		_pool.append(_make_emitter())
		_pool_next = _pool.size()
		return _pool.size() - 1
	_pool_next = (_pool_next + 1) % _pool.size() # all busy: steal round-robin slot
	return _pool_next - 1 if _pool_next > 0 else _pool.size() - 1


func _make_emitter() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 12
	p.lifetime = 0.45
	p.one_shot = true
	p.explosiveness = 0.9
	p.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.15
	pm.direction = Vector3.ZERO
	pm.spread = 180.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 7.0
	pm.gravity = Vector3(0.0, -6.0, 0.0)
	p.process_material = pm
	var sphere := SphereMesh.new()
	sphere.radius = 0.045
	sphere.height = 0.09
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.45)
	sphere.material = mat
	_pool_mats.append(mat)
	p.draw_pass_1 = sphere
	add_child(p)
	return p
