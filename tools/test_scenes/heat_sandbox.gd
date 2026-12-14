extends Node3D
## Sprint 08 (M7, Specs §6): heat/police test range. Flat ground + cover + the destructible
## tower (breach heat), PoliceDirector escalation, 4 tracked civilians, respawn markers.
## F9 = +20 heat debug, F10 = heat reset, F6 = +1000 XP. HUD: heat/tier/decay/suppression/counts.

const PlayerScene: PackedScene = preload("res://player/player.tscn")

var _player: PlayerController
var _director: PoliceDirector
var _hud: Label
var _deny_label: Label
var _deny_t: float = 0.0
var _hud_t: float = 0.0


func _ready() -> void:
	_build_environment()
	_box(Vector3(90.0, 1.0, 90.0), Vector3(0.0, -0.5, -6.0), _mat(Color(0.34, 0.33, 0.32)))
	_box(Vector3(36.0, 9.0, 1.0), Vector3(0.0, 4.5, -24.0), _mat(Color(0.42, 0.4, 0.38)))
	_box(Vector3(3.0, 2.2, 1.0), Vector3(-4.0, 1.1, -9.0), _mat(Color(0.42, 0.4, 0.38)))
	_box(Vector3(3.0, 2.2, 1.0), Vector3(4.0, 1.1, -9.0), _mat(Color(0.42, 0.4, 0.38)))
	_box(Vector3(5.0, 3.0, 5.0), Vector3(-12.0, 1.5, -14.0), _mat(Color(0.45, 0.42, 0.4)))
	_box(Vector3(5.0, 3.0, 5.0), Vector3(12.0, 1.5, -14.0), _mat(Color(0.45, 0.42, 0.4)))

	var pool := DebrisPool.new()
	pool.name = "DebrisPool"
	add_child(pool)
	var tower := DestructibleBuilding.new()
	tower.name = "HeatTower"
	tower.def = load("res://data/buildings/test_tower.tres") as BuildingDef
	tower.position = Vector3(-14.0, 0.0, -16.0)
	add_child(tower)

	_player = PlayerScene.instantiate() as PlayerController
	add_child(_player)
	_player.global_position = Vector3(0.0, 0.3, 10.0)
	_player.ability_runner.cast_denied.connect(_on_cast_denied)

	_director = PoliceDirector.new()
	_director.name = "PoliceDirector"
	add_child(_director)

	# Tracked civilians (heat attribution via director.track_enemy).
	for p in [Vector3(-6.0, 0.0, -4.0), Vector3(5.0, 0.0, -5.0), Vector3(-2.0, 0.0, 2.0), Vector3(8.0, 0.0, 1.0)]:
		var civilian: EnemyActor = EnemyFactory.make_enemy(EnemyFactory.load_def(&"civilian"), p)
		add_child(civilian)
		_director.track_enemy(civilian)

	for p in [Vector3(0.0, 0.5, 12.0), Vector3(-16.0, 0.5, -18.0), Vector3(16.0, 0.5, -18.0)]:
		var marker := Marker3D.new()
		marker.name = "RespawnPoint"
		marker.position = p
		marker.add_to_group("respawn_points", true)
		add_child(marker)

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
	_hud.text = "HEAT %.0f (Tier %d) | %s | %s%s | Player HP %.0f | Lv %d" % [
		HeatService.value, HeatService.tier, _director.get_decay_state_text(), _director.get_counts_text(),
		" | SUPPRESSED!" if _player.is_suppressed() else "", _player.get_current_health(), _player.ability_runner.level,
	]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_F6:
			_player.ability_runner.gain_xp(1000.0)
			print("Sandbox debug: +1000 XP -> level ", _player.ability_runner.level)
		KEY_F9:
			HeatService.add_heat(20.0)
		KEY_F10:
			HeatService.reset()
			print("Sandbox debug: heat reset")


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
	help.position = Vector2(8.0, 38.0)
	help.text = "Commit crimes: punch cops (+10), kill cops (+25), smash tower (breach +2 / collapse +8), hurt civilians (+5/+15)\nF9 +20 heat | F10 reset heat | F6 +1000 XP | Hide (still, unseen / indoors in city) decays heat fast\nDampener: field suppresses flight+powers ≤4s×strength, then overheats 8s — shoot its glowing emitter!"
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
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.85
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
