class_name BuildingChunk
extends RigidBody3D
## Sprint 05 (M4, Specs §5.1): one pre-fractured chunk. Frozen while attached (acts static,
## zero physics cost beyond broadphase); unfreezes with impulse when its building detaches it.
## Damage routing: this chunk is what ability shape queries actually hit (layer 4), so it
## forwards DamageEvents to its building. `building` is untyped on purpose (avoids a
## class-name cycle with DestructibleBuilding; call is duck-typed like other contracts).

var building = null
var region: int = 0
var chunk_key: String = ""
var detached: bool = false


func apply_damage_event(event: DamageEvent) -> void:
	if building != null and building.has_method("route_damage"):
		building.route_damage(self, event)
