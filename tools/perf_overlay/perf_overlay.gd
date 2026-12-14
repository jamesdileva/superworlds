class_name PerfOverlay
extends CanvasLayer
## Sprint 01 (M0) debug stub: FPS, frame ms, VRAM, active 3D physics bodies.
## Attach manually to test scenes only — never add to the main scene or as an
## autoload. Text refreshes at most `refresh_interval_sec` to avoid per-frame
## string allocations in the measured scene.

@export var refresh_interval_sec: float = 0.25

var _label: Label
var _elapsed: float = 0.0


## Sprint 12: one-line attach for code-built scenes (playground keeps its tscn node).
static func attach_to(root: Node) -> PerfOverlay:
	var overlay := PerfOverlay.new()
	root.add_child(overlay)
	return overlay


func _ready() -> void:
	_label = Label.new()
	_label.position = Vector2(8.0, 8.0)
	add_child(_label)
	_refresh()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= refresh_interval_sec:
		_elapsed = 0.0
		_refresh()


func _refresh() -> void:
	var fps: float = Performance.get_monitor(Performance.TIME_FPS)
	var frame_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var vram_mb: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var bodies: float = Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)
	_label.text = "FPS %d | %.2f ms | VRAM %.0f MB | bodies %d" % [int(fps), frame_ms, vram_mb, int(bodies)]
