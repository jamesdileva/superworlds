extends Node
## Sprint 04 (M3, Specs §4.2): listens for `EventBus.impact_occurred` and applies the impact
## package by force tier — hitstop (TimeService), camera shake (rig trauma), spark bursts.
## Sound layers + screen distortion are deliberately deferred (audio assets M6, look dev M6);
## no timescale is touched outside TimeService (AGENTS.md §5.4).

@export var tuning: CombatTuning = preload("res://data/tuning/combat_tuning.tres")

const TIER_COLORS: Array[Color] = [Color(1.0, 0.85, 0.45), Color(1.0, 0.6, 0.25), Color(1.0, 0.45, 0.3)]


func _ready() -> void:
	if tuning == null:
		tuning = CombatTuning.new()
	EventBus.impact_occurred.connect(_on_impact)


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


func _burst(pos: Vector3, color: Color, amount: int) -> void:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.45
	p.one_shot = true
	p.explosiveness = 0.9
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
	mat.albedo_color = color
	sphere.material = mat
	p.draw_pass_1 = sphere
	p.position = pos
	get_tree().root.add_child(p)
	p.emitting = true
	var timer: SceneTreeTimer = get_tree().create_timer(0.9, true, false, true)
	timer.timeout.connect(p.queue_free)
