class_name AbilityRunner
extends Node
## Sprint 03 (M2, Specs §3): executes AbilityDef data for the player — energy, cooldowns,
## level/XP stub, unlock gating, and effect execution (melee arc, ground slam, laser beam,
## area blast, time slow-mo). New abilities are new `.tres` files + hero list entries; only new
## EffectDef.Kind values need code here. World effects are skipped when there is no owner body
## (unit tests exercise bookkeeping only). Impact package polish (hitstop/shake) is M3.

signal ability_cast(def: AbilityDef)
signal level_changed(new_level: int)
## Sprint 04 owner-note fix: failed casts are no longer silent. Reasons: locked / energy / cooldown / missing.
signal cast_denied(def: AbilityDef, reason: StringName)

const TARGET_LAYER: int = 4 # training dummies / enemies live on physics layer 3 (value 4)

@export var hero_def: HeroDef

var level: int = 1
var xp: float = 0.0
var energy: float = 100.0
var wheel_showing: bool = false
var wheel_quadrant: int = -1 # 0 up, 1 right, 2 down, 3 left (by move stick while wheel held)

var _owner_body: PlayerController
var _cooldowns: Dictionary = {} # StringName -> seconds remaining
var _combat_timer: float = 0.0
var _fx: Array[Dictionary] = [] # {"node": Node3D, "ttl": float, "max_ttl": float, "kind": String, "radius": float}


func _ready() -> void:
	_owner_body = get_parent() as PlayerController
	if hero_def != null:
		energy = hero_def.max_energy


func _physics_process(delta: float) -> void:
	# Cooldowns/regen run on player time (compensated during slow-mo); tests call tick directly.
	var eff: float = delta * TimeService.get_player_compensation()
	tick_cooldowns(eff)
	_combat_timer = maxf(_combat_timer - eff, 0.0)
	if hero_def != null:
		var rate: float = hero_def.energy_regen_in_combat if _combat_timer > 0.0 else hero_def.energy_regen_out_of_combat
		energy = minf(energy + rate * eff, hero_def.max_energy)
	if _owner_body == null or _owner_body.intent == null:
		return
	var intent: PlayerIntent = _owner_body.intent
	if intent.punch_pressed:
		try_cast_by_id(&"punch")
	if intent.slam_pressed:
		try_cast_by_id(&"slam")
	if intent.laser_pressed:
		try_cast_by_id(&"laser")
	if intent.clap_pressed:
		try_cast_by_id(&"clap")
	if intent.slowmo_pressed:
		try_cast_by_id(&"slowmo")
	# Power wheel (M2 stub, owner-note fix): aim by right-stick quadrant when present (pad),
	# else move-stick quadrant (KBM); player is rooted while held (PlayerController.get_wish_direction).
	if intent.wheel_held:
		wheel_showing = true
		var aim_stick: Vector2 = intent.look_stick if intent.look_stick.length() > 0.3 else intent.move_vector
		wheel_quadrant = quadrant_of(aim_stick)
	elif wheel_showing:
		wheel_showing = false
		cast_by_quadrant(wheel_quadrant)
		wheel_quadrant = -1


## Advance all cooldown timers by `delta` seconds (player time).
func tick_cooldowns(delta: float) -> void:
	var finished: Array = []
	for id in _cooldowns.keys():
		_cooldowns[id] = float(_cooldowns[id]) - delta
		if float(_cooldowns[id]) <= 0.0:
			finished.append(id)
	for id in finished:
		_cooldowns.erase(id)


func cooldown_remaining(id: StringName) -> float:
	return float(_cooldowns.get(id, 0.0))


func get_def(id: StringName) -> AbilityDef:
	if hero_def == null:
		return null
	for def: AbilityDef in hero_def.abilities:
		if def.id == id:
			return def
	return null


## Cast gate: unlock level, energy, cooldown. Effects run only with an owner body present.
## Failures emit `cast_denied` so HUDs can say WHY (owner note: silent locks read as broken keys).
func try_cast(def: AbilityDef) -> bool:
	if def == null or hero_def == null:
		cast_denied.emit(def, &"missing")
		return false
	if _owner_body != null and _owner_body.is_suppressed():
		cast_denied.emit(def, &"suppressed") # M7 dampener field kills powers (flight engage too, in AirborneState)
		return false
	if level < def.unlock_level:
		cast_denied.emit(def, &"locked")
		return false
	if energy < def.cost_energy:
		cast_denied.emit(def, &"energy")
		return false
	if cooldown_remaining(def.id) > 0.0:
		cast_denied.emit(def, &"cooldown")
		return false
	energy -= def.cost_energy
	if def.cooldown > 0.0:
		_cooldowns[def.id] = def.cooldown
	for fx: EffectDef in def.effects:
		_execute(fx)
	ability_cast.emit(def)
	return true


func try_cast_by_id(id: StringName) -> bool:
	return try_cast(get_def(id))


## Damage after level growth (M2 linear model; pure function, unit-tested).
func damage_for_level(fx: EffectDef, lvl: int) -> float:
	return fx.damage * (1.0 + float(lvl - 1) * fx.damage_per_level)


func gain_xp(amount: float) -> void:
	if hero_def == null:
		return
	xp += amount
	while xp >= xp_needed(level):
		xp -= xp_needed(level)
		level += 1
		level_changed.emit(level)


func xp_needed(for_level: int) -> float:
	return hero_def.xp_per_level_base * float(for_level) if hero_def != null else 100.0


func quadrant_of(v: Vector2) -> int:
	if v.length() < 0.3:
		return -1
	if absf(v.y) >= absf(v.x):
		return 0 if v.y < 0.0 else 2
	return 1 if v.x > 0.0 else 3


## Wheel release mapping (matches arena HUD labels): Up punch, Right slam, Down clap, Left laser.
func cast_by_quadrant(quadrant: int) -> bool:
	match quadrant:
		0:
			return try_cast_by_id(&"punch")
		1:
			return try_cast_by_id(&"slam")
		2:
			return try_cast_by_id(&"clap")
		3:
			return try_cast_by_id(&"laser")
		_:
			return false


# --- Effect execution (world side; owner body required) ---

func _execute(fx: EffectDef) -> void:
	if _owner_body == null:
		return
	match fx.kind:
		EffectDef.Kind.MELEE_ARC:
			_combat_timer = 2.0
			var facing: Vector3 = _owner_body.facing_direction()
			var center: Vector3 = _owner_body.global_position + Vector3.UP * 1.2 + facing * fx.range_m * 0.6
			_damage_sphere(center, fx.radius, damage_for_level(fx, level), facing + Vector3.UP * 0.3, fx.force, false, DamageEvent.Type.IMPACT, &"melee")
			_owner_body.velocity += facing * 5.0 # lunge
			_burst(center, Color(1.0, 0.8, 0.4), 10)
		EffectDef.Kind.GROUND_SLAM:
			_combat_timer = 2.0
			var slam_center: Vector3 = _owner_body.global_position + Vector3.UP * 0.5
			_damage_sphere(slam_center, fx.radius, damage_for_level(fx, level), Vector3.UP, fx.force, true, DamageEvent.Type.IMPACT, &"slam")
			_spawn_ring(_owner_body.global_position + Vector3.UP * 0.15, fx.radius, Color(0.9, 0.7, 0.4))
			_burst(slam_center, Color(0.7, 0.6, 0.45), 22)
		EffectDef.Kind.LASER_BEAM:
			_combat_timer = 2.0
			var from: Vector3 = _owner_body.global_position + Vector3.UP * 1.5
			var dir: Vector3 = _owner_body.rig.get_look_direction()
			var to: Vector3 = from + dir * fx.range_m
			var params := PhysicsRayQueryParameters3D.create(from, to, 1)
			params.exclude = [_owner_body.get_rid()]
			var hit_result: Dictionary = _owner_body.get_world_3d().direct_space_state.intersect_ray(params)
			if not hit_result.is_empty():
				to = hit_result["position"] as Vector3
			_spawn_beam(from, to)
			_damage_sphere(to, fx.radius, damage_for_level(fx, level), dir, fx.force, false, DamageEvent.Type.ENERGY, &"laser")
			_burst(to, Color(1.0, 0.35, 0.2), 12)
		EffectDef.Kind.AREA_BLAST:
			_combat_timer = 2.0
			if fx.range_m > 0.01:
				# Forward-projected clap (owner note): blast sphere detonates ahead of the player,
				# force pushes targets away from the player — a wave, not a personal slam radius.
				var facing: Vector3 = _owner_body.facing_direction()
				var blast_center: Vector3 = _owner_body.global_position + Vector3.UP * 1.2 + facing * fx.range_m
				_damage_sphere(blast_center, fx.radius, damage_for_level(fx, level), facing + Vector3.UP * 0.2, fx.force, false, DamageEvent.Type.SONIC, &"clap")
				_spawn_ring(Vector3(blast_center.x, _owner_body.global_position.y + 0.15, blast_center.z), fx.radius, Color(0.7, 0.85, 1.0))
				_burst(blast_center, Color(0.8, 0.9, 1.0), 18)
			else:
				var blast_center2: Vector3 = _owner_body.global_position + Vector3.UP * 1.2
				_damage_sphere(blast_center2, fx.radius, damage_for_level(fx, level), Vector3.UP, fx.force, true, DamageEvent.Type.SONIC, &"clap")
				_spawn_ring(_owner_body.global_position + Vector3.UP * 0.2, fx.radius, Color(0.7, 0.85, 1.0))
				_burst(blast_center2, Color(0.8, 0.9, 1.0), 18)
		EffectDef.Kind.TIME_SLOWMO:
			var duration: float = fx.duration * (1.0 + float(level - 1) * fx.damage_per_level)
			TimeService.request_slowmo(fx.world_scale, duration)


func _damage_sphere(center: Vector3, radius: float, amount: float, base_dir: Vector3, force: float, radial: bool, dmg_type: int = DamageEvent.Type.IMPACT, tag: StringName = &"ability") -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = sphere
	params.transform = Transform3D(Basis.IDENTITY, center)
	params.collision_mask = TARGET_LAYER
	params.collide_with_bodies = true
	var hits: Array[Dictionary] = _owner_body.get_world_3d().direct_space_state.intersect_shape(params, 32)
	for hit: Dictionary in hits:
		var collider: Object = hit["collider"] as Object
		if collider == null:
			continue
		var body_pos: Vector3 = (collider as Node3D).global_position
		var dir: Vector3 = base_dir
		if radial:
			var flat: Vector3 = body_pos - center
			flat.y = 0.0
			dir = (flat.normalized() if flat.length() > 0.01 else _owner_body.facing_direction()) + Vector3.UP * 0.35
		var dir_norm: Vector3 = dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD
		# M3 contract: DamageEvent -> apply_damage_event; legacy take_damage kept as fallback.
		if collider.has_method("apply_damage_event"):
			var event := DamageEvent.new(_owner_body, collider as Node, amount, dmg_type, dir_norm * force, [tag], center, true)
			collider.call("apply_damage_event", event)
		elif collider.has_method("take_damage"):
			collider.call("take_damage", amount, dir_norm, force)
		else:
			continue
		_combat_timer = 3.0


# --- Cheap VFX (M2 basics; owned lifetimes, M3 impact package supersedes feel) ---

## FX live under the scene root (world space), never under the moving player body.
func _fx_root() -> Node:
	if _owner_body != null and _owner_body.get_parent() != null:
		return _owner_body.get_parent()
	return get_parent()

func _process(delta: float) -> void:
	for i in range(_fx.size() - 1, -1, -1):
		var entry: Dictionary = _fx[i]
		entry["ttl"] = float(entry["ttl"]) - delta
		var node: Node3D = entry["node"] as Node3D
		var frac: float = clampf(float(entry["ttl"]) / maxf(float(entry["max_ttl"]), 0.001), 0.0, 1.0)
		if node != null and is_instance_valid(node):
			if String(entry["kind"]) == "ring":
				var s: float = float(entry["radius"]) * (1.0 - frac * 0.7)
				node.scale = Vector3(s, 1.0, s)
				_set_node_alpha(node, frac)
			elif String(entry["kind"]) == "beam":
				_set_node_alpha(node, frac)
		if float(entry["ttl"]) <= 0.0:
			if node != null and is_instance_valid(node):
				node.queue_free()
			_fx.remove_at(i)


func _set_node_alpha(node: Node3D, alpha: float) -> void:
	var mi := node as MeshInstance3D
	if mi == null:
		return
	var mat := mi.material_override as StandardMaterial3D
	if mat != null:
		var c: Color = mat.albedo_color
		c.a = alpha
		mat.albedo_color = c


func _fx_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	return mat


func _spawn_ring(pos: Vector3, radius: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	torus.material = _fx_material(color)
	mi.mesh = torus
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_root().add_child(mi)
	_fx.append({"node": mi, "ttl": 0.35, "max_ttl": 0.35, "kind": "ring", "radius": radius})


func _spawn_beam(from: Vector3, to: Vector3) -> void:
	var length: float = from.distance_to(to)
	if length < 0.05:
		return
	var pivot := Node3D.new()
	_fx_root().add_child(pivot) # must enter tree before global_position/look_at (owner report: "!is_inside_tree" error)
	pivot.global_position = from
	pivot.look_at(to, Vector3.UP)
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.06
	cyl.bottom_radius = 0.06
	cyl.height = length
	cyl.material = _fx_material(Color(1.0, 0.45, 0.25, 1.0))
	mi.mesh = cyl
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0) # cylinder Y axis onto pivot -Z
	mi.position = Vector3(0.0, 0.0, -length * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mi)
	_fx.append({"node": pivot, "ttl": 0.18, "max_ttl": 0.18, "kind": "beam", "radius": 0.0})


func _burst(pos: Vector3, color: Color, amount: int) -> void:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.5
	p.one_shot = true
	p.explosiveness = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25
	pm.direction = Vector3.ZERO
	pm.spread = 180.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 8.0
	pm.gravity = Vector3(0.0, -5.0, 0.0)
	p.process_material = pm
	var sphere := SphereMesh.new()
	sphere.radius = 0.05
	sphere.height = 0.1
	sphere.material = _fx_material(color)
	p.draw_pass_1 = sphere
	p.position = pos
	_fx_root().add_child(p)
	p.emitting = true
	_fx.append({"node": p, "ttl": 0.9, "max_ttl": 0.9, "kind": "burst", "radius": 0.0})
