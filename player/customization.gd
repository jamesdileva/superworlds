class_name Customization
extends Node
## Sprint 11 (M10, Specs §10): appearance state + visuals on the owner's MeshPivot.
## One skeleton for all bodies (scale variants only); costume = color schemes, purely
## cosmetic (power comes from levels/abilities). Input cycles gate behind `input_enabled`
## (mirror room always on; opening-mission panel toggles it) so gameplay keys never clash.

signal changed

const BODY_COUNT: int = 3
const FACE_COUNT: int = 4
const HAIR_STYLE_COUNT: int = 4 # index 3 = none
const HAIR_COLOR_COUNT: int = 4
const COSTUME_COUNT: int = 4
const PRONOUNS: Array[String] = ["she/her", "he/him", "they/them"]
const SKIN_TONES: Array[Color] = [Color(0.92, 0.72, 0.58), Color(0.78, 0.56, 0.42), Color(0.55, 0.38, 0.26), Color(0.34, 0.22, 0.15)]
const HAIR_COLORS: Array[Color] = [Color(0.16, 0.1, 0.07), Color(0.45, 0.3, 0.16), Color(0.75, 0.72, 0.68), Color(0.65, 0.25, 0.2)]
const COSTUMES: Array = [ # [primary, secondary]
	[Color(0.85, 0.45, 0.15), Color(0.16, 0.15, 0.18)],
	[Color(0.25, 0.45, 0.75), Color(0.85, 0.82, 0.7)],
	[Color(0.3, 0.55, 0.4), Color(0.2, 0.18, 0.2)],
	[Color(0.62, 0.2, 0.35), Color(0.85, 0.8, 0.75)],
]
const BODY_SCALES: Array[Vector3] = [Vector3(0.92, 0.96, 0.92), Vector3(1.0, 1.0, 1.0), Vector3(1.08, 1.04, 1.08)]

var character_name: String = "Rook"
var pronouns_idx: int = 2
var body_idx: int = 1
var face_idx: int = 0
var hair_style_idx: int = 0
var hair_color_idx: int = 0
var costume_idx: int = 0
var cape_on: bool = true
var mask_on: bool = false
var input_enabled: bool = false

var _pivot: Node3D
var _heads: Array[MeshInstance3D] = []
var _hairs: Array[MeshInstance3D] = []
var _hair_mats: Array[StandardMaterial3D] = []
var _cape: MeshInstance3D
var _mask: MeshInstance3D
var _body_mat: StandardMaterial3D
var _accent_mat: StandardMaterial3D
var _cape_mat: StandardMaterial3D


func _ready() -> void:
	var parent := get_parent() as Node3D
	if parent == null:
		return
	_pivot = parent.get_node_or_null("MeshPivot") as Node3D
	if _pivot == null:
		return
	_build_visuals()
	_apply()


func cycle_body() -> void:
	body_idx = (body_idx + 1) % BODY_COUNT
	_apply()
	changed.emit()


func cycle_face() -> void:
	face_idx = (face_idx + 1) % FACE_COUNT
	_apply()
	changed.emit()


func cycle_hair_style() -> void:
	hair_style_idx = (hair_style_idx + 1) % HAIR_STYLE_COUNT
	_apply()
	changed.emit()


func cycle_hair_color() -> void:
	hair_color_idx = (hair_color_idx + 1) % HAIR_COLOR_COUNT
	_apply()
	changed.emit()


func cycle_costume() -> void:
	costume_idx = (costume_idx + 1) % COSTUME_COUNT
	_apply()
	changed.emit()


func cycle_pronouns() -> void:
	pronouns_idx = (pronouns_idx + 1) % PRONOUNS.size()
	changed.emit()


func toggle_cape() -> void:
	cape_on = not cape_on
	_apply()
	changed.emit()


func toggle_mask() -> void:
	mask_on = not mask_on
	_apply()
	changed.emit()


func set_character_name(raw: String) -> void: # NOT set_name(): Node.set_name(StringName) owns that name
	var cleaned: String = raw.strip_edges().left(24)
	if cleaned.is_empty():
		return
	character_name = cleaned
	changed.emit()


func get_summary_text() -> String:
	return "%s (%s) | Body %d | Face %d | Hair %d/%d | Costume %d | Cape %s | Mask %s" % [
		character_name, PRONOUNS[pronouns_idx], body_idx + 1, face_idx + 1,
		hair_style_idx + 1, hair_color_idx + 1, costume_idx + 1,
		"on" if cape_on else "off", "on" if mask_on else "off",
	]


func to_dict() -> Dictionary:
	return {
		"name": character_name, "pronouns": pronouns_idx, "body": body_idx, "face": face_idx,
		"hair_style": hair_style_idx, "hair_color": hair_color_idx, "costume": costume_idx,
		"cape": cape_on, "mask": mask_on,
	}


func from_dict(data: Dictionary) -> void:
	character_name = String(data.get("name", character_name)).strip_edges().left(24)
	if character_name.is_empty():
		character_name = "Rook"
	pronouns_idx = clampi(int(data.get("pronouns", pronouns_idx)), 0, PRONOUNS.size() - 1)
	body_idx = clampi(int(data.get("body", body_idx)), 0, BODY_COUNT - 1)
	face_idx = clampi(int(data.get("face", face_idx)), 0, FACE_COUNT - 1)
	hair_style_idx = clampi(int(data.get("hair_style", hair_style_idx)), 0, HAIR_STYLE_COUNT - 1)
	hair_color_idx = clampi(int(data.get("hair_color", hair_color_idx)), 0, HAIR_COLOR_COUNT - 1)
	costume_idx = clampi(int(data.get("costume", costume_idx)), 0, COSTUME_COUNT - 1)
	cape_on = bool(data.get("cape", cape_on))
	mask_on = bool(data.get("mask", mask_on))
	_apply()
	changed.emit()


func save_to_file(path: String = "user://customization.json") -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"version": 1, "customization": to_dict()}, "\t"))
	file.close()
	return true


func load_from_file(path: String = "user://customization.json") -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed as Dictionary
	if int(data.get("version", 0)) != 1:
		return false
	from_dict(data.get("customization", {}) as Dictionary)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_B:
			cycle_body()
		KEY_G:
			cycle_face()
		KEY_H:
			cycle_hair_style()
		KEY_J:
			cycle_hair_color()
		KEY_C:
			cycle_costume()
		KEY_P:
			cycle_pronouns()
		KEY_M:
			toggle_mask()
		KEY_N:
			toggle_cape()


func _apply() -> void:
	if _pivot == null:
		return
	_pivot.scale = BODY_SCALES[body_idx]
	for i in _heads.size():
		_heads[i].visible = i == face_idx
	for i in _hairs.size():
		_hairs[i].visible = i == hair_style_idx
	for mat: StandardMaterial3D in _hair_mats:
		mat.albedo_color = HAIR_COLORS[hair_color_idx]
	if _cape != null:
		_cape.visible = cape_on
	if _mask != null:
		_mask.visible = mask_on
	var scheme: Array = COSTUMES[costume_idx] as Array
	if _body_mat != null:
		_body_mat.albedo_color = scheme[0] as Color
	if _accent_mat != null:
		_accent_mat.albedo_color = scheme[1] as Color
	if _cape_mat != null:
		_cape_mat.albedo_color = (scheme[1] as Color).darkened(0.25)


func _build_visuals() -> void:
	_body_mat = StandardMaterial3D.new()
	_accent_mat = StandardMaterial3D.new()
	_cape_mat = StandardMaterial3D.new()
	var body_mesh := _pivot.get_node_or_null("BodyMesh") as MeshInstance3D
	if body_mesh != null:
		body_mesh.material_override = _body_mat
	var nose := _pivot.get_node_or_null("Nose") as MeshInstance3D
	if nose != null:
		nose.material_override = _accent_mat
	# Head variants (skin tones double as face variety at blockout fidelity).
	var head_sizes: Array[Vector3] = [Vector3(0.42, 0.5, 0.44), Vector3(0.38, 0.54, 0.4), Vector3(0.46, 0.46, 0.48), Vector3(0.4, 0.44, 0.42)]
	for i in FACE_COUNT:
		var head := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = head_sizes[i]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = SKIN_TONES[i]
		bm.material = mat
		head.mesh = bm
		head.position = Vector3(0.0, 1.62, 0.0)
		_pivot.add_child(head)
		_heads.append(head)
	# Hair variants (style 3 = none: all hidden).
	for style in 3:
		var hair_mat := StandardMaterial3D.new()
		_hair_mats.append(hair_mat)
		var hair := MeshInstance3D.new()
		if style == 0: # flat top
			var bm2 := BoxMesh.new()
			bm2.size = Vector3(0.46, 0.12, 0.48)
			bm2.material = hair_mat
			hair.mesh = bm2
			hair.position = Vector3(0.0, 1.92, 0.0)
		elif style == 1: # bun
			var sm := SphereMesh.new()
			sm.radius = 0.17
			sm.height = 0.34
			sm.material = hair_mat
			hair.mesh = sm
			hair.position = Vector3(0.0, 1.95, 0.2)
		else: # mohawk
			var bm3 := BoxMesh.new()
			bm3.size = Vector3(0.1, 0.34, 0.5)
			bm3.material = hair_mat
			hair.mesh = bm3
			hair.position = Vector3(0.0, 2.02, 0.0)
		_pivot.add_child(hair)
		_hairs.append(hair)
	_cape = MeshInstance3D.new()
	var cape_mesh := BoxMesh.new()
	cape_mesh.size = Vector3(0.72, 1.15, 0.06)
	cape_mesh.material = _cape_mat
	_cape.mesh = cape_mesh
	_cape.position = Vector3(0.0, 0.95, 0.34)
	_cape.rotation_degrees = Vector3(10.0, 0.0, 0.0)
	_pivot.add_child(_cape)
	_mask = MeshInstance3D.new()
	var mask_mesh := BoxMesh.new()
	mask_mesh.size = Vector3(0.44, 0.3, 0.08)
	var mask_mat := StandardMaterial3D.new()
	mask_mat.albedo_color = Color(0.12, 0.12, 0.14)
	mask_mesh.material = mask_mat
	_mask.mesh = mask_mesh
	_mask.position = Vector3(0.0, 1.6, -0.26)
	_pivot.add_child(_mask)
