class_name InteriorDoor
extends Area3D
## Sprint 06 (M5, Specs §7): portal trigger. Entry doors carry `interior_path` (threaded-loaded
## by the city manager) + `entry_position` (local spawn inside that interior). Exit doors
## (empty path) return the player to the recorded entry-door world transform.
## Builder adds these to group "interior_doors" PERSISTENTLY so packed chunk scenes keep it.

signal entered(door: InteriorDoor)

@export var interior_path: String = ""
@export var entry_position: Vector3 = Vector3(0.0, 0.3, 3.0)


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		entered.emit(self)
