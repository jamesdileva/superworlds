extends Node3D
## Sprint 03 (M2, Specs §3): ability test range. Static dummy row + patrol dummies (layer 4),
## a spinning arm (slow-mo animation proxy), ambient particles, player spawn, and a HUD with
## energy/level/cooldowns + the M2 power-wheel stub (hold Tab/LB, aim with move stick, release).
## F6 = debug +1000 XP so unlock-gated abilities (laser L5, clap L10) are testable immediately.

const PlayerScene: PackedScene = preload("res://player/player.tscn")
const DummyScript: GDScript = preload("res://tools/test_scenes/training_dummy.gd")

var _player: PlayerController
var _hud: Label
var _deny_label: Label
var _deny_t: float = 0.0
var _wheel_labels: Array[Label] = []


func _ready() -> void:
	_build_environment()
	_build_range()
	_spawn_player()
	PerfOverlay.attach_to(self) # Sprint 12: overlay everywhere (toggle in perf_overlay.gd)
	_build_hud()
	_player.ability_runner.level_changed.connect(_on_level_changed)
	_player.ability_runner.cast_denied.connect(_on_cast_denied)
	TimeService.slowmo_changed.connect(_on_slowmo_changed)


func _process(delta: float) -> void:
	if _deny_t > 0.0:
		_deny_t -= delta
		if _deny_label != null:
			_deny_label.visible = _deny_t > 0.0
	if _player == null or _hud == null:
		return
	var r: AbilityRunner = _player.ability_runner
	_hud.text = "Level %d | XP %.0f/%.0f | Energy %.0f/100 | CD punch %.1f slam %.1f laser %.1f clap %.1f slowmo %.1f | Slow-mo: %s" % [
		r.level, r.xp, r.xp_needed(r.level), r.energy,
		r.cooldown_remaining(&"punch"), r.cooldown_remaining(&"slam"), r.cooldown_remaining(&"laser"),
		r.cooldown_remaining(&"clap"), r.cooldown_remaining(&"slowmo"),
		"ON %.2fx" % TimeService.world_scale() if TimeService.is_active() else "off",
	]
	for i in _wheel_labels.size():
		var label: Label = _wheel_labels[i]
		label.visible = r.wheel_showing
		if label.visible:
			label.modulate = Color(1.0, 0.9, 0.3) if r.wheel_quadrant == i else Color.WHITE


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F6:
		_player.ability_runner.gain_xp(1000.0)
		print("Arena debug: +1000 XP -> level ", _player.ability_runner.level)


func _on_cast_denied(def: AbilityDef, reason: StringName) -> void:
	var display: String = def.display_name if def != null else "Ability"
	var text: String = display + " unavailable"
	match reason:
		&"locked":
			text = "%s locked (needs Lv%d)" % [display, def.unlock_level]
		&"energy":
			text = display + ": not enough energy"
		&"cooldown":
			text = display + ": on cooldown"
		&"suppressed":
			text = display + ": SUPPRESSED — break the dampener field!"
	if _deny_label != null:
		_deny_label.text = text
		_deny_label.visible = true
	_deny_t = 2.0


func _on_level_changed(new_level: int) -> void:
	print("LEVEL UP -> ", new_level)


func _on_slowmo_changed(active: bool, scale: float) -> void:
	print("Slow-mo ", "ON scale=" + str(scale) if active else "OFF")


func _on_dummy_died(dummy: TrainingDummy) -> void:
	_player.ability_runner.gain_xp(dummy.xp_reward)
	print("Dummy down: +", dummy.xp_reward, " XP (level ", _player.ability_runner.level, ")")


func _spawn_player() -> void:
	_player = PlayerScene.instantiate() as PlayerController
	add_child(_player)
	_player.global_position = Vector3(0.0, 0.3, 4.0)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(8.0, 8.0)
	layer.add_child(_hud)
	var help := Label.new()
	help.position = Vector2(8.0, 38.0)
	help.text = "J/X punch | K/Y slam | L/RT laser | U/D-up clap | I/D-right slow-mo | Hold Tab/LB + stick dir, release = wheel cast (Up punch, Right slam, Down clap, Left laser)\nF6 debug +1000 XP | F camera | WASD move, Space jump/hold-fly, Shift sprint"
	layer.add_child(help)
	_deny_label = Label.new()
	_deny_label.position = Vector2(8.0, 84.0)
	_deny_label.modulate = Color(1.0, 0.45, 0.4)
	_deny_label.visible = false
	_deny_label.add_theme_font_size_override("font_size", 20)
	layer.add_child(_deny_label)

	var center: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var texts: Array[String] = ["PUNCH", "SLAM", "CLAP", "LASER"]
	var offsets: Array[Vector2] = [Vector2(-34, -120), Vector2(100, -12), Vector2(-24, 90), Vector2(-170, -12)]
	for i in 4:
		var label := Label.new()
		label.text = texts[i]
		label.position = center + offsets[i]
		label.visible = false
		label.add_theme_font_size_override("font_size", 28)
		layer.add_child(label)
		_wheel_labels.append(label)


func _build_environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	we.environment = env
	add_child(we)


func _build_range() -> void:
	var ground_mat: Material = _mat(Color(0.3, 0.31, 0.35))
	var wall_mat: Material = _mat(Color(0.42, 0.4, 0.38))
	_box(Vector3(40.0, 1.0, 40.0), Vector3(0.0, -0.5, -6.0), ground_mat)
	_box(Vector3(30.0, 8.0, 1.0), Vector3(0.0, 4.0, -17.0), wall_mat) # backstop for laser/flight
	# Static dummy row (60 XP each)
	var row_colors: Array[Color] = [Color(0.75, 0.3, 0.25), Color(0.3, 0.55, 0.8), Color(0.35, 0.7, 0.4), Color(0.8, 0.65, 0.25), Color(0.6, 0.4, 0.75)]
	for i in 5:
		_make_dummy(Vector3(-4.0 + float(i) * 2.0, 0.0, -7.0), row_colors[i], false)
	# Patrol dummies (slow-mo proxies)
	_make_dummy(Vector3(-3.0, 0.0, -12.0), Color(0.85, 0.85, 0.85), true)
	_make_dummy(Vector3(3.0, 0.0, -13.5), Color(0.5, 0.85, 0.8), true)
	_build_spinner()
	_build_ambient_particles()


func _build_spinner() -> void:
	var spinner := Node3D.new()
	spinner.name = "Spinner"
	spinner.position = Vector3(4.5, 1.4, -10.0)
	add_child(spinner)
	var post := MeshInstance3D.new()
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.12
	post_mesh.bottom_radius = 0.12
	post_mesh.height = 1.4
	post.mesh = post_mesh
	post.position = Vector3(0.0, -0.7, 0.0)
	spinner.add_child(post)
	var arm := MeshInstance3D.new()
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(2.4, 0.22, 0.22)
	arm_mesh.material = _mat(Color(0.9, 0.6, 0.2))
	arm.mesh = arm_mesh
	arm.position = Vector3(1.2, 0.0, 0.0)
	spinner.add_child(arm)

	var anim := Animation.new()
	anim.length = 1.0
	anim.loop_mode = Animation.LOOP_LINEAR
	var track: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track, "Spinner:rotation")
	anim.track_insert_key(track, 0.0, Vector3.ZERO)
	anim.track_insert_key(track, 1.0, Vector3(0.0, TAU, 0.0))
	var lib := AnimationLibrary.new()
	lib.add_animation("spin", anim)
	var player := AnimationPlayer.new()
	player.add_animation_library("", lib)
	player.autoplay = "spin"
	add_child(player)


func _build_ambient_particles() -> void:
	var p := GPUParticles3D.new()
	p.amount = 20
	p.lifetime = 2.5
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 3.0
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.8
	pm.gravity = Vector3.ZERO
	p.process_material = pm
	var sphere := SphereMesh.new()
	sphere.radius = 0.04
	sphere.height = 0.08
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.8, 0.8, 0.85)
	sphere.material = mat
	p.draw_pass_1 = sphere
	p.position = Vector3(0.0, 0.4, -9.0)
	add_child(p)


func _make_dummy(pos: Vector3, color: Color, patrol: bool) -> TrainingDummy:
	var body := CharacterBody3D.new()
	body.set_script(DummyScript)
	body.collision_layer = 4
	body.collision_mask = 1
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.7
	col.shape = capsule
	col.position = Vector3(0.0, 0.9, 0.0)
	body.add_child(col)
	var pivot := Node3D.new()
	pivot.name = "MeshPivot"
	body.add_child(pivot)
	var mi := MeshInstance3D.new()
	mi.name = "BodyMesh"
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.4
	mesh.height = 1.7
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = Vector3(0.0, 0.9, 0.0)
	pivot.add_child(mi)
	var head := MeshInstance3D.new()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.5, 0.5, 0.5)
	head_mesh.material = _mat(color.darkened(0.35))
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.85, 0.0)
	pivot.add_child(head)
	body.set("patrol", patrol)
	body.position = pos
	add_child(body)
	var dummy := body as TrainingDummy
	dummy.died.connect(_on_dummy_died)
	return dummy


func _box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh_inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mesh_inst.mesh = mesh
	body.add_child(mesh_inst)
	add_child(body)


func _mat(color: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m
