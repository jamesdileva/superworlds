extends Node3D
## Sprint 11 (M10, Narrative §7 slice): "Wake Up" chained into "Static" in one continuous
## diorama (Ruined Core wake point → Market Strip end). Tab toggles the broken-mirror
## customization panel (same component/keys as the mirror room). F6 = +1000 XP debug.

const PlayerScene: PackedScene = preload("res://player/player.tscn")

var _player: PlayerController
var _runner: MissionRunner
var _objective_label: Label
var _flash_label: Label
var _deny_label: Label
var _deny_t: float = 0.0
var _custom_panel: Label
var _name_edit: LineEdit
var _custom_open: bool = false


func _ready() -> void:
	_build_environment()
	_build_diorama()
	var pool := DebrisPool.new()
	pool.name = "DebrisPool"
	add_child(pool)
	var registry := DestructionRegistry.new()
	registry.name = "DestructionRegistry"
	add_child(registry)
	var tower := DestructibleBuilding.new()
	tower.name = "OpeningTower"
	tower.def = load("res://data/buildings/test_tower.tres") as BuildingDef
	tower.position = Vector3(-17.0, 0.0, -34.0)
	add_child(tower)
	registry.register(tower)

	_player = PlayerScene.instantiate() as PlayerController
	add_child(_player)
	_player.global_position = Vector3(0.0, 0.3, 16.0)
	_player.ability_runner.cast_denied.connect(_on_cast_denied)

	PerfOverlay.attach_to(self) # Sprint 12: overlay everywhere (toggle in perf_overlay.gd)
	_build_hud()
	_runner = MissionRunner.new()
	_runner.name = "MissionRunner"
	add_child(_runner)
	_runner.setup(self, _objective_label, _flash_label)
	_runner.mission_completed.connect(_on_mission_completed)
	_runner.start_mission(load("res://data/missions/wake_up.tres") as MissionDef)


func _process(delta: float) -> void:
	if _deny_t > 0.0:
		_deny_t -= delta
		if _deny_label != null:
			_deny_label.visible = _deny_t > 0.0
	if _custom_open and _custom_panel != null and _player.customization != null:
		_custom_panel.text = "MIRROR — " + _player.customization.get_summary_text() + "\nB body | G face | H hair | J hair color | C costume | P pronouns | M mask | N cape | Tab close"


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_TAB:
			_toggle_custom_panel()
		KEY_F6:
			_player.ability_runner.gain_xp(1000.0)
			print("Opening debug: +1000 XP -> level ", _player.ability_runner.level)


func _toggle_custom_panel() -> void:
	_custom_open = not _custom_open
	_player.customization.input_enabled = _custom_open
	if _custom_panel != null:
		_custom_panel.visible = _custom_open
	if _name_edit != null:
		_name_edit.visible = _custom_open
		if _custom_open:
			_name_edit.text = _player.customization.character_name
			_name_edit.grab_focus()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			_player.customization.set_character_name(_name_edit.text)
			_name_edit.release_focus()


func _on_name_submitted(text: String) -> void:
	_player.customization.set_character_name(text)
	_toggle_custom_panel()


func _on_mission_completed(def: MissionDef) -> void:
	if def != null and def.id == &"wake_up":
		print("Opening: Wake Up complete — Static begins")
		_runner.start_mission(load("res://data/missions/static.tres") as MissionDef)
	elif def != null and def.id == &"static":
		print("Opening: Static complete — save written, city awaits (boss arena / free roam)")


func _on_cast_denied(def: AbilityDef, reason: StringName) -> void:
	var display: String = def.display_name if def != null else "Ability"
	var text: String = display + " unavailable"
	match reason:
		&"locked":
			text = "%s locked (needs Lv%d) — F6 = +1000 XP debug" % [display, def.unlock_level]
		&"energy":
			text = display + ": not enough energy"
		&"cooldown":
			text = display + ": on cooldown"
		&"suppressed":
			text = display + ": SUPPRESSED — break the dampener field!"
	if _deny_label != null:
		_deny_label.text = text
		_deny_label.visible = true
	_deny_t = 2.5


func _build_diorama() -> void:
	var ground_mat: Material = _mat(Color(0.38, 0.35, 0.31))
	var ruin_mat: Material = _mat(Color(0.42, 0.38, 0.34))
	_box(Vector3(60.0, 1.0, 150.0), Vector3(0.0, -0.5, -45.0), ground_mat)
	_box(Vector3(60.0, 0.08, 10.0), Vector3(0.0, 0.04, -50.0), _mat(Color(0.17, 0.17, 0.19)), Vector3.ZERO, false) # road band
	# Wake crater + rubble + leaning slabs
	var crater := MeshInstance3D.new()
	var crater_mesh := CylinderMesh.new()
	crater_mesh.top_radius = 5.0
	crater_mesh.bottom_radius = 5.0
	crater_mesh.height = 0.12
	crater_mesh.material = _mat(Color(0.16, 0.14, 0.12))
	crater.mesh = crater_mesh
	crater.position = Vector3(6.0, 0.06, 8.0)
	add_child(crater)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in 24:
		var s: float = rng.randf_range(0.6, 2.0)
		_box(Vector3(s, s * 0.7, s), Vector3(rng.randf_range(-14.0, 14.0), s * 0.3, rng.randf_range(2.0, 22.0)), ruin_mat, Vector3(0.0, rng.randf_range(0.0, 180.0), rng.randf_range(-12.0, 12.0)))
	for spec: Array in [[Vector3(-7.0, 1.2, -2.0), -18.0], [Vector3(8.0, 1.0, -18.0), 14.0]]:
		_box(Vector3(6.0, 0.4, 4.0), spec[0], ruin_mat, Vector3(float(spec[1]), 0.0, 0.0))
	# Corridor buildings both sides
	for side in [-1.0, 1.0]:
		for i in 6:
			var h: float = rng.randf_range(5.0, 14.0)
			var pos := Vector3(side * rng.randf_range(13.0, 17.0), h * 0.5, -8.0 - float(i) * 15.0)
			_box(Vector3(rng.randf_range(7.0, 11.0), h, rng.randf_range(7.0, 10.0)), pos, _mat(Color(0.5, 0.47, 0.43).lightened(rng.randf_range(0.0, 0.08))))
	# Broken mirror at the wake point (customization prop, faces the spawn)
	_box(Vector3(2.0, 2.4, 0.14), Vector3(2.5, 1.5, 9.0), _mat(Color(0.3, 0.22, 0.15)))
	var mirror_mat := StandardMaterial3D.new()
	mirror_mat.albedo_color = Color(0.75, 0.85, 0.9)
	mirror_mat.metallic = 1.0
	mirror_mat.roughness = 0.12
	_box(Vector3(1.7, 2.1, 0.06), Vector3(2.5, 1.5, 9.1), mirror_mat, Vector3.ZERO, false)
	# Market end: shop row + shack + antenna
	for i in 4:
		var shop_pos := Vector3(-12.0 + float(i) * 8.0, 2.0, -92.0)
		_box(Vector3(7.0, 4.0, 6.0), shop_pos, _mat(Color(0.62, 0.54, 0.44).lightened(float(i) * 0.03)))
		_box(Vector3(6.0, 0.1, 1.8), shop_pos + Vector3(0.0, 0.3, 3.8), _mat(Color(0.8, 0.3, 0.25)), Vector3(-24.0, 0.0, 0.0), false)
	_box(Vector3(4.0, 2.6, 3.0), Vector3(4.0, 1.3, -90.0), _mat(Color(0.4, 0.36, 0.34))) # Tam's shack
	var antenna := MeshInstance3D.new()
	var ant_mesh := CylinderMesh.new()
	ant_mesh.top_radius = 0.06
	ant_mesh.bottom_radius = 0.06
	ant_mesh.height = 5.0
	ant_mesh.material = _mat(Color(0.5, 0.5, 0.52))
	antenna.mesh = ant_mesh
	antenna.position = Vector3(4.0, 5.0, -90.0)
	add_child(antenna)
	var radio_mat := StandardMaterial3D.new()
	radio_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	radio_mat.albedo_color = Color(0.4, 1.0, 0.55)
	_box(Vector3(0.9, 0.5, 0.4), Vector3(4.0, 1.0, -88.2), radio_mat, Vector3.ZERO, false)
	# Dell (wake + market instances share npc_id "dell")
	_make_npc(&"dell", "Dell Reyes", Color(0.75, 0.55, 0.45), Vector3(1.5, 0.0, 13.0))
	_make_npc(&"dell", "Dell Reyes", Color(0.75, 0.55, 0.45), Vector3(2.0, 0.0, -80.0))
	_make_npc(&"tam", "Tam Voss", Color(0.45, 0.55, 0.7), Vector3(2.0, 0.0, -86.0))
	# Evidence clue in the market alley
	var clue := LoreClue.new()
	clue.clue_id = &"evidence_photo"
	clue.rung = 3
	clue.clue_text = "Evidence photo: Day Zero crater, timestamped 03:12. Your silhouette, mid-frame."
	clue.position = Vector3(6.0, 0.0, -84.0)
	add_child(clue)


func _make_npc(id: StringName, display: String, tint: Color, pos: Vector3) -> void:
	var npc := NPCActor.new()
	npc.npc_id = id
	npc.display_name = display
	npc.tint = tint
	npc.position = pos
	add_child(npc)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_objective_label = Label.new()
	_objective_label.position = Vector2(8.0, 8.0)
	layer.add_child(_objective_label)
	_flash_label = Label.new()
	_flash_label.position = Vector2(8.0, 120.0)
	_flash_label.add_theme_font_size_override("font_size", 26)
	_flash_label.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_flash_label.visible = false
	layer.add_child(_flash_label)
	var help := Label.new()
	help.position = Vector2(8.0, 38.0)
	help.text = "WASD move | Space jump, hold in air = fly | Shift sprint | E interact/talk | Tab mirror (customize) | F6 XP\nJ/K/L/U/I abilities | N/Back grab"
	layer.add_child(help)
	_deny_label = Label.new()
	_deny_label.position = Vector2(8.0, 84.0)
	_deny_label.modulate = Color(1.0, 0.45, 0.4)
	_deny_label.visible = false
	_deny_label.add_theme_font_size_override("font_size", 20)
	layer.add_child(_deny_label)
	_custom_panel = Label.new()
	_custom_panel.position = Vector2(8.0, 170.0)
	_custom_panel.visible = false
	layer.add_child(_custom_panel)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Name…"
	_name_edit.position = Vector2(8.0, 220.0)
	_name_edit.custom_minimum_size = Vector2(220.0, 30.0)
	_name_edit.visible = false
	_name_edit.text_submitted.connect(_on_name_submitted)
	layer.add_child(_name_edit)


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
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.85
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
