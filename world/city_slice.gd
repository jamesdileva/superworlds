extends Node3D
## Sprint 06 (M5, Specs §7): slice city root. Owns the ChunkStreamer, player spawn, the
## destructible Test Tower (injected into the Ruined Core chunk; snapshot on unload / restore
## on load so damage persists across streaming), DebrisPool, registry, interior portal flow,
## and the HUD. Interiors live at INTERIOR_ORIGIN far from the city grid: entering one streams
## the districts out; exiting streams them back in.

const PlayerScene: PackedScene = preload("res://player/player.tscn")
const INTERIOR_ORIGIN := Vector3(1000.0, 0.0, 1000.0)
const RUINED_COORD := Vector2i(0, 0)

var _streamer: ChunkStreamer
var _pool: DebrisPool
var _registry: DestructionRegistry
var _player: PlayerController
var _tower: DestructibleBuilding
var _building_snaps: Dictionary = {} # String(id) -> snapshot Dictionary

var _hud: Label
var _deny_label: Label
var _deny_t: float = 0.0
var _hud_t: float = 0.0

var _interior_instance: Node3D
var _last_safe_pos: Vector3 = Vector3(50.0, 0.3, 80.0) # M11 void safety (beyond-edge falls)
var _safe_t: float = 0.0
var _active_doors: Array[InteriorDoor] = []
var _return_pos: Vector3 = Vector3.ZERO
var _return_yaw: float = 0.0
var _portal_cd: float = 0.0
var _transitioning: bool = false
var _pending_path: String = ""
var _pending_entry: Vector3 = Vector3.ZERO


func _ready() -> void:
	_build_environment() # screenshot-caught: slice shipped with no sun/sky (near-black city)
	_pool = DebrisPool.new()
	_pool.name = "DebrisPool"
	add_child(_pool)
	_registry = DestructionRegistry.new()
	_registry.name = "DestructionRegistry"
	add_child(_registry)

	_streamer = ChunkStreamer.new()
	_streamer.name = "ChunkStreamer"
	_streamer.city_def = load("res://data/city/slice_city.tres") as CityDef
	add_child(_streamer)
	_streamer.chunk_loaded.connect(_on_chunk_loaded)
	_streamer.chunk_unloading.connect(_on_chunk_unloading)

	_player = PlayerScene.instantiate() as PlayerController
	add_child(_player)
	_player.global_position = Vector3(50.0, 0.3, 80.0) # Ruined Core south edge, facing north
	_player.ability_runner.cast_denied.connect(_on_cast_denied)
	# M7: police escalation in the city (heat decays/despawns when you leave heat behind).
	var director := PoliceDirector.new()
	director.name = "PoliceDirector"
	add_child(director)
	# M8: villain plot + encounters (autoload; configure starts the Conductor plot once).
	WorldDirector.configure(load("res://data/plots/conductor_plot.tres") as PlotDef, true, 1.0)
	if FileAccess.file_exists("user://world_director_save.json"):
		WorldDirector.load_from_file("user://world_director_save.json")
	PerfOverlay.attach_to(self) # Sprint 12: overlay everywhere (toggle in perf_overlay.gd)
	_build_hud()


func _process(delta: float) -> void:
	# M11 void safety: remember last grounded spot; flying off the slice edge loops back there.
	if _player != null:
		_safe_t -= delta
		if _safe_t <= 0.0:
			_safe_t = 0.25
			if _player.is_on_floor() and _player.global_position.y > -2.0:
				_last_safe_pos = _player.global_position
		if _player.global_position.y < -20.0:
			_player.global_position = _last_safe_pos + Vector3.UP * 0.4
			_player.velocity = Vector3.ZERO
			print("City: void fall caught — back to last safe ground")
	if _deny_t > 0.0:
		_deny_t -= delta
		if _deny_label != null:
			_deny_label.visible = _deny_t > 0.0
	_portal_cd = maxf(_portal_cd - delta, 0.0)
	_poll_interior_load()
	_hud_t -= delta
	if _hud_t > 0.0 or _hud == null or _player == null:
		return
	_hud_t = 0.15
	var coord: Vector2i = ChunkStreamer.chunk_coord_of(_player.global_position, _streamer.city_def.chunk_size_m) if _streamer.city_def != null else Vector2i.ZERO
	var status: String = "Interior: %s" % ("Club/Apartment/Lab" if _interior_instance != null else "city")
	var heat_text: String = "Heat %.0f T%d%s" % [HeatService.value, HeatService.tier, " SUPPRESSED!" if _player.is_suppressed() else ""]
	var plot_text: String = "%s | Rank %d | Blight here %.0f" % [
		WorldDirector.get_objective_text(), WorldDirector.rank, WorldDirector.get_blight(coord),
	]
	_hud.text = "Chunk (%d,%d) | Loaded %d | Speed cap %.0f m/s | %s | %s | %s" % [
		coord.x, coord.y, _streamer.loaded_count(), _streamer.max_safe_speed(), status, heat_text, plot_text,
	]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_F6:
			_player.ability_runner.gain_xp(1000.0)
			print("City debug: +1000 XP -> level ", _player.ability_runner.level)
		KEY_F4: # M8 debug: let the current plot stage succeed (ignored)
			WorldDirector.debug_advance_stage()
		KEY_F5: # M8 debug: foil the current plot stage
			WorldDirector.debug_foil_stage()
		KEY_F8:
			print("WorldDirector save -> ", WorldDirector.save_to_file("user://world_director_save.json"))
		KEY_F9:
			print("WorldDirector load -> ", WorldDirector.load_from_file("user://world_director_save.json"))


# --- Chunk hooks: tower injection + persistence, door wiring ---

func _on_chunk_loaded(node: Node3D, coord: Vector2i) -> void:
	_connect_doors(node)
	if coord == RUINED_COORD and _tower == null:
		_tower = DestructibleBuilding.new()
		_tower.name = "TestTower"
		_tower.def = load("res://data/buildings/test_tower.tres") as BuildingDef
		_tower.position = Vector3(50.0, 0.0, 38.0) # chunk-local (ruined chunk origin is world 0,0)
		node.add_child(_tower)
		_registry.register(_tower)
		var snap: Dictionary = _building_snaps.get(String(_tower.def.id), {}) as Dictionary
		if not snap.is_empty():
			_registry.restore_building(_tower, snap)
			print("City: tower restored from snapshot (", _tower.get_detached_count(), " chunks detached)")


func _on_chunk_unloading(node: Node3D, coord: Vector2i) -> void:
	if coord == RUINED_COORD and _tower != null:
		_building_snaps[String(_tower.def.id)] = _registry.snapshot_building(_tower)
		_registry.unregister(_tower)
		_tower = null # freed with the chunk node


func _connect_doors(root: Node) -> void:
	for found: Node in root.find_children("*", "InteriorDoor", true, false):
		var door := found as InteriorDoor
		if door != null and not door.entered.is_connected(_on_door_entered):
			door.entered.connect(_on_door_entered)
		if door != null and not _active_doors.has(door):
			_active_doors.append(door)


## Overlap poll (probe-found fix): edge-triggered body_entered is eaten if the player is
## teleported into a door during the portal cooldown and just stands there. Polling after
## cooldown makes standing-in-door trigger reliably; body_entered still fires for walk-ins.
func _physics_process(_delta: float) -> void:
	for i in range(_active_doors.size() - 1, -1, -1):
		if not is_instance_valid(_active_doors[i]):
			_active_doors.remove_at(i)
	if _portal_cd > 0.0 or _transitioning or _player == null:
		return
	for door: InteriorDoor in _active_doors:
		if door.get_overlapping_bodies().has(_player):
			_on_door_entered(door)
			return


# --- Interior portal flow (threaded load, far-origin interiors) ---

func _on_door_entered(door: InteriorDoor) -> void:
	if _portal_cd > 0.0 or _transitioning:
		return
	if door.interior_path != "":
		_enter_interior(door)
	else:
		_exit_interior()


func _enter_interior(door: InteriorDoor) -> void:
	_return_pos = _player.global_position
	_return_yaw = _player.mesh_pivot.rotation.y
	_transitioning = true
	_pending_path = door.interior_path
	_pending_entry = door.entry_position
	ResourceLoader.load_threaded_request(door.interior_path)


func _poll_interior_load() -> void:
	if not _transitioning or _pending_path == "":
		return
	var status: int = ResourceLoader.load_threaded_get_status(_pending_path)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var scene := ResourceLoader.load_threaded_get(_pending_path) as PackedScene
		var was_club_path: bool = _pending_path.contains("club")
		_pending_path = ""
		_transitioning = false
		if scene == null:
			push_warning("CitySlice: interior scene failed to instantiate")
			return
		_interior_instance = scene.instantiate() as Node3D
		_interior_instance.position = INTERIOR_ORIGIN
		add_child(_interior_instance)
		_connect_doors(_interior_instance)
		_player.global_position = INTERIOR_ORIGIN + _pending_entry
		_player.velocity = Vector3.ZERO
		_player.mesh_pivot.rotation.y = 0.0
		_player.set_meta("in_interior", true) # M7 hide state: indoors decays heat fast
		if was_club_path:
			WorldDirector.on_player_entered_club() # M8 fight-club encounter hook
		_portal_cd = 1.0
		print("City: entered interior at ", _player.global_position)
	elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		push_warning("CitySlice: interior load failed for %s" % _pending_path)
		_pending_path = ""
		_transitioning = false


func _exit_interior() -> void:
	if _interior_instance != null:
		_interior_instance.queue_free()
		_interior_instance = null
	_player.global_position = _return_pos
	_player.velocity = Vector3.ZERO
	_player.mesh_pivot.rotation.y = _return_yaw
	_player.set_meta("in_interior", false)
	_portal_cd = 1.0
	print("City: exited interior, back at ", _return_pos)


# --- HUD ---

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
	# M6 GRADE baseline (tentative winner pending owner pick): muted gritty grade + aerial depth.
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


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(8.0, 8.0)
	layer.add_child(_hud)
	var help := Label.new()
	help.position = Vector2(8.0, 38.0)
	help.text = "Fly the slice: North=Market, East=Rail Yard, West=generic, South=Club district. Doors: Apartment/Office (Market), Lab (West), Club (South).\nJ/K/L/U/I abilities | N/Back grab | Shift cruise (streaming caps speed at borders) | F6 +1000 XP | F4/F5 plot debug, F8/F9 director save/load"
	layer.add_child(help)
	_deny_label = Label.new()
	_deny_label.position = Vector2(8.0, 84.0)
	_deny_label.modulate = Color(1.0, 0.45, 0.4)
	_deny_label.visible = false
	_deny_label.add_theme_font_size_override("font_size", 20)
	layer.add_child(_deny_label)
