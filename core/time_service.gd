extends Node
## Sprint 03 (M2, Specs §3.3): the ONLY place `Engine.time_scale` may be set (AGENTS.md §5.4).
## Slow-motion spike approach: world runs at `Engine.time_scale`; the player compensates by
## `get_player_compensation()` (1/scale, capped) applied to player-time deltas and velocity
## in PlayerController. Expiry runs on the real clock (`Time.get_ticks_msec`) so scaled
## frame deltas can't stretch a slow-mo indefinitely. Audio/particles respect the scale via
## the engine + the exposed `world_scale()` (audio assets pass at M6).

signal slowmo_changed(active: bool, scale: float)

var _active: bool = false
var _scale: float = 1.0
var _compensation_cap: float = 4.0
var _end_msec: int = 0
var _hitstop_active: bool = false
var _hitstop_end_msec: int = 0
var _has_pending_slowmo: bool = false # owner-note fix: slow-mo cast during hitstop queues instead of whiffing
var _pending_scale: float = 0.3
var _pending_duration: float = 0.0
var _pending_cap: float = 4.0


func _process(_delta: float) -> void:
	# Hitstop expiry first: restore the slow-mo scale when active, else normal speed.
	if _hitstop_active and Time.get_ticks_msec() >= _hitstop_end_msec:
		_hitstop_active = false
		Engine.time_scale = _scale if _active else 1.0
		if _has_pending_slowmo and not _active:
			_has_pending_slowmo = false
			request_slowmo(_pending_scale, _pending_duration, _pending_cap)
	if _active and Time.get_ticks_msec() >= _end_msec:
		stop_slowmo()


## Start slow-motion. Returns false when already active or params are invalid
## (scale must be in (0, 1); duration must be positive). `compensation_cap` bounds the
## player's 1/scale speed-up (Specs §3.3 "capped" player bonus).
func request_slowmo(world_scale: float, duration_sec: float, compensation_cap: float = 4.0) -> bool:
	if _active or world_scale <= 0.05 or world_scale >= 1.0 or duration_sec <= 0.0:
		return false
	if _hitstop_active:
		# Queue it: starts the moment hitstop expires instead of whiffing the cast (and its cooldown).
		if _has_pending_slowmo:
			return false
		_has_pending_slowmo = true
		_pending_scale = world_scale
		_pending_duration = duration_sec
		_pending_cap = compensation_cap
		return true
	_active = true
	_scale = world_scale
	_compensation_cap = compensation_cap
	_end_msec = Time.get_ticks_msec() + int(duration_sec * 1000.0)
	Engine.time_scale = _scale
	slowmo_changed.emit(true, _scale)
	return true


func stop_slowmo() -> void:
	_has_pending_slowmo = false
	if not _active:
		return
	_active = false
	if not _hitstop_active: # hitstop expiry restores the right scale afterwards
		Engine.time_scale = 1.0
	slowmo_changed.emit(false, 1.0)


## M3 hitstop: freeze the world (both slow-mo and normal) for a few real frames.
## Player compensation returns 1.0 during hitstop — the player freezes too (classic feel).
## Returns false when a hitstop is already running or duration is non-positive.
func request_hitstop(duration_sec: float) -> bool:
	if _hitstop_active or duration_sec <= 0.0:
		return false
	_hitstop_active = true
	_hitstop_end_msec = Time.get_ticks_msec() + int(duration_sec * 1000.0)
	Engine.time_scale = 0.02
	return true


func is_hitstop_active() -> bool:
	return _hitstop_active


func is_active() -> bool:
	return _active


func world_scale() -> float:
	return Engine.time_scale


## Multiplier converting world-scaled delta into player-time delta (1.0 when inactive or in hitstop).
func get_player_compensation() -> float:
	if _hitstop_active or not _active:
		return 1.0
	return clampf(1.0 / maxf(_scale, 0.01), 1.0, _compensation_cap)
