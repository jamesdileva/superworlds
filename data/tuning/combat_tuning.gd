class_name CombatTuning
extends Resource
## Sprint 04 (M3, Specs §4.2): impact-package numbers. Script defaults ARE the committed
## `.tres` values (unit-tested, same guard pattern as MovementTuning).

@export var hitstop_light_sec: float = 0.033 # ~2 frames @60
@export var hitstop_heavy_sec: float = 0.083 # ~5 frames
@export var hitstop_massive_sec: float = 0.15 # ~9 frames
@export var force_heavy_threshold: float = 12.0 # force-vector magnitude
@export var force_massive_threshold: float = 22.0
@export var shake_light: float = 0.15 # trauma added (CameraRig squares it)
@export var shake_heavy: float = 0.45
@export var shake_massive: float = 0.9
@export var sparks_light: int = 6
@export var sparks_heavy: int = 14
@export var sparks_massive: int = 26
@export var stagger_base_duration: float = 0.25 # seconds at force=heavy threshold (enemies scale up)
