extends Node3D
## Sprint 02 (M1, Specs §2.3): movement playground. Geometry is built in code so the scene stays
## tiny, reproducible, and tweakable from this one file — the real city arrives with M5 streaming.
## Courses (spawn faces -Z): vault wall -> mantle steps -> gap platforms -> wall-run wall ->
## flight rings -> tiny city block. F1-F5 fire control scrambles at the player (Specs §1 demo).

const PlayerScene: PackedScene = preload("res://player/player.tscn")

var _player: PlayerController
var _hud: Label


func _ready() -> void:
	_build_environment()
	_build_courses()
	_spawn_player()
	_build_hud()
	_player.intent.scramble_changed.connect(_on_scramble_changed)
	EventBus.player_hard_landed.connect(_on_hard_landed)


func _process(_delta: float) -> void:
	if _player == null or _hud == null:
		return
	var intent: PlayerIntent = _player.intent
	var scramble_text: String = "None"
	if intent.active_kind() != PlayerIntent.ScrambleKind.NONE:
		scramble_text = "%s (%.1fs)" % [intent.kind_name(intent.active_kind()), intent.active_remaining()]
	_hud.text = "State: %s | Speed: %.1f m/s | %s camera | Scramble: %s" % [
		_player.state_name(),
		_player.velocity.length(),
		"First-person" if _player.rig.first_person else "Third-person",
		scramble_text,
	]


func _unhandled_input(event: InputEvent) -> void:
	# Scramble demo keys: F1-F5 on keyboard; D-pad + Back on controller (gate polish).
	var kinds: Array[int] = [
		PlayerIntent.ScrambleKind.SWAP,
		PlayerIntent.ScrambleKind.INVERT,
		PlayerIntent.ScrambleKind.ROTATE,
		PlayerIntent.ScrambleKind.LAG,
		PlayerIntent.ScrambleKind.BLANK,
	]
	var codes: Array[Key] = [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5]
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		for i in kinds.size():
			if key.physical_keycode == codes[i]:
				_fire_scramble(kinds[i])
				return
	var pad := event as InputEventJoypadButton
	if pad != null and pad.pressed:
		var pad_map: Dictionary = {
			JOY_BUTTON_DPAD_LEFT: PlayerIntent.ScrambleKind.SWAP,
			JOY_BUTTON_DPAD_RIGHT: PlayerIntent.ScrambleKind.INVERT,
			JOY_BUTTON_DPAD_UP: PlayerIntent.ScrambleKind.ROTATE,
			JOY_BUTTON_DPAD_DOWN: PlayerIntent.ScrambleKind.LAG,
			JOY_BUTTON_BACK: PlayerIntent.ScrambleKind.BLANK,
		}
		if pad_map.has(pad.button_index):
			_fire_scramble(int(pad_map[pad.button_index]))


func _fire_scramble(kind: int) -> void:
	var ok: bool = _player.intent.apply_scramble(kind, 3.0)
	print("Playground scramble ", _player.intent.kind_name(kind), " -> ", "applied" if ok else "REJECTED (active/cooldown)")


func _on_scramble_changed(kind: int, remaining: float) -> void:
	print("Scramble changed: ", _player.intent.kind_name(kind), " remaining=", remaining)


func _on_hard_landed(_player_ref: Node3D, impact_speed: float) -> void:
	print("HARD LANDING at %.1f m/s" % impact_speed)


func _spawn_player() -> void:
	_player = PlayerScene.instantiate() as PlayerController
	add_child(_player)
	_player.global_position = Vector3(0.0, 0.3, 6.0)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(8.0, 34.0)
	layer.add_child(_hud)
	var help := Label.new()
	help.position = Vector2(8.0, 64.0)
	help.text = "WASD/arrows move | Mouse/stick look (click captures mouse, Esc releases)\nSpace jump (HOLD ~0.4s in air = fly) | Shift sprint/cruise | Ctrl slide (ground) / descend (air)\nF camera mode | Scrambles (3s, HUD top-left): F1/D-left Swap jump<->slide | F2/D-right Invert fwd+look | F3/D-up Rotate stick 180 | F4/D-down Lag 200ms | F5/Back Blank jump dead\nWall-run: sprint alongside a wall, press toward it. Mantle/vault/step: run into ledges."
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


func _build_courses() -> void:
	var ground_mat: Material = _mat(Color(0.32, 0.33, 0.36))
	var accent: Material = _mat(Color(0.55, 0.3, 0.18))
	var concrete: Material = _mat(Color(0.45, 0.46, 0.5))
	var dark: Material = _mat(Color(0.22, 0.23, 0.28))

	_box(Vector3(70.0, 1.0, 110.0), Vector3(0.0, -0.5, -25.0), ground_mat) # slab, top at y=0
	_box(Vector3(7.0, 1.0, 0.7), Vector3(0.0, 0.5, -4.0), accent) # vault wall (1.0 m)
	_box(Vector3(3.0, 0.5, 2.0), Vector3(4.5, 0.25, -1.0), accent) # low step (0.5 m) — gate-polish regression block: run into it from spawn lane right side
	_box(Vector3(5.0, 1.6, 3.0), Vector3(-5.0, 0.8, -9.0), concrete) # mantle step 1 (1.6 m)
	_box(Vector3(5.0, 2.4, 3.0), Vector3(-5.0, 1.2, -12.0), concrete) # mantle step 2 (2.4 m)
	_box(Vector3(4.0, 2.5, 4.0), Vector3(8.0, 1.25, -18.0), accent) # max-height mantle block
	_box(Vector3(4.0, 0.4, 7.0), Vector3(6.0, 1.2, -8.0), dark, Vector3(-24.0, 0.0, 0.0)) # ramp
	# Gap platforms (tops at 1.2 m, 2.2 m gaps — sprint-jumpable)
	_box(Vector3(4.0, 1.2, 4.0), Vector3(2.0, 0.6, -18.0), concrete)
	_box(Vector3(4.0, 1.2, 4.0), Vector3(2.0, 0.6, -24.2), concrete)
	_box(Vector3(4.0, 1.2, 4.0), Vector3(2.0, 0.6, -30.4), concrete)
	_box(Vector3(0.7, 4.5, 20.0), Vector3(-5.0, 2.25, -24.0), dark) # wall-run wall (z -14..-34)
	# Tiny city block (flight/landing targets)
	_box(Vector3(7.0, 11.0, 7.0), Vector3(-9.0, 5.5, -46.0), concrete)
	_box(Vector3(6.0, 17.0, 6.0), Vector3(1.0, 8.5, -50.0), dark)
	_box(Vector3(8.0, 8.0, 8.0), Vector3(9.0, 4.0, -44.0), concrete)
	# Flight rings (visual only, no collision — thread them at cruise)
	for p in [Vector3(0, 7, -24), Vector3(3, 9, -32), Vector3(-2, 11, -40), Vector3(2, 8, -48), Vector3(0, 12, -56)]:
		_ring(p)


func _box(size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = rot_deg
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


func _ring(pos: Vector3) -> void:
	var inst := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.1
	torus.outer_radius = 1.35
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.2, 0.8, 0.95)
	torus.material = mat
	inst.mesh = torus
	inst.position = pos
	inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(inst)


func _mat(color: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m
