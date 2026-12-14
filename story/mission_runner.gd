class_name MissionRunner
extends Node
## Sprint 11 (M10): executes MissionDef steps against the live scene.
## Kinds: reach zone (Area3D), defeat enemies (factory spawns), talk (NPC proximity +
## interact-advanced dialogue), collect clue (LoreClue signal), choose (keys 1/2 or
## joypad X/Y -> reputation delta). Each completed step: flag + reputation + flashback +
## checkpoint meta + autosave. Scene builders call setup() with HUD labels then start_mission().

signal mission_completed(def: MissionDef)
signal step_changed(step_index: int)

var _def: MissionDef
var _step_idx: int = -1
var _player: PlayerController
var _parent: Node
var _objective_label: Label
var _flash_label: Label
var _flash_t: float = 0.0
var _zone: Area3D
var _targets: Array = []
var _dialogue_idx: int = 0
var _choice_active: bool = false
var _finished_def: MissionDef


func setup(parent: Node, objective_label: Label, flash_label: Label) -> void:
	_parent = parent
	_objective_label = objective_label
	_flash_label = flash_label


func start_mission(def: MissionDef) -> void:
	_def = def
	_step_idx = -1
	_next_step()


func get_current_step_index() -> int:
	return _step_idx


func get_current_def_id() -> StringName:
	return _def.id if _def != null else &""


func _current_step() -> MissionStepDef:
	if _def == null or _step_idx < 0 or _step_idx >= _def.steps.size():
		return null
	return _def.steps[_step_idx]


func _resolve_player() -> void:
	if _player == null:
		_player = GameState.get_first_player() as PlayerController


func _process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_label != null:
			var a: float = clampf(_flash_t / 1.5, 0.0, 1.0)
			_flash_label.modulate = Color(1.0, 1.0, 1.0, a)
			_flash_label.visible = _flash_t > 0.0
	_resolve_player()
	var step: MissionStepDef = _current_step()
	if step == null or _player == null:
		return
	if _player.intent.interact_pressed and not _choice_active:
		_on_interact(step)


func _unhandled_input(event: InputEvent) -> void:
	if not _choice_active:
		return
	var step: MissionStepDef = _current_step()
	if step == null:
		return
	var chosen: int = -1
	var key := event as InputEventKey
	if key != null and key.pressed:
		if key.physical_keycode == KEY_1:
			chosen = 0
		elif key.physical_keycode == KEY_2:
			chosen = 1
	var pad := event as InputEventJoypadButton
	if pad != null and pad.pressed:
		if pad.button_index == JOY_BUTTON_X:
			chosen = 0
		elif pad.button_index == JOY_BUTTON_Y:
			chosen = 1
	if chosen >= 0 and chosen < step.choice_reputation.size():
		_choice_active = false
		GameState.add_reputation(step.choice_reputation[chosen])
		print("Mission choice: ", step.choice_options[chosen] if chosen < step.choice_options.size() else "?", " (reputation ", GameState.reputation, ")")
		_complete_step()


func _on_interact(step: MissionStepDef) -> void:
	if _dialogue_idx < step.dialogue.size():
		_dialogue_idx += 1
		_refresh_step_text()
		return
	if step.objective_kind == MissionStepDef.OBJ_TALK_NPC:
		var npc: NPCActor = _find_npc(step.npc_id)
		if npc != null and _player.global_position.distance_to(npc.global_position) < 4.0:
			_complete_step()


func _next_step() -> void:
	_clear_step()
	_step_idx += 1
	if _def == null or _step_idx >= _def.steps.size():
		_finish_mission()
		return
	var step: MissionStepDef = _def.steps[_step_idx]
	_dialogue_idx = 0
	_resolve_player()
	if _player != null:
		_player.set_meta("respawn_override", _player.global_position) # checkpoint per step
	step_changed.emit(_step_idx)
	print("Mission %s step %d: %s" % [String(_def.id), _step_idx, step.text])
	match step.objective_kind:
		MissionStepDef.OBJ_REACH_ZONE:
			_make_zone(step)
		MissionStepDef.OBJ_DEFEAT_ENEMIES:
			_spawn_step_enemies(step)
		MissionStepDef.OBJ_TALK_NPC:
			_ensure_npc(step)
		MissionStepDef.OBJ_COLLECT_CLUE:
			_ensure_clue(step)
		MissionStepDef.OBJ_CHOOSE:
			_choice_active = true
	_refresh_step_text()


func _complete_step() -> void:
	var step: MissionStepDef = _current_step()
	if step == null:
		return
	if step.complete_flag != &"":
		GameState.set_flag(step.complete_flag, true)
	if step.reputation_delta != 0.0:
		GameState.add_reputation(step.reputation_delta)
	if step.flashback_text != "":
		_show_flashback(step.flashback_text)
	print("Mission step complete: ", step.text, " (rep ", GameState.reputation, ")")
	SaveSystem.autosave() # checkpoint autosave per step (Specs §11)
	_next_step()


func _finish_mission() -> void:
	_finished_def = _def
	_def = null
	_step_idx = -1
	if _objective_label != null:
		_objective_label.text = "Mission complete."
	print("Mission complete: ", String(_finished_def.id) if _finished_def != null else "?")
	mission_completed.emit(_finished_def)
	_finished_def = null


func _refresh_step_text() -> void:
	var step: MissionStepDef = _current_step()
	if step == null or _objective_label == null:
		return
	var text: String = step.text
	if _dialogue_idx < step.dialogue.size():
		text += "\n— " + step.dialogue[_dialogue_idx] + "   [E] next"
	elif step.objective_kind == MissionStepDef.OBJ_TALK_NPC:
		text += "\nSpeak with %s [E]" % step.npc_name
	if _choice_active and step.choice_options.size() >= 2:
		text += "\n[1] %s    [2] %s" % [step.choice_options[0], step.choice_options[1]]
	_objective_label.text = text


func _show_flashback(text: String) -> void:
	if _flash_label == null:
		return
	_flash_label.text = text
	_flash_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_flash_label.visible = true
	_flash_t = 4.0
	print("FLASHBACK: ", text)


func _make_zone(step: MissionStepDef) -> void:
	_zone = Area3D.new()
	_zone.collision_layer = 0
	_zone.collision_mask = 2
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = step.zone_radius
	shape.shape = sphere
	_zone.add_child(shape)
	_zone.body_entered.connect(_on_zone_body)
	_spawn_parent().add_child(_zone) # add first (probe-caught): global_position pre-tree errors
	_zone.global_position = step.zone_position
	# Ground-projected marker ring so the objective reads at a glance.
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = step.zone_radius * 0.88
	torus.outer_radius = step.zone_radius
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.35, 0.9, 1.0, 0.55)
	torus.material = mat
	ring.mesh = torus
	ring.position = Vector3(step.zone_position.x, maxf(step.zone_position.y - step.zone_radius + 0.4, 0.15), step.zone_position.z)
	ring.name = "ZoneRing"
	_spawn_parent().add_child(ring)
	_targets.append(ring)


func _on_zone_body(body: Node3D) -> void:
	_resolve_player()
	if body == _player:
		var step: MissionStepDef = _current_step()
		if step != null and step.objective_kind == MissionStepDef.OBJ_REACH_ZONE:
			_complete_step()


func _spawn_step_enemies(step: MissionStepDef) -> void:
	var def: EnemyDef = EnemyFactory.load_def(step.enemy_def_id)
	if def == null:
		push_warning("MissionRunner: missing enemy def " + String(step.enemy_def_id))
		_complete_step()
		return
	for i in step.enemy_count:
		var pos: Vector3 = _ground_ring_pos(step.zone_position, 6.0 + float(i) * 2.5)
		var actor: EnemyActor = EnemyFactory.make_enemy(def, pos)
		_spawn_parent().add_child(actor)
		actor.died.connect(_on_target_done)
		_targets.append(actor)


func _on_target_done(target: Object) -> void:
	_targets.erase(target)
	if _targets.is_empty():
		var step: MissionStepDef = _current_step()
		if step != null and step.objective_kind == MissionStepDef.OBJ_DEFEAT_ENEMIES:
			_complete_step()


func _ensure_npc(step: MissionStepDef) -> void:
	if _find_npc(step.npc_id) != null:
		return
	var npc := NPCActor.new()
	npc.npc_id = step.npc_id
	npc.display_name = step.npc_name
	npc.tint = Color(0.62, 0.52, 0.42)
	npc.position = step.zone_position
	_spawn_parent().add_child(npc)
	_targets.append(npc)


func _find_npc(id: StringName) -> NPCActor:
	for found: Node in get_tree().get_nodes_in_group("npcs"):
		var npc := found as NPCActor
		if npc != null and npc.npc_id == id:
			return npc
	return null


func _ensure_clue(step: MissionStepDef) -> void:
	var clue: LoreClue = null
	for found: Node in get_tree().get_nodes_in_group("lore_clues"):
		var candidate := found as LoreClue
		if candidate != null and candidate.clue_id == step.clue_id:
			clue = candidate
			break
	if clue == null:
		clue = LoreClue.new()
		clue.clue_id = step.clue_id
		clue.clue_text = "Evidence trail: " + String(step.clue_id)
		clue.position = step.zone_position
		_spawn_parent().add_child(clue)
	_targets.append(clue)
	if not clue.collected.is_connected(_on_clue_collected):
		clue.collected.connect(_on_clue_collected)


func _on_clue_collected(_clue: LoreClue) -> void:
	var step: MissionStepDef = _current_step()
	if step != null and step.objective_kind == MissionStepDef.OBJ_COLLECT_CLUE:
		_complete_step()


func _clear_step() -> void:
	_choice_active = false
	if _zone != null and is_instance_valid(_zone):
		_zone.queue_free()
	_zone = null
	for target: Object in _targets:
		if is_instance_valid(target):
			(target as Node).queue_free()
	_targets.clear()


func _ground_ring_pos(center: Vector3, radius: float) -> Vector3:
	var angle: float = randf() * TAU
	var flat: Vector3 = center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
	var params := PhysicsRayQueryParameters3D.create(flat + Vector3.UP * 30.0, flat + Vector3.DOWN * 40.0, 1)
	var result: Dictionary = get_tree().root.get_world_3d().direct_space_state.intersect_ray(params)
	if result.is_empty():
		return flat + Vector3.UP * 0.3
	return (result["position"] as Vector3) + Vector3.UP * 0.2


func _spawn_parent() -> Node:
	if _player != null and _player.get_parent() != null:
		return _player.get_parent()
	if _parent != null:
		return _parent
	return get_tree().root
