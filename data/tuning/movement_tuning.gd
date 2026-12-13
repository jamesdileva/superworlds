class_name MovementTuning
extends Resource
## Sprint 02 (M1): every movement number from System Specs §2 lives here.
## Scripts read values from the `.tres` instance; never hard-code balance in code (AGENTS.md §5.1).
## Defaults below ARE the spec starting values — the committed `.tres` must match (unit-tested).

# --- Ground (Specs §2.1) ---
@export var walk_speed: float = 3.0
@export var run_speed: float = 8.0
@export var sprint_speed: float = 18.0 # scales to 40+ with levels (M2+)
@export var jump_height: float = 1.4
@export var slide_min_speed: float = 10.0 # slide begins above this speed
@export var slide_duration: float = 1.2
@export var slide_decel: float = 4.0 # m/s^2 friction while sliding
@export var vault_max_height: float = 1.2
@export var mantle_max_height: float = 2.5
@export var mantle_duration: float = 0.4
@export var vault_duration: float = 0.35
@export var wallrun_duration: float = 4.0
@export var coyote_time: float = 0.12
@export var input_buffer_time: float = 0.15
@export var gravity_scale: float = 1.0
@export var ground_accel: float = 40.0 # m/s^2 toward wish velocity
@export var ground_decel: float = 30.0
@export var air_accel: float = 10.0
@export var turn_speed_deg: float = 720.0 # facing/visual yaw rate on ground
@export var hard_land_speed: float = 14.0 # fall speed that counts as hard landing

# --- Flight (Specs §2.2) ---
@export var hover_speed: float = 12.0
@export var cruise_speed: float = 60.0 # scales to 250+ with levels; capped by streamer max_safe_speed (M5)
@export var cruise_accel_time: float = 1.5 # seconds hover -> cruise at flight_accel
@export var cruise_turn_rate_deg: float = 90.0
@export var hover_turn_rate_deg: float = 270.0
@export var flight_accel: float = 32.0 # m/s^2 toward target velocity (gives ~1.5 s to cruise)
@export var flight_vertical_speed: float = 14.0 # ascend/descend while hovering
@export var takeoff_pop_velocity: float = 3.0 # upward pop when flight engages mid-air
@export var flight_takeoff_hold_time: float = 0.4 # seconds of continuous jump-hold while airborne before flight engages (gate polish: no accidental fly-by-jump)

# --- Camera (Specs §2.2) ---
@export var fov_base: float = 70.0
@export var fov_cruise: float = 100.0
@export var camera_distance: float = 6.0
@export var camera_distance_cruise: float = 10.0
@export var mouse_sensitivity: float = 0.0025 # radians per pixel
@export var stick_look_speed_rad: float = 2.8 # radians/sec at full stick
@export var pitch_min_deg: float = -70.0
@export var pitch_max_deg: float = 60.0


## Vertical velocity needed to reach `jump_height` under `gravity` (m/s^2, positive).
func jump_velocity(gravity: float) -> float:
	return sqrt(2.0 * gravity * jump_height)


## Camera FOV for a normalized speed ratio (0 = hover/walk, 1 = cruise).
func flight_fov(speed_ratio: float) -> float:
	return lerpf(fov_base, fov_cruise, clampf(speed_ratio, 0.0, 1.0))
