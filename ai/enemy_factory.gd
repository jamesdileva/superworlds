class_name EnemyFactory
extends RefCounted
## Sprint 08 (M7): shared enemy construction (combat arena + PoliceDirector + sandbox).
## Builds an unparented, fully-configured actor; caller add_child()s it (triggers _ready)
## and connects `died`. Script choice is data-driven by def id (dampener -> DampenerUnit).

const ACTOR_SCRIPT: GDScript = preload("res://ai/enemy_actor.gd")
const DAMPENER_SCRIPT: GDScript = preload("res://ai/dampener_unit.gd")


static func load_def(id: StringName) -> EnemyDef:
	return load("res://data/enemies/" + String(id) + ".tres") as EnemyDef


static func make_enemy(def: EnemyDef, pos: Vector3) -> EnemyActor:
	var body := CharacterBody3D.new()
	body.set_script(DAMPENER_SCRIPT if def != null and def.id == &"dampener" else ACTOR_SCRIPT)
	body.collision_layer = 4
	body.collision_mask = 5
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
	var color: Color = def.color if def != null else Color.GRAY
	var mi := MeshInstance3D.new()
	mi.name = "BodyMesh"
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.4
	mesh.height = 1.7
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = Vector3(0.0, 0.9, 0.0)
	pivot.add_child(mi)
	var head := MeshInstance3D.new()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.5, 0.5, 0.5)
	head_mesh.material = _mat(color.darkened(0.35))
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.85, 0.0)
	pivot.add_child(head)
	body.set("def", def)
	body.position = pos
	return body as EnemyActor


static func _mat(color: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m
