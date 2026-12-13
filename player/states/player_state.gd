class_name PlayerState
extends RefCounted
## Sprint 02 (M1): base for player movement states (Specs §2, AGENTS.md §5.6 one script per state).
## States are RefCounted logic objects owned by PlayerController; `physics_update` runs BEFORE
## `move_and_slide()` each physics frame and returns the next state (current state = stay).

var controller: PlayerController


func _init(c: PlayerController) -> void:
	controller = c


func enter() -> void:
	pass


func exit() -> void:
	pass


func physics_update(_delta: float) -> int:
	return controller.state
