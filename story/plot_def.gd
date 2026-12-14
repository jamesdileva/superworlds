class_name PlotDef
extends Resource
## Sprint 09 (M8, Specs §8.1): a villain's ordered plot. WorldDirector runs it.

@export var id: StringName = &""
@export var display_name: String = ""
@export var stages: Array[PlotStageDef] = []
@export var initial_rank: int = 1
