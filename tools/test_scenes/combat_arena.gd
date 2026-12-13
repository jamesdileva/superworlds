extends Node3D
## Sprint 04 (M3, Specs §4): combat-feel range. Thugs rush + flee, cops hold standoff and fire
## telegraphed bursts. F7 toggles a 10-thug stress ring (~19 actors total) for the >=45 fps
## owner overlay check. Player death respawns at spawn (M3 stub — GTA points arrive M7).

const PlayerScene: PackedScene = preload("res://player/player.tscn")
const EnemyScript: GDScript = preload("res://ai/enemy_actor.gd")

var _player: PlayerController
var _hud: Label
var _hud_t: float = 0.0
var _stress_on: bool = false
var _stress_enemies: Array[EnemyActor] = []


func _ready() -> void:
	_build_environment()
	_build_range()
	_spawn_player()
	_build_hud()
	for p in [Vector3(-3, 0, -2), Vector3(-1.5, 0, -3), Vector3(1.5, 0, -2.5), Vector3(3, 0, -4), Vector3(0, 0, -6), Vector3(-4, 0, -6)]:
		_make_enemy(p, "thug")
	for p in [Vector3(-5, 0, -11), Vector3(0, 0, -12), Vector3(5, 0, -11)]:
		_make_enemy(p, "cop")


func _process(delta: float) -> void:
	_hud_t -= delta
	if _hud_t > 0.0 or _player == null or _hud == null:
		return
	_hud_t = 0.15
	var alive: int = 0
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		var e := n as EnemyActor
		if e != null and not e.is_dead():
			alive += 1
	_hud.text = "Player HP %.0f/100 | Enemies alive %d | State %s | %s" % [
		_player.get_current_health(), alive, _player.state_name(),
		"STRESS ON" if _stress_on else "F7 stress ring",
	]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F7:
		_toggle_stress()


func _toggle_stress() -> void:
	_stress_on = not _stress_on
	if _stress_on:
		for i in 10:
			var angle: float = TAU * float(i) / 10.0
			var pos := Vector3(cos(angle) * 8.0, 0.0, -8.0 + sin(angle) * 8.0)
			var e: EnemyActor = _make_enemy(pos, "thug")
			_stress_enemies.append(e)
		print("Stress ring ON — actors: ", get_tree().get_nodes_in_group("enemies").size())
	else:
		for e: EnemyActor in _stress_enemies:
			if is_instance_valid(e):
				e.queue_free()
		_stress_enemies.clear()
		print("Stress ring OFF")


func _on_enemy_died(enemy: EnemyActor) -> void:
	_player.ability_runner.gain_xp(enemy.def.xp_reward)
	print(enemy.def.display_name, " down: +", enemy.def.xp_reward, " XP")


func _spawn_player() -> void:
	_player = PlayerScene.instantiate() as PlayerController
	add_child(_player)
	_player.global_position = Vector3(0.0, 0.3, 8.0)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(8.0, 8.0)
	layer.add_child(_hud)
	var help := Label.new()
	help.position = Vector2(8.0, 38.0)
	help.text = "J/X punch | K/Y slam | L/RT laser | U/D-up clap | I/D-right slow-mo | N/Back grab+throw | F7 stress ring\nThugs rush and flee when hurt; cops keep distance and telegraph shots — dodge behind cover."
	layer.add_child(help)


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
	var ground_mat: Material = _mat(Color(0.3, 0.3, 0.34))
	var wall_mat: Material = _mat(Color(0.4, 0.38, 0.36))
	_box(Vector3(60.0, 1.0, 60.0), Vector3(0.0, -0.5, -8.0), ground_mat)
	_box(Vector3(36.0, 9.0, 1.0), Vector3(0.0, 4.5, -20.0), wall_mat) # backstop
	_box(Vector3(1.0, 5.0, 24.0), Vector3(-14.0, 2.5, -8.0), wall_mat) # side walls (cop LOS cover ends)
	_box(Vector3(1.0, 5.0, 24.0), Vector3(14.0, 2.5, -8.0), wall_mat)
	_box(Vector3(3.0, 2.2, 1.0), Vector3(-4.0, 1.1, -9.0), wall_mat) # cover blocks
	_box(Vector3(3.0, 2.2, 1.0), Vector3(4.0, 1.1, -9.0), wall_mat)


func _make_enemy(pos: Vector3, def_id: String) -> EnemyActor:
	var def := load("res://ai/enemies/" + def_id + ".tres") as EnemyDef
	var body := CharacterBody3D.new()
	body.set_script(EnemyScript)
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
	mesh.material = _mat(def.color)
	mi.mesh = mesh
	mi.position = Vector3(0.0, 0.9, 0.0)
	pivot.add_child(mi)
	var head := MeshInstance3D.new()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.5, 0.5, 0.5)
	head_mesh.material = _mat(def.color.darkened(0.35))
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.85, 0.0)
	pivot.add_child(head)
	body.set("def", def)
	body.position = pos
	add_child(body)
	var enemy := body as EnemyActor
	enemy.died.connect(_on_enemy_died)
	return enemy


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
