extends Node
## Sprint 02 (M1): global signal bus — systems communicate through here, never cross-module calls (AGENTS.md §5.2).
## No `class_name` on purpose: the autoload identifier `EventBus` IS the API.
## Signal parameters stay loose (Node3D / int) to avoid class cycles; payloads grow with their systems.

## Emitted when a player's movement state changes. `from_state`/`to_state` are PlayerController.State values.
signal player_state_changed(player: Node3D, from_state: int, to_state: int)

## Emitted on a hard landing (fall speed above MovementTuning.hard_land_speed). M3 impact feedback listens here.
signal player_hard_landed(player: Node3D, impact_speed: float)

## Emitted by HealthComponent on applied damage. ImpactService tiers hitstop/shake/sparks from magnitude.
signal impact_occurred(position: Vector3, force_magnitude: float)

## Sprint 05 (M4): emitted by DestructibleBuilding on any routed damage / full collapse. Heat (M7) listens.
signal building_damaged(building: Node3D, amount: float)
signal building_collapsed(building: Node3D)

## Sprint 08 (M7): HeatService mirror for HUDs/director listeners.
signal heat_changed(value: float, tier: int)
