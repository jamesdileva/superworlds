class_name BuildingDef
extends Resource
## Sprint 05 (M4, Specs §5.3): one destructible building type as data. The fracture grid
## (cols × floors × depth_segs) is generated into chunks by DestructibleBuilding — the M4
## stand-in for the future mesh-fracturing authoring pipeline (same Def seam).

@export var id: StringName = &""
@export var display_name: String = ""
@export var width_m: float = 12.0
@export var depth_m: float = 8.0
@export var height_m: float = 12.0
@export var floors: int = 4 # also the damage-region count
@export var cols: int = 5
@export var depth_segs: int = 2
@export var chunk_gap_m: float = 0.04
@export var region_health: float = 140.0
@export var seed: int = 20261213
@export var color: Color = Color(0.56, 0.5, 0.45)
