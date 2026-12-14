extends Node3D
## Sprint 05 (M4, Specs §5.4): destruction proof range. One def-driven tower, player spawn facing
## it, HUD (state/regions/detached/debris-vs-cap), F8 save / F9 load persistence keys.
## Punch = light (cracks + region grind), slam/clap = heavy (breach/collapse), laser = chips.

const PlayerScene: PackedScene = preload("res://player/player.tscn")

var building: DestructibleBuilding
var _player: PlayerController
var _pool: DebrisPool
var _registry: DestructionRegistry
var _hud: Label
var _deny_label: Label
var _deny_t: float = 0.0
var _hud_t: float = 0.0


func _ready() -> void:
	_build_environment()
	_box(Vector3(50.0, 1.0, 60.0), Vector3(0.0, -0.5, -10.0), _mat(Color(0.32, 0.32, 0.35)))

	_pool = DebrisPool.new()
	_pool.name = "DebrisPool"
	add_child(_pool)

	building = DestructibleBuilding.new()
	building.name = "TestTower"
	building.def = load("res://data/buildings/test_tower.tres") as BuildingDef
	building.position = Vector3(0.0, 0.0, -12.0)
	add_child(building)

	_registry = DestructionRegistry.new()
	_registry.name = "DestructionRegistry"
	add_child(_registry)
	_registry.register(building)

	_player = PlayerScene.instantiate() as PlayerController
	add_child(_player)
	_player.global_position = Vector3(0.0, 0.3, 4.0)

	PerfOverlay.attach_to(self) # Sprint 12: overlay everywhere (toggle in perf_overlay.gd)
	_build_hud()
	_player.ability_runner.cast_denied.connect(_on_cast_denied)


func _process(delta: float) -> void:
	if _deny_t > 0.0:
		_deny_t -= delta
		if _deny_label != null:
			_deny_label.visible = _deny_t > 0.0
	_hud_t -= delta
	if _hud_t > 0.0 or _hud == null:
		return
	_hud_t = 0.15
	var regions_text: String = ""
	for r in building.def.floors:
		regions_text += "F%d:%.0f " % [r, building.get_region_hp(r)]
	_hud.text = "Building: %s | Detached %d/%d | Active debris %d/%d | Regions %s" % [
		building.state_name(), building.get_detached_count(), building.get_total_chunks(),
		_pool.active_count(), _pool.cap(), regions_text,
	]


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
	if _deny_label != null:
		_deny_label.text = text
		_deny_label.visible = true
	_deny_t = 2.5


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_F6: # owner-note fix: help promised F6 in this scene but it was never wired
		_player.ability_runner.gain_xp(1000.0)
		print("Range debug: +1000 XP -> level ", _player.ability_runner.level)
	elif key.physical_keycode == KEY_F8:
		var ok: bool = _registry.save_to_file("user://destruction_save.json")
		print("Destruction save -> ", "OK" if ok else "FAILED")
	elif key.physical_keycode == KEY_F9:
		var ok2: bool = _registry.load_from_file("user://destruction_save.json")
		print("Destruction load -> ", "OK" if ok2 else "FAILED (no save or version mismatch)")


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(8.0, 8.0)
	layer.add_child(_hud)
	var help := Label.new()
	help.position = Vector2(8.0, 38.0)
	help.text = "Smash the tower: J punch (cracks) | K slam, U clap (breach/collapse) | L laser (chips) | I slow-mo | N/Back grab\nF8 save destruction | F9 load destruction | F6 +1000 XP debug (slam/clap need levels — watch for red lock warnings)"
	layer.add_child(help)
	_deny_label = Label.new()
	_deny_label.position = Vector2(8.0, 84.0)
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
