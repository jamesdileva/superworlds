extends Node3D
## Sprint 10 (M9, Specs §8.6): Conductor boss arena. Broadcast tower + 3 relays (destroying
## one staggers him), hover boss at standoff range. HUD: HP/phase, telegraphs, active scramble,
## Backlash/Reversal state, accessibility mode. F4 cycles scramble mode, F6 XP, R reload fight.

const PlayerScene: PackedScene = preload("res://player/player.tscn")

var _player: PlayerController
var _boss: ConductorBoss
var _hud: Label
var _telegraph_label: Label
var _hud_t: float = 0.0


func _ready() -> void:
	_build_environment()
	_box(Vector3(70.0, 1.0, 70.0), Vector3(0.0, -0.5, -6.0), _mat(Color(0.33, 0.32, 0.34)))
	_build_broadcast_tower()
	_player = PlayerScene.instantiate() as PlayerController
	add_child(_player)
	_player.global_position = Vector3(0.0, 0.3, 14.0)
	_boss = ConductorBoss.new()
	_boss.name = "Conductor"
	add_child(_boss)
	_boss.global_position = Vector3(0.0, 4.0, -10.0)
	_boss.telegraph_changed.connect(_on_telegraph)
	_boss.defeated.connect(_on_boss_defeated)
	for p in [Vector3(-12.0, 0.3, -6.0), Vector3(12.0, 0.3, -6.0), Vector3(0.0, 0.3, -16.0)]:
		var relay := RelayObjective.new()
		relay.position = p
		add_child(relay)
		relay.destroyed.connect(_boss.on_relay_destroyed)
	PerfOverlay.attach_to(self) # Sprint 12: overlay everywhere (toggle in perf_overlay.gd)
	_build_hud()


func _process(delta: float) -> void:
	_hud_t -= delta
	if _hud_t > 0.0 or _hud == null or _boss == null:
		return
	_hud_t = 0.15
	var intent: PlayerIntent = _player.intent
	var scramble_text: String = "none"
	if intent.active_kind() != PlayerIntent.ScrambleKind.NONE:
		scramble_text = "%s %.1fs" % [intent.kind_name(intent.active_kind()), intent.active_remaining()]
	var mode_names: Array[String] = ["FULL", "REDUCED", "WARNING-ONLY"]
	var backlash_text: String = "-"
	if _boss.is_backlash_active():
		backlash_text = "BACKLASH UP — don't attack! Reversal %d%%" % int(_boss.get_reversal_charge() * 100.0)
	elif _boss.is_staggered_boss():
		backlash_text = "STAGGERED — hit him now!"
	_hud.text = "CONDUCTOR Phase %d | HP %.0f%% | Scramble: %s | %s | Accessibility: %s (F4)" % [
		_boss.get_phase(), _boss.get_health_frac() * 100.0, scramble_text, backlash_text,
		mode_names[GameState.scramble_mode],
	]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_F4:
			GameState.scramble_mode = (GameState.scramble_mode + 1) % 3
			var names: Array[String] = ["FULL", "REDUCED", "WARNING-ONLY"]
			print("Accessibility scramble mode -> ", names[GameState.scramble_mode])
		KEY_F6:
			_player.ability_runner.gain_xp(1000.0)
		KEY_R:
			get_tree().reload_current_scene()


func _on_telegraph(text: String) -> void:
	if _telegraph_label != null:
		_telegraph_label.text = text


func _on_boss_defeated(_boss_ref: ConductorBoss) -> void:
	if _telegraph_label != null:
		_telegraph_label.text = "THE CONDUCTOR FALLS SILENT — press R to fight again"
	print("Boss arena: victory")


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(8.0, 8.0)
	layer.add_child(_hud)
	_telegraph_label = Label.new()
	_telegraph_label.position = Vector2(8.0, 38.0)
	_telegraph_label.modulate = Color(1.0, 0.55, 0.9)
	_telegraph_label.add_theme_font_size_override("font_size", 22)
	layer.add_child(_telegraph_label)
	var help := Label.new()
	help.position = Vector2(8.0, 78.0)
	help.text = "Boss rules: dodge telegraphs, break line of sight vs scrambles, destroy relays to stagger him.\nBacklash aura: DO NOT attack — keep moving to charge Reversal, then punish the stagger.\nF4 accessibility scramble mode | F6 XP | R reload fight"
	layer.add_child(help)


func _build_broadcast_tower() -> void:
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(6.0, 2.0, 6.0)
	base_mesh.material = _mat(Color(0.3, 0.29, 0.3))
	base.mesh = base_mesh
	base.position = Vector3(0.0, 1.0, -20.0)
	add_child(base)
	var mast := MeshInstance3D.new()
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 0.5
	mast_mesh.bottom_radius = 1.1
	mast_mesh.height = 16.0
	mast_mesh.material = _mat(Color(0.36, 0.35, 0.38))
	mast.mesh = mast_mesh
	mast.position = Vector3(0.0, 10.0, -20.0)
	add_child(mast)
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon_mat.albedo_color = Color(1.0, 0.35, 0.8)
	var beacon := MeshInstance3D.new()
	var beacon_mesh := SphereMesh.new()
	beacon_mesh.radius = 0.8
	beacon_mesh.height = 1.6
	beacon_mesh.material = beacon_mat
	beacon.mesh = beacon_mesh
	beacon.position = Vector3(0.0, 18.4, -20.0)
	add_child(beacon)
	for i in 3: # cross arms
		var arm := MeshInstance3D.new()
		var arm_mesh := BoxMesh.new()
		arm_mesh.size = Vector3(5.0 - float(i) * 1.2, 0.3, 0.3)
		arm_mesh.material = _mat(Color(0.42, 0.4, 0.42))
		arm.mesh = arm_mesh
		arm.position = Vector3(0.0, 13.0 + float(i) * 1.8, -20.0)
		add_child(arm)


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
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.66, 0.72)
	env.fog_depth_begin = 140.0
	env.fog_depth_end = 420.0
	we.environment = env
	add_child(we)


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
