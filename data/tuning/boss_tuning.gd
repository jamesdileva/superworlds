class_name BossTuning
extends Resource
## Sprint 10 (M9, Specs §8.6): Conductor boss numbers. Script defaults ARE the `.tres` values.
## Fairness invariants encoded here: scramble ≤4 s (intent-enforced too), every effect
## telegraphed ≥1 s, Backlash can never drop the player below 10% HP (floor enforced in code).

@export var max_health: float = 600.0
@export var phase2_at_frac: float = 0.66 # remaining-HP fraction where Echo begins
@export var phase3_at_frac: float = 0.33
@export var hover_preferred_range: float = 11.0
@export var hover_speed: float = 5.0
@export var teleport_interval_sec: float = 14.0
@export var scramble_duration_base: float = 3.0
@export var scramble_p1_min_sec: float = 8.0
@export var scramble_p1_max_sec: float = 10.0
@export var scramble_p3_min_sec: float = 5.0
@export var scramble_p3_max_sec: float = 7.0
@export var telegraph_sec: float = 1.0
@export var minion_spawn_interval_sec: float = 25.0
@export var minion_cap: int = 4
@export var backlash_interval_sec: float = 18.0 # P2+ cycle period (aura + cooldown tail)
@export var backlash_duration_sec: float = 4.0
@export var backlash_resist_factor: float = 0.3 # boss takes 30% damage while aura is up
@export var reflect_frac_of_player_max_hp: float = 0.05
@export var health_floor_frac: float = 0.1 # Backlash can never go below this
@export var player_stagger_sec: float = 0.6
@export var reversal_move_sec: float = 3.0 # seconds of fast movement inside the aura to charge Reversal
@export var reversal_stagger_sec: float = 3.0
@export var vulnerable_damage_multiplier: float = 1.5
@export var pulse_interval_sec: float = 14.0 # P3 psychic pulse period
@export var pulse_radius: float = 9.0
@export var pulse_damage: float = 18.0
@export var super_spawn_interval_sec: float = 30.0 # P3 controlled-super reinforcement
@export var relay_stagger_sec: float = 2.0 # destroying a relay staggers the boss
