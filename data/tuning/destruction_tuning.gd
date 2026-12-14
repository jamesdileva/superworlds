class_name DestructionTuning
extends Resource
## Sprint 05 (M4, Specs §5.2): debris budget. The cap is a hard design rule (AGENTS.md §7):
## performance is a feature — beyond the cap the oldest debris becomes static ghost rubble and fades.

@export var debris_cap: int = 200 # active (unfrozen) rigid-body chunks, hard cap
@export var rubble_fade_sec: float = 6.0 # seconds for converted ghost rubble to fade out
@export var detach_up_bias: float = 0.35 # extra upward fraction of detach impulse
