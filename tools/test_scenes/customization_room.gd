extends Node3D
## Sprint 11 (M10, Specs §10): broken-mirror customization room. Keys (component):
## B body, G face, H hair style, J hair color, C costume, P pronouns, M mask, N cape.
## Type a name in the box + Enter. F8 save appearance, F9 load appearance.

const PlayerScene: PackedScene = preload("res://player/player.tscn")

var _player: PlayerController
var _hud: Label
var _name_edit: LineEdit


func _ready() -> void:
	_build_environment()
	_build_room()
	_player = PlayerScene.instantiate() as PlayerController
	add_child(_player)
	_player.global_position = Vector3(0.0, 0.3, 1.5)
	_player.customization.input_enabled = true
	_player.customization.changed.connect(_refresh_hud)
	_build_hud()
	_refresh_hud()


func _refresh_hud() -> void:
	if _hud != null and _player != null and _player.customization != null:
		_hud.text = _player.customization.get_summary_text()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_F8:
			print("Appearance save -> ", _player.customization.save_to_file())
		KEY_F9:
			print("Appearance load -> ", _player.customization.load_from_file())


func _on_name_submitted(text: String) -> void:
	_player.customization.set_character_name(text)
	_name_edit.release_focus()


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(8.0, 8.0)
	layer.add_child(_hud)
	var help := Label.new()
	help.position = Vector2(8.0, 38.0)
	help.text = "B body | G face | H hair style | J hair color | C costume | P pronouns | M mask | N cape\nType a name below + Enter | F8 save appearance | F9 load appearance | WASD/mouse move around the room"
	layer.add_child(help)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Name…"
	_name_edit.text = _player.customization.character_name
	_name_edit.position = Vector2(8.0, 84.0)
	_name_edit.custom_minimum_size = Vector2(220.0, 30.0)
	_name_edit.text_submitted.connect(_on_name_submitted)
	layer.add_child(_name_edit)


func _build_room() -> void:
	var floor_mat: Material = _mat(Color(0.36, 0.3, 0.26))
	var wall_mat: Material = _mat(Color(0.48, 0.44, 0.4))
	_box(Vector3(14.0, 0.5, 12.0), Vector3(0.0, -0.25, 0.0), floor_mat)
	_box(Vector3(14.0, 4.5, 0.5), Vector3(0.0, 2.25, -6.0), wall_mat) # back wall (mirror wall)
	_box(Vector3(0.5, 4.5, 12.0), Vector3(-7.0, 2.25, 0.0), wall_mat) # left wall (open right side)
	_box(Vector3(3.4, 0.08, 2.2), Vector3(0.0, 0.04, 0.5), _mat(Color(0.5, 0.2, 0.2)), Vector3.ZERO, false) # rug
	# Broken mirror: frame + reflective plane + crack lines.
	var mirror_pos := Vector3(0.0, 1.7, -5.7)
	_box(Vector3(2.4, 2.6, 0.12), mirror_pos, _mat(Color(0.3, 0.22, 0.15)))
	var mirror_mat := StandardMaterial3D.new()
	mirror_mat.albedo_color = Color(0.75, 0.85, 0.9)
	mirror_mat.metallic = 1.0
	mirror_mat.roughness = 0.12
	var mirror := MeshInstance3D.new()
	var mirror_mesh := BoxMesh.new()
	mirror_mesh.size = Vector3(2.0, 2.2, 0.06)
	mirror_mesh.material = mirror_mat
	mirror.mesh = mirror_mesh
	mirror.position = mirror_pos + Vector3(0.0, 0.0, 0.1)
	add_child(mirror)
	var crack_mat: Material = _mat(Color(0.1, 0.1, 0.12))
	for spec: Array in [[Vector3(-0.4, 0.5, 0.15), -38.0], [Vector3(0.35, -0.2, 0.15), 52.0], [Vector3(0.1, 0.75, 0.15), 12.0]]:
		var crack := MeshInstance3D.new()
		var crack_mesh := BoxMesh.new()
		crack_mesh.size = Vector3(1.1, 0.035, 0.02)
		crack_mesh.material = crack_mat
		crack.mesh = crack_mesh
		crack.position = mirror_pos + (spec[0] as Vector3)
		crack.rotation_degrees = Vector3(0.0, 0.0, float(spec[1]))
		add_child(crack)
	# Rubble corner + fallen shelf (the room remembers Day Zero)
	_box(Vector3(1.8, 0.5, 1.2), Vector3(-5.2, 0.25, -4.6), _mat(Color(0.42, 0.38, 0.34)), Vector3(0.0, 24.0, 8.0))
	_box(Vector3(0.9, 0.7, 0.9), Vector3(-4.4, 0.35, -5.0), _mat(Color(0.45, 0.4, 0.36)), Vector3(0.0, -15.0, 0.0))
	_box(Vector3(3.0, 0.18, 0.8), Vector3(4.6, 0.15, -4.4), _mat(Color(0.4, 0.32, 0.24)), Vector3(0.0, 40.0, 0.0))


func _build_environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	sun.light_energy = 1.1
	add_child(sun)
	var omni := OmniLight3D.new()
	omni.position = Vector3(0.0, 3.4, 1.0)
	omni.light_energy = 0.7
	omni.omni_range = 12.0
	add_child(omni)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.1, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.52, 0.5)
	env.ambient_light_energy = 0.6
	we.environment = env
	add_child(we)


func _box(size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, collide: bool = true) -> void:
	var body: Node3D = StaticBody3D.new() if collide else Node3D.new()
	body.position = pos
	body.rotation_degrees = rot_deg
	if collide:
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
