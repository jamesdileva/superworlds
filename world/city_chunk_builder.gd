class_name CityChunkBuilder
extends RefCounted
## Sprint 06 (M5, Specs §7): seeded blockout builder for district chunks + interiors.
## Output nodes get packed to `.tscn` files by a throwaway generator; the streamer then
## thread-loads real scenes and M6 art can swap meshes inside these builders freely.
## Local chunk space: x/z in [0,100], ground top at y=0, roads cross at the center bands.

const KIND_RUINED: int = 0
const KIND_MARKET: int = 1
const KIND_RAIL: int = 2
const KIND_GENERIC: int = 3
const KIND_CLUB: int = 4

const INT_CLUB: int = 0
const INT_APARTMENT: int = 1
const INT_LAB: int = 2

const DOOR_SCRIPT: GDScript = preload("res://world/interior_door.gd")
const CROWD_SCRIPT: GDScript = preload("res://world/crowd_lite.gd")

## M6 look direction LOCKED by owner (2026-12-13): INK exteriors / GRADE interiors.
## Inverted-hull outlines apply to city exteriors only; interiors stay outline-free
## (grade via the shared WorldEnvironment). See docs/style-guide.md Decision.
const USE_OUTLINES: bool = true

const CHUNK: float = 100.0


static func build_chunk(kind: int, seed_value: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var root := Node3D.new()
	root.name = "Chunk"

	# M7 respawn point at the junction corner (persistent group survives packing).
	var marker := Marker3D.new()
	marker.name = "RespawnPoint"
	marker.position = Vector3(40.0, 0.5, 40.0)
	marker.add_to_group("respawn_points", true)
	root.add_child(marker)

	var ground_color := Color(0.34, 0.34, 0.36)
	match kind:
		KIND_RUINED:
			ground_color = Color(0.4, 0.36, 0.32)
		KIND_RAIL:
			ground_color = Color(0.3, 0.29, 0.28)
	_box(root, Vector3(CHUNK, 1.0, CHUNK), Vector3(50.0, -0.5, 50.0), _mat(ground_color))
	# Road cross (center bands)
	var road_mat: Material = _mat(Color(0.16, 0.16, 0.18))
	_box(root, Vector3(CHUNK, 0.08, 12.0), Vector3(50.0, 0.04, 50.0), road_mat, Vector3.ZERO, false)
	_box(root, Vector3(12.0, 0.08, CHUNK), Vector3(50.0, 0.04, 50.0), road_mat, Vector3.ZERO, false)

	match kind:
		KIND_RUINED:
			_build_ruined(root, rng)
		KIND_MARKET:
			_build_market(root, rng)
		KIND_RAIL:
			_build_rail(root, rng)
		KIND_GENERIC:
			_build_generic(root, rng)
		KIND_CLUB:
			_build_club_district(root, rng)
	return root


static func build_interior(kind: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Interior"
	var wall_mat: Material = _mat(Color(0.45, 0.42, 0.4))
	_box(root, Vector3(20.0, 0.5, 16.0), Vector3(0.0, -0.25, 0.0), _mat(Color(0.3, 0.27, 0.25))) # floor top y=0
	_box(root, Vector3(20.0, 5.0, 0.6), Vector3(0.0, 2.5, -8.0), wall_mat) # back
	_box(root, Vector3(0.6, 5.0, 16.0), Vector3(-10.0, 2.5, 0.0), wall_mat) # left
	_box(root, Vector3(0.6, 5.0, 16.0), Vector3(10.0, 2.5, 0.0), wall_mat) # right
	_box(root, Vector3(20.0, 0.5, 16.0), Vector3(0.0, 5.2, 0.0), wall_mat) # ceiling
	# Front wall with entry gap at center (x -1.5..1.5)
	_box(root, Vector3(8.5, 5.0, 0.6), Vector3(-5.75, 2.5, 8.0), wall_mat)
	_box(root, Vector3(8.5, 5.0, 0.6), Vector3(5.75, 2.5, 8.0), wall_mat)
	_box(root, Vector3(3.0, 2.2, 0.6), Vector3(0.0, 3.9, 8.0), wall_mat) # lintel over gap
	match kind:
		INT_CLUB:
			_build_club_interior(root)
		INT_APARTMENT:
			_build_apartment_interior(root)
		INT_LAB:
			_build_lab_interior(root)
	# Exit door just inside the entry gap (entry doors spawn near here).
	# GRADE-interior rule: no outline on the interior door host (exteriors only).
	_door(root, Vector3(0.0, 0.0, 7.4), Vector3(0.0, 0.0, -1.0), "", Vector3.ZERO, Color(0.2, 0.35, 0.4), false)
	return root


# --- District builders ---

static func _slots(rng: RandomNumberGenerator, fill_prob: float) -> Array[Vector3]:
	var slots: Array[Vector3] = []
	for ix in 4:
		for iz in 4:
			if rng.randf() > fill_prob:
				continue
			slots.append(Vector3(12.5 + float(ix) * 25.0, 0.0, 12.5 + float(iz) * 25.0))
	return slots


static func _building(parent: Node3D, pos: Vector3, size: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var body_node: Node3D = _box(parent, size, pos + Vector3(0.0, size.y * 0.5, 0.0), _mat(color), rot_deg)
	if USE_OUTLINES:
		_add_outline_child(body_node)
	# Roof slab + rooftop unit for silhouette breakup
	_box(parent, Vector3(size.x * 0.94, 0.25, size.z * 0.94), pos + Vector3(0.0, size.y + 0.12, 0.0), _mat(color.darkened(0.3)), rot_deg, false)


static func _build_ruined(root: Node3D, rng: RandomNumberGenerator) -> void:
	for slot: Vector3 in _slots(rng, 0.55):
		var h: float = rng.randf_range(2.0, 8.0)
		var tilt := Vector3(rng.randf_range(-4.0, 4.0), 0.0, rng.randf_range(-4.0, 4.0))
		_building(root, slot, Vector3(rng.randf_range(7.0, 11.0), h, rng.randf_range(6.0, 10.0)), Color(0.42, 0.38, 0.34).lightened(rng.randf_range(0.0, 0.08)), tilt)
	# Crater + rubble scatter + broken columns
	var crater := MeshInstance3D.new()
	var crater_mesh := CylinderMesh.new()
	crater_mesh.top_radius = 6.0
	crater_mesh.bottom_radius = 6.0
	crater_mesh.height = 0.12
	crater_mesh.material = _mat(Color(0.16, 0.14, 0.12))
	crater.mesh = crater_mesh
	crater.position = Vector3(30.0, 0.06, 30.0)
	root.add_child(crater)
	for i in 26:
		var s: float = rng.randf_range(0.6, 2.2)
		_box(root, Vector3(s, s * 0.7, s), Vector3(rng.randf_range(4.0, 96.0), s * 0.35, rng.randf_range(4.0, 96.0)), _mat(Color(0.38, 0.34, 0.3)), Vector3(0.0, rng.randf_range(0.0, 180.0), 0.0), false)
	for i in 5:
		var col := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.5
		cm.bottom_radius = 0.5
		cm.height = rng.randf_range(2.0, 5.0)
		cm.material = _mat(Color(0.5, 0.47, 0.42))
		col.mesh = cm
		col.position = Vector3(rng.randf_range(10.0, 90.0), cm.height * 0.5, rng.randf_range(10.0, 90.0))
		col.rotation_degrees = Vector3(rng.randf_range(-8.0, 8.0), 0.0, rng.randf_range(-8.0, 8.0))
		root.add_child(col)
	_crowd(root, [Vector3(20, 0, 20), Vector3(80, 0, 20), Vector3(80, 0, 80), Vector3(20, 0, 80)], 1.1, false, Color(0.6, 0.5, 0.4))


static func _build_market(root: Node3D, rng: RandomNumberGenerator) -> void:
	var awning_colors: Array[Color] = [Color(0.8, 0.3, 0.25), Color(0.25, 0.55, 0.75), Color(0.85, 0.65, 0.2), Color(0.35, 0.7, 0.4)]
	for slot: Vector3 in _slots(rng, 0.8):
		var size := Vector3(rng.randf_range(8.0, 12.0), rng.randf_range(3.0, 6.5), rng.randf_range(7.0, 10.0))
		_building(root, slot, size, Color(0.62, 0.54, 0.44).lightened(rng.randf_range(0.0, 0.1)))
		var awn := MeshInstance3D.new()
		var awn_mesh := BoxMesh.new()
		awn_mesh.size = Vector3(size.x * 0.8, 0.08, 2.0)
		awn_mesh.material = _mat(awning_colors[rng.randi_range(0, 3)])
		awn.mesh = awn_mesh
		awn.position = slot + Vector3(0.0, 2.3, size.z * 0.5 + 0.9)
		awn.rotation_degrees = Vector3(-24.0, 0.0, 0.0)
		root.add_child(awn)
	for i in 6: # market stalls along the road edges
		var stall_pos := Vector3(38.0 + float(i) * 4.0, 0.0, 60.0) if i < 3 else Vector3(60.0, 0.0, 30.0 + float(i - 3) * 9.0)
		_box(root, Vector3(2.4, 1.1, 1.6), stall_pos + Vector3(0.0, 0.55, 0.0), _mat(awning_colors[i % 4]))
		_box(root, Vector3(2.8, 0.1, 2.0), stall_pos + Vector3(0.0, 2.1, 0.0), _mat(awning_colors[(i + 1) % 4]), Vector3.ZERO, false)
	_door(root, Vector3(30.0, 0.0, 40.0), Vector3(0.0, 0.0, 1.0), "res://world/interiors/interior_apartment.tscn", Vector3(0.0, 0.4, 5.5), Color(0.3, 0.45, 0.55))
	_door(root, Vector3(70.0, 0.0, 40.0), Vector3(0.0, 0.0, 1.0), "res://world/interiors/interior_apartment.tscn", Vector3(5.0, 0.4, 1.0), Color(0.45, 0.4, 0.3))
	_add_crowd_set(root, rng, 6, 1.4)
	_car(root, [Vector3(6, 0, 47), Vector3(94, 0, 47), Vector3(94, 0, 53), Vector3(6, 0, 53)], 7.0, Color(0.6, 0.25, 0.2))
	_car(root, [Vector3(47, 0, 94), Vector3(47, 0, 6), Vector3(53, 0, 6), Vector3(53, 0, 94)], 6.0, Color(0.25, 0.4, 0.65))


static func _build_rail(root: Node3D, rng: RandomNumberGenerator) -> void:
	# Warehouse + gantry frames
	_building(root, Vector3(24.0, 0.0, 24.0), Vector3(26.0, 7.0, 12.0), Color(0.45, 0.42, 0.38))
	for gx in [20.0, 50.0, 80.0]:
		_box(root, Vector3(0.8, 9.0, 0.8), Vector3(gx - 6.0, 4.5, 70.0), _mat(Color(0.35, 0.33, 0.3)))
		_box(root, Vector3(0.8, 9.0, 0.8), Vector3(gx + 6.0, 4.5, 70.0), _mat(Color(0.35, 0.33, 0.3)))
		_box(root, Vector3(13.0, 0.8, 0.8), Vector3(gx, 9.0, 70.0), _mat(Color(0.35, 0.33, 0.3)))
	# Container stacks
	var container_colors: Array[Color] = [Color(0.7, 0.3, 0.2), Color(0.2, 0.45, 0.7), Color(0.3, 0.6, 0.35), Color(0.8, 0.6, 0.2)]
	for i in 10:
		var base := Vector3(rng.randf_range(8.0, 30.0), 0.0, rng.randf_range(30.0, 44.0)) if i < 5 else Vector3(rng.randf_range(60.0, 90.0), 0.0, rng.randf_range(25.0, 45.0))
		var col: Color = container_colors[rng.randi_range(0, 3)]
		_box(root, Vector3(6.0, 2.6, 2.4), base + Vector3(0.0, 1.3, 0.0), _mat(col), Vector3(0.0, rng.randf_range(-8.0, 8.0), 0.0))
		if rng.randf() > 0.5:
			_box(root, Vector3(6.0, 2.6, 2.4), base + Vector3(0.0, 3.9, 0.0), _mat(col.darkened(0.15)), Vector3(0.0, rng.randf_range(-8.0, 8.0), 0.0))
	# Rails along the center road band + ties as one MultiMesh
	for rail_x in [49.2, 50.8]:
		_box(root, Vector3(0.22, 0.14, CHUNK), Vector3(rail_x, 0.12, 50.0), _mat(Color(0.55, 0.55, 0.58)), Vector3.ZERO, false)
	var ties_mm := MultiMesh.new()
	ties_mm.transform_format = MultiMesh.TRANSFORM_3D
	ties_mm.mesh = _box_mesh(Vector3(2.4, 0.08, 0.55), _mat(Color(0.3, 0.22, 0.16)))
	ties_mm.instance_count = 60
	for i in 60:
		ties_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(50.0, 0.05, 1.0 + float(i) * 1.65)))
	var ties := MultiMeshInstance3D.new()
	ties.multimesh = ties_mm
	root.add_child(ties)
	_add_crowd_set(root, rng, 3, 1.2)


static func _build_generic(root: Node3D, rng: RandomNumberGenerator) -> void:
	for slot: Vector3 in _slots(rng, 0.75):
		var size := Vector3(rng.randf_range(8.0, 13.0), rng.randf_range(9.0, 26.0), rng.randf_range(8.0, 12.0))
		_building(root, slot, size, Color(0.5, 0.5, 0.55).lightened(rng.randf_range(0.0, 0.12)))
	_door(root, Vector3(70.0, 0.0, 60.0), Vector3(0.0, 0.0, -1.0), "res://world/interiors/interior_lab.tscn", Vector3(0.0, 0.4, 5.5), Color(0.3, 0.5, 0.45))
	_add_crowd_set(root, rng, 4, 1.3)
	_car(root, [Vector3(6, 0, 53), Vector3(94, 0, 53), Vector3(94, 0, 47), Vector3(6, 0, 47)], 7.5, Color(0.55, 0.55, 0.58))


static func _build_club_district(root: Node3D, rng: RandomNumberGenerator) -> void:
	for slot: Vector3 in _slots(rng, 0.6):
		var size := Vector3(rng.randf_range(8.0, 12.0), rng.randf_range(3.0, 8.0), rng.randf_range(7.0, 10.0))
		_building(root, slot, size, Color(0.48, 0.4, 0.5).lightened(rng.randf_range(0.0, 0.08)))
	# Club facade + neon sign at the south-center slot, door facing the road (+z? road band at z=50)
	_building(root, Vector3(50.0, 0.0, 30.0), Vector3(16.0, 7.0, 10.0), Color(0.3, 0.22, 0.32))
	var sign := MeshInstance3D.new()
	var sign_mesh := BoxMesh.new()
	sign_mesh.size = Vector3(10.0, 1.4, 0.3)
	var sign_mat := StandardMaterial3D.new()
	sign_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sign_mat.albedo_color = Color(1.0, 0.3, 0.75)
	sign_mesh.material = sign_mat
	sign.mesh = sign_mesh
	sign.position = Vector3(50.0, 5.2, 35.3)
	root.add_child(sign)
	_door(root, Vector3(50.0, 0.0, 35.6), Vector3(0.0, 0.0, 1.0), "res://world/interiors/interior_club.tscn", Vector3(0.0, 0.4, 5.5), Color(0.55, 0.2, 0.45))
	_add_crowd_set(root, rng, 4, 1.5)


# --- Interiors ---

static func _build_club_interior(root: Node3D) -> void:
	var ring := MeshInstance3D.new()
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 4.0
	ring_mesh.bottom_radius = 4.0
	ring_mesh.height = 0.5
	ring_mesh.material = _mat(Color(0.5, 0.16, 0.2))
	ring.mesh = ring_mesh
	ring.position = Vector3(0.0, 0.25, -2.0)
	root.add_child(ring)
	for i in 8: # ring posts
		var a: float = TAU * float(i) / 8.0
		_box(root, Vector3(0.25, 3.4, 0.25), Vector3(cos(a) * 5.2, 1.7, -2.0 + sin(a) * 5.2), _mat(Color(0.6, 0.55, 0.5)), Vector3.ZERO, false)
	_box(root, Vector3(6.0, 1.1, 1.0), Vector3(-6.5, 0.55, -4.0), _mat(Color(0.35, 0.25, 0.3))) # bar
	_box(root, Vector3(6.0, 0.8, 3.0), Vector3(0.0, 0.4, -6.2), _mat(Color(0.25, 0.2, 0.28))) # stage
	for i in 4: # tables
		_box(root, Vector3(1.1, 0.75, 1.1), Vector3(-4.0 + float(i) * 2.6, 0.38, 3.5), _mat(Color(0.45, 0.38, 0.3)))
	var strip_mat := StandardMaterial3D.new()
	strip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strip_mat.albedo_color = Color(1.0, 0.35, 0.8)
	_box(root, Vector3(19.0, 0.18, 0.18), Vector3(0.0, 3.4, -7.6), strip_mat, Vector3.ZERO, false)


static func _build_apartment_interior(root: Node3D) -> void:
	_box(root, Vector3(0.5, 4.0, 9.0), Vector3(2.0, 2.0, -3.5), _mat(Color(0.5, 0.46, 0.42))) # partition (gap at front)
	_box(root, Vector3(3.2, 0.9, 1.1), Vector3(-4.0, 0.45, 1.0), _mat(Color(0.45, 0.3, 0.35))) # sofa
	_box(root, Vector3(1.6, 0.45, 0.9), Vector3(-4.0, 0.23, 3.0), _mat(Color(0.4, 0.33, 0.25))) # coffee table
	_box(root, Vector3(2.2, 0.7, 1.4), Vector3(-5.0, 0.35, -5.0), _mat(Color(0.5, 0.45, 0.4))) # bed
	_box(root, Vector3(4.0, 1.0, 0.9), Vector3(6.0, 0.5, -6.5), _mat(Color(0.55, 0.52, 0.5))) # kitchen counter
	_box(root, Vector3(1.8, 2.0, 0.5), Vector3(-9.2, 1.0, -4.0), _mat(Color(0.6, 0.55, 0.5))) # wardrobe


static func _build_lab_interior(root: Node3D) -> void:
	for i in 3:
		_box(root, Vector3(4.5, 0.95, 1.3), Vector3(-5.0 + float(i) * 5.0, 0.48, -3.0), _mat(Color(0.62, 0.66, 0.68)))
		_box(root, Vector3(4.5, 0.95, 1.3), Vector3(-5.0 + float(i) * 5.0, 0.48, 1.5), _mat(Color(0.58, 0.62, 0.66)))
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(0.35, 0.95, 1.0)
	for p in [Vector3(-8.5, 0, -6.5), Vector3(8.5, 0, -6.5), Vector3(-8.5, 0, 5.5), Vector3(8.5, 0, 5.5)]:
		var pillar := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.35
		pm.bottom_radius = 0.35
		pm.height = 3.2
		pm.material = glow_mat
		pillar.mesh = pm
		pillar.position = p + Vector3(0.0, 1.6, 0.0)
		root.add_child(pillar)
	_box(root, Vector3(3.0, 2.2, 1.2), Vector3(0.0, 1.1, -6.8), _mat(Color(0.5, 0.55, 0.6))) # tank block


# --- Shared helpers ---

static func _outline_material() -> Material:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.05, 0.04, 0.06)
	mat.cull_mode = BaseMaterial3D.CULL_FRONT # inverted hull: only back faces peek past the silhouette
	return mat


static func _add_outline_child(body_node: Node3D) -> void:
	var mesh_child: MeshInstance3D = null
	for child: Node in body_node.get_children():
		if child is MeshInstance3D:
			mesh_child = child as MeshInstance3D
			break
	if mesh_child == null or mesh_child.mesh == null:
		return
	var outline := MeshInstance3D.new()
	outline.name = "Outline"
	outline.mesh = mesh_child.mesh
	outline.material_override = _outline_material()
	outline.scale = Vector3(1.04, 1.025, 1.04)
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_node.add_child(outline)


static func _door(parent: Node3D, pos: Vector3, facing: Vector3, interior_path: String, entry_pos: Vector3, accent: Color, outline_host: bool = true) -> void:
	var yaw: float = atan2(-facing.x, -facing.z)
	# Host building fused behind the facade (M5 owner note: doors read detached). The facade
	# slab sits flush on this block's front face, so the entrance reads as part of a building.
	# outline_host=false for interior exit doors (GRADE-interior rule, owner pick 2026-12-13).
	var host_body: Node3D = _box(parent, Vector3(5.5, 5.0, 4.0), pos - facing * 2.8 + Vector3(0.0, 2.5, 0.0), _mat(accent.darkened(0.45)), Vector3(0.0, rad_to_deg(yaw), 0.0))
	if USE_OUTLINES and outline_host:
		_add_outline_child(host_body)
	var facade_pos: Vector3 = pos - facing * 0.4
	_box(parent, Vector3(3.4, 4.2, 0.8), facade_pos + Vector3(0.0, 2.1, 0.0), _mat(accent.darkened(0.25)), Vector3(0.0, rad_to_deg(yaw), 0.0))
	_box(parent, Vector3(1.5, 2.7, 0.15), pos + Vector3(0.0, 1.35, 0.0) + facing * 0.1, _mat(Color(0.16, 0.14, 0.16)), Vector3(0.0, rad_to_deg(yaw), 0.0), false)
	var area := Area3D.new()
	area.name = "DoorArea"
	area.set_script(DOOR_SCRIPT)
	area.set("interior_path", interior_path)
	area.set("entry_position", entry_pos)
	area.position = pos + facing * 0.8 + Vector3(0.0, 1.3, 0.0)
	area.rotation.y = yaw
	area.collision_layer = 0
	area.collision_mask = 2 # player layer
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.8, 1.4)
	shape.shape = box
	area.add_child(shape)
	area.add_to_group("interior_doors", true)
	parent.add_child(area)


static func _crowd(parent: Node3D, waypoints: Array[Vector3], speed: float, is_car: bool, color: Color) -> void:
	var root := Node3D.new()
	root.set_script(CROWD_SCRIPT)
	root.set("waypoints", waypoints)
	root.set("speed", speed)
	if not waypoints.is_empty():
		root.position = waypoints[0]
	if is_car:
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.8, 0.7, 4.0)
		bm.material = _mat(color)
		body.mesh = bm
		body.position = Vector3(0.0, 0.55, 0.0)
		root.add_child(body)
		var cabin := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(1.6, 0.55, 2.0)
		cm.material = _mat(color.darkened(0.45))
		cabin.mesh = cm
		cabin.position = Vector3(0.0, 1.15, -0.2)
		root.add_child(cabin)
	else:
		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.32
		cap.height = 1.5
		cap.material = _mat(color)
		body.mesh = cap
		body.position = Vector3(0.0, 0.85, 0.0)
		root.add_child(body)
	parent.add_child(root)


static func _add_crowd_set(parent: Node3D, rng: RandomNumberGenerator, count: int, speed: float) -> void:
	for i in count:
		var cx: float = rng.randf_range(18.0, 82.0)
		var cz: float = rng.randf_range(18.0, 82.0)
		var r: float = rng.randf_range(3.0, 7.0)
		var wp: Array[Vector3] = [
			Vector3(cx - r, 0.0, cz - r), Vector3(cx + r, 0.0, cz - r),
			Vector3(cx + r, 0.0, cz + r), Vector3(cx - r, 0.0, cz + r),
		]
		_crowd(parent, wp, speed * rng.randf_range(0.8, 1.2), false, Color(rng.randf_range(0.3, 0.8), rng.randf_range(0.3, 0.8), rng.randf_range(0.3, 0.8)))


static func _car(parent: Node3D, waypoints: Array[Vector3], speed: float, color: Color) -> void:
	_crowd(parent, waypoints, speed, true, color)


static func _box_mesh(size: Vector3, mat: Material) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	return bm


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, collide: bool = true) -> Node3D:
	var body := StaticBody3D.new() if collide else Node3D.new()
	body.position = pos
	body.rotation_degrees = rot_deg
	if collide:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
	var mi := MeshInstance3D.new()
	mi.mesh = _box_mesh(size, mat)
	body.add_child(mi)
	parent.add_child(body)
	return body


static func _mat(color: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m
