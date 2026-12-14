class_name LoreClue
extends Area3D
## Sprint 11 (M10, Narrative §12): collectible lore pickup. Player overlap collects it once:
## sets GameState flag `clue_<id>`, emits `collected` (MissionRunner listens), hides itself.
## `rung` is the Reveal Ladder rung (Narrative Bible §4) — data only, unlock order enforced
## by mission flow for now (collectibles can be authored gated later).

signal collected(clue: LoreClue)

@export var clue_id: StringName = &""
@export var rung: int = 1
@export var clue_text: String = ""

var _taken: bool = false
var _visual: MeshInstance3D
var _t: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 # player layer
	add_to_group("lore_clues")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.3
	shape.shape = sphere
	shape.position = Vector3(0.0, 1.0, 0.0)
	add_child(shape)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.75, 0.3)
	_visual = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.42, 0.42)
	bm.material = mat
	_visual.mesh = bm
	_visual.position = Vector3(0.0, 1.0, 0.0)
	add_child(_visual)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _taken:
		return
	_t += delta
	_visual.rotation.y += delta * 1.5
	_visual.position.y = 1.0 + sin(_t * 2.0) * 0.12


func _on_body_entered(body: Node3D) -> void:
	if _taken or not (body is PlayerController):
		return
	_taken = true
	GameState.set_flag(StringName("clue_" + String(clue_id)))
	print("LORE (rung %d): %s" % [rung, clue_text])
	monitoring = false
	_visual.visible = false
	AudioService.play_at(&"pickup", global_position, -8.0) # M11 procedural cue
	collected.emit(self)
