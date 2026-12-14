extends Node3D
## Sprint 07 (M6): look-development stress shot. One corner, three switchable looks (keys 0-3):
## 0 RAW (vanilla), 1 GRADE (env adjustments/fog/ACES), 2 INK (grade + inverted-hull outlines),
## 3 TOON (grade + comic.gdshader bands/halftone/rim). Owner picks the direction (sprint-07 doc);
## the shipped tentative winner is INK (mode 2, default here). F6 = +1000 XP debug for smashing.

const PlayerScene: PackedScene = preload("res://player/player.tscn")
const COMIC_SHADER: Shader = preload("res://assets/shaders/comic.gdshader")

var _player: PlayerController
var _env: Environment
var _hud: Label
var _mode: int = 2
var _meshes: Array[MeshInstance3D] = []
var _orig_colors: Array[Color] = []
var _outlines: Array[MeshInstance3D] = []


func _ready() -> void:
	_build_environment()
	_build_corner()
	_player = PlayerScene.instantiate() as PlayerController
	add_child(_player)
	_player.global_position = Vector3(0.0, 0.3, 12.0)
	_build_hud()
	set_look_mode(2)


func set_look_mode(m: int) -> void:
	_mode = m
	var graded: bool = m >= 1
	_env.adjustment_enabled = graded
	_env.fog_enabled = graded
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES if graded else Environment.TONE_MAPPER_LINEAR
	for outline: MeshInstance3D in _outlines:
		outline.visible = m == 2
	for i in _meshes.size():
		var mi: MeshInstance3D = _meshes[i]
		if m == 3:
			var shader_mat := ShaderMaterial.new()
			shader_mat.shader = COMIC_SHADER
			shader_mat.set_shader_parameter("base_color", _orig_colors[i])
			mi.material_override = shader_mat
		else:
			mi.material_override = null
	if _hud != null:
		var names: Array[String] = ["0 RAW", "1 GRADE (interiors)", "2 INK (city) — OWNER PICK", "3 TOON"]
		_hud.text = "Look mode: %s | Keys 0-3 switch | F6 +1000 XP | Smash the tower, fly, slow-mo (I)" % names[m]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_0:
			set_look_mode(0)
		KEY_1:
			set_look_mode(1)
		KEY_2:
			set_look_mode(2)
		KEY_3:
			set_look_mode(3)
		KEY_F6:
			_player.ability_runner.gain_xp(1000.0)
			print("Stress debug: +1000 XP -> level ", _player.ability_runner.level)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(8.0, 8.0)
	layer.add_child(_hud)


func _build_environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	add_child(sun)
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	_env.sky = sky
	_env.adjustment_brightness = 1.02
	_env.adjustment_contrast = 1.12
	_env.adjustment_saturation = 0.85
	_env.fog_light_color = Color(0.62, 0.66, 0.72)
	_env.fog_depth_begin = 60.0
	_env.fog_depth_end = 220.0
	we.environment = _env
	add_child(we)


func _build_corner() -> void:
	# Ground + street corner
	_tracked_box(Vector3(60.0, 1.0, 60.0), Vector3(0.0, -0.5, -6.0), Color(0.32, 0.32, 0.35))
	_tracked_box(Vector3(60.0, 0.08, 10.0), Vector3(0.0, 0.04, 2.0), Color(0.16, 0.16, 0.18), false)
	# Architecture set the look must survive: varied masses/palette
	_building(Vector3(-8.0, 0.0, -8.0), Vector3(10.0, 16.0, 9.0), Color(0.62, 0.5, 0.42))
	_building(Vector3(9.0, 0.0, -10.0), Vector3(12.0, 9.0, 10.0), Color(0.4, 0.48, 0.58))
	_building(Vector3(-13.0, 0.0, 2.0), Vector3(8.0, 6.0, 10.0), Color(0.7, 0.62, 0.3))
	_building(Vector3(14.0, 0.0, 3.0), Vector3(9.0, 20.0, 9.0), Color(0.5, 0.44, 0.5))
	# Crates + neon sign slab (effect color anchor)
	_tracked_box(Vector3(1.4, 1.4, 1.4), Vector3(-3.0, 0.7, -2.0), Color(0.55, 0.4, 0.25))
	_tracked_box(Vector3(1.4, 1.4, 1.4), Vector3(-3.0, 2.1, -2.0), Color(0.5, 0.38, 0.24), false)
	var sign_mat := StandardMaterial3D.new()
	sign_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sign_mat.albedo_color = Color(1.0, 0.3, 0.75)
	_tracked_box(Vector3(5.0, 1.0, 0.25), Vector3(9.0, 6.5, -5.4), Color(1.0, 0.3, 0.75), false)
	# Destructible tower (real system under the look)
	var tower := DestructibleBuilding.new()
	tower.name = "StressTower"
	tower.def = load("res://data/buildings/test_tower.tres") as BuildingDef
	tower.position = Vector3(16.0, 0.0, -14.0)
	add_child(tower)
	var pool := DebrisPool.new()
	pool.name = "DebrisPool"
	add_child(pool)
	# Figures (enemy silhouettes: capsule + head, thug red / cop blue)
	_figure(Vector3(-4.0, 0.0, -5.0), Color(0.72, 0.36, 0.3))
	_figure(Vector3(3.0, 0.0, -6.0), Color(0.72, 0.36, 0.3))
	_figure(Vector3(6.0, 0.0, -3.0), Color(0.28, 0.38, 0.72))


func _building(pos: Vector3, size: Vector3, color: Color) -> void:
	_tracked_box(size, pos + Vector3(0.0, size.y * 0.5, 0.0), color)
	_tracked_box(Vector3(size.x * 0.94, 0.25, size.z * 0.94), pos + Vector3(0.0, size.y + 0.12, 0.0), color.darkened(0.3), false)


func _figure(pos: Vector3, color: Color) -> void:
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.4
	cap.height = 1.7
	cap.material = _mat(color)
	body.mesh = cap
	body.position = pos + Vector3(0.0, 0.9, 0.0)
	add_child(body)
	_register_mesh(body, color)
	var head := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.5, 0.5, 0.5)
	hb.material = _mat(color.darkened(0.35))
	head.mesh = hb
	head.position = pos + Vector3(0.0, 1.95, 0.0)
	add_child(head)
	_register_mesh(head, color.darkened(0.35))


func _tracked_box(size: Vector3, pos: Vector3, color: Color, collide: bool = true) -> void:
	var body: Node3D = StaticBody3D.new() if collide else Node3D.new()
	body.position = pos
	if collide:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(color)
	mi.mesh = bm
	body.add_child(mi)
	add_child(body)
	_register_mesh(mi, color)
	# Inverted-hull outline sibling (mode 2), scaled about the box center.
	var outline := MeshInstance3D.new()
	outline.mesh = bm
	outline.material_override = _outline_mat()
	outline.scale = Vector3(1.04, 1.02, 1.04)
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outline.visible = false
	mi.add_child(outline)
	_outlines.append(outline)


func _register_mesh(mi: MeshInstance3D, color: Color) -> void:
	_meshes.append(mi)
	_orig_colors.append(color)


func _outline_mat() -> Material:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.05, 0.04, 0.06)
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	return mat


func _mat(color: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m
