# Sprint 06 — M5 City Slice and Streaming

*Roadmap milestone M5 (see `Superhero Open World Roadmap.md` §M5 + System Specs §7). Sprint loop: plan → scope → implement → verify → commit → push. Logged in `worklog.md`.*

**Goal:** a flyable slice city (4 districts) streamed around the player without hitches, with enterable interiors and cheap crowd life.

## Scope (in)

- [x] `CityDef` (`world/city_def.gd` + `data/city/slice_city.tres`): chunk size + authored chunk list (coord/kind/seed parallel arrays). Slice = 5 chunks × 100 m: Ruined Core (center, spawn), Market Strip (north), Rail Yard (east), West generic (west), Club district (south).
- [x] `CityChunkBuilder` (`world/city_chunk_builder.gd`): static builders per district kind (seeded blockout: buildings on quadrant slots, roads, district props — rubble/crater, shop awnings, rails+ties MultiMesh/containers, club facade) + 3 interiors (club ring, apartment, lab). A throwaway generator packs builder output to `world/chunks/*.tscn` + `world/interiors/*.tscn` so streaming/interiors use REAL threaded loading (M6 art swaps meshes without touching the streamer).
- [x] `ChunkStreamer` (`world/chunk_streamer.gd`): 3×3 Chebyshev load radius around the player chunk, velocity-predictive extra chunk, `ResourceLoader.load_threaded_request` + status polling, budgeted instantiation (≤2/frame), unload beyond radius (emits hooks). Static pure helpers `needed_chunks()` / `compute_max_safe_speed()` (unit-tested); `max_safe_speed()` consumed by `FlyingState` (smooth clamp per Specs §2.2/§7).
- [x] Interiors portal flow (`world/interior_door.gd` Area3D + `city_slice.gd` manager): 4 doors (Club→club, Apartment→apartment, Office→apartment alt-entry, Lab→lab). Threaded interior load, player teleported to a far interior origin (city streams out around you, streams back on exit), 1 s portal cooldown, facing/position restored on exit. Exit doors inside interiors.
- [x] Crowd-lite + traffic (`world/crowd_lite.gd`): waypoint-loop movers (no collision bodies) — pedestrians per district + a few road cars. Cheap by design (Specs §7/§8-lite budgets).
- [x] City slice scene (`world/city_slice.*`): streamer + player spawn (Ruined Core) + destructible Test Tower (registry snapshot on chunk unload / restore on load) + DebrisPool + HUD (chunk coord, loaded count, speed cap, interior state) + F6 debug XP.
- [x] Tests (`tests/world/`): needed-chunks coverage math, max-safe-speed cases, CityDef load, builder produces grounded chunk/interior roots with doors/crowd.

## Out of scope

- Full 5 interiors (3 built + 1 alt-entry door; remaining interiors = content via builder), Blight visuals (M8), traffic AI/navigation (M8 crowds), real art/LOD meshes (M6), co-op/multiplayer streaming concerns.

## Verify (Roadmap M5 exit criteria)

1. [x] Import clean; suite green (**57/57**: 49 prior + 8 world).
2. [x] Probe: spawn loads all 5; beyond-slice teleport unloads everything (0 loaded); return restores tower snapshot (2 detached preserved); market position unloads club chunk; club door → threaded interior load → player at interior origin → exit door → returned 0.27 m from club door. Screenshot evidence (spawn view, sun/sky fix included).
3. [ ] Owner gate: cruise the slice at 60 m/s — no hitches >33 ms (overlay), interiors feel <3 s.
4. [x] `max_safe_speed` tiers unit-tested (60/30/12); FlyingState clamps via move_toward (smooth by construction).

## project.godot changes (explicit)

- None (no new autoloads/actions; streamer/doors are scene/group nodes).
