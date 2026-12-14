class_name MissionDef
extends Resource
## Sprint 11 (M10): a mission is ordered steps (data). MissionRunner executes them.

@export var id: StringName = &""
@export var display_name: String = ""
@export var steps: Array[MissionStepDef] = []
