class_name NPCActor
extends StaticBody3D
## Sprint 11 (M10): named interactable person (capsule + head + nameplate).
## Self-building in _ready from exports (scene builders set exports before add_child).

@export var npc_id: StringName = &""
@export var display_name: String = ""
@export var tint: Color = Color(0.6, 0.5, 0.42)


func _ready() -> void:
	collision_layer = 4
	collision_mask = 5
	add_to_group("npcs")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.7
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.85, 0.0)
	add_child(shape)
	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.4
	body_mesh.height = 1.7
	body_mesh.material = _mat(tint)
	body.mesh = body_mesh
	body.position = Vector3(0.0, 0.85, 0.0)
	add_child(body)
	var head := MeshInstance3D.new()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.42, 0.48, 0.44)
	head_mesh.material = _mat(tint.darkened(0.3))
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.95, 0.0)
	add_child(head)
	var label := Label3D.new()
	label.text = display_name
	label.font_size = 64
	label.pixel_size = 0.005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(1.0, 0.95, 0.85)
	label.outline_size = 8
	label.outline_modulate = Color(0.05, 0.04, 0.06, 0.9)
	label.position = Vector3(0.0, 2.55, 0.0)
	add_child(label)


func _mat(color: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m
