extends Node3D
## Sprint 09 (M8, Specs §12): headless-friendly director simulation. WorldDirector runs at
## 20x clock on slice-scale ground covering the plot districts (Market/Rail/Ruined), with
## PoliceDirector for heat interplay, debug keys F2 advance / F3 foil / F8 save / F9 load.

const PlayerScene: PackedScene = preload("res://player/player.tscn")

var _player: PlayerController
var _hud: Label
var _deny_label: Label
var _deny_t: float = 0.0
var _hud_t: float = 0.0


func _ready() -> void:
	_build_environment()
	_box(Vector3(340.0, 1.0, 340.0), Vector3(50.0, -0.5, -50.0), _mat(Color(0.34, 0.33, 0.32)))
	_box(Vector3(36.0, 9.0, 1.0), Vector3(50.0, 4.5, -170.0), _mat(Color(0.42, 0.4, 0.38)))
	_box(Vector3(3.0, 2.2, 1.0), Vector3(44.0, 1.1, -59.0), _mat(Color(0.42, 0.4, 0.38)))
	_box(Vector3(3.0, 2.2, 1.0), Vector3(56.0, 1.1, -59.0), _mat(Color(0.42, 0.4, 0.38)))

	var pool := DebrisPool.new()
	pool.name = "DebrisPool"
	add_child(pool)
	var tower := DestructibleBuilding.new()
	tower.name = "SimTower"
	tower.def = load("res://data/buildings/test_tower.tres") as BuildingDef
	tower.position = Vector3(150.0, 0.0, 30.0)
	add_child(tower)

	_player = PlayerScene.instantiate() as PlayerController
	add_child(_player)
	_player.global_position = Vector3(50.0, 0.3, -30.0) # Market district, near stage-1 agents
	_player.ability_runner.cast_denied.connect(_on_cast_denied)

	var police := PoliceDirector.new()
	police.name = "PoliceDirector"
	add_child(police)

	WorldDirector.configure(load("res://data/plots/conductor_plot.tres") as PlotDef, true, 20.0)
	PerfOverlay.attach_to(self) # Sprint 12: overlay everywhere (toggle in perf_overlay.gd)
	_build_hud()


func _process(delta: float) -> void:
	if _deny_t > 0.0:
		_deny_t -= delta
		if _deny_label != null:
			_deny_label.visible = _deny_t > 0.0
	_hud_t -= delta
	if _hud_t > 0.0 or _hud == null:
		return
	_hud_t = 0.15
	var stage: PlotStageDef = null
	if WorldDirector.plot_def != null and WorldDirector.stage_index >= 0 and WorldDirector.stage_index < WorldDirector.plot_def.stages.size():
		stage = WorldDirector.plot_def.stages[WorldDirector.stage_index]
	var blight_text: String = "Blight[Market %.0f Ruined %.0f Rail %.0f West %.0f Club %.0f]" % [
		WorldDirector.get_blight(Vector2i(0, -1)), WorldDirector.get_blight(Vector2i(0, 0)),
		WorldDirector.get_blight(Vector2i(1, 0)), WorldDirector.get_blight(Vector2i(-1, 0)),
		WorldDirector.get_blight(Vector2i(0, 1)),
	]
	_hud.text = "Plot: %s (%.0fs left) | Rank %d | Heat %.0f T%d | %s\n%s" % [
		stage.stage_name if stage != null else "complete/none",
		(stage.duration_sec - WorldDirector.stage_t) if stage != null else 0.0,
		WorldDirector.rank, HeatService.value, HeatService.tier,
		WorldDirector.get_objective_text(), blight_text,
	]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_F2:
			WorldDirector.debug_advance_stage()
		KEY_F3:
			WorldDirector.debug_foil_stage()
		KEY_F6:
			_player.ability_runner.gain_xp(1000.0)
			print("Sim debug: +1000 XP -> level ", _player.ability_runner.level)
		KEY_F8:
			print("Sim director save -> ", WorldDirector.save_to_file("user://world_director_save.json"))
		KEY_F9:
			print("Sim director load -> ", WorldDirector.load_from_file("user://world_director_save.json"))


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


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(8.0, 8.0)
	layer.add_child(_hud)
	var help := Label.new()
	help.position = Vector2(8.0, 58.0)
	help.text = "Director sim (20x clock): F2 advance stage (ignored) | F3 foil stage | F8 save | F9 load | F6 XP\nFight the objective actors (Market agents, Rail relays/tower waves). Encounters also roll here."
	layer.add_child(help)
	_deny_label = Label.new()
	_deny_label.position = Vector2(8.0, 104.0)
	_deny_label.modulate = Color(1.0, 0.45, 0.4)
	_deny_label.visible = false
	_deny_label.add_theme_font_size_override("font_size", 20)
	layer.add_child(_deny_label)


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
