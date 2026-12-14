# Sprint 05 — M4 Destruction Proof [GATE]

*Roadmap milestone M4 (see `Superhero Open World Roadmap.md` §M4 + System Specs §5). Sprint loop: plan → scope → implement → verify → commit → push. Logged in `worklog.md`.*

**Goal:** one building fully destructible with the debris cap working, held at frame budget during a big fight.

**GATE:** if performance is poor, decide here (fewer chunks / lower cap / more particle fakery / restrict destructible buildings) — before M5 builds a city around it.

## Scope (in)

- [x] `BuildingDef` (`destruction/building_def.gd` + `data/buildings/test_tower.tres`): footprint/height/floors/cols/depth-segs, per-region health, seed, color. `DestructibleBuilding` procedurally fractures the def's grid into 30–60 chunks (M4: 5×4×2 = 40).
- [x] Chunks as frozen `RigidBody3D` (`building_chunk.gd`, layer 4): static while attached; damage routes chunk→building; detach unfreezes with impulse (force direction + up bias + seeded spread).
- [x] Damage regions = floors: region HP, tiered detach radius/count (light crack-only / heavy 2 / massive 5, reusing CombatTuning force tiers), region collapse detaches the floor, unsupported upper floors follow (progressive chain). State machine Intact→Cracked→Breached→Collapsing→Rubble; crack tint + dust bursts; `EventBus.building_damaged/building_collapsed`; impacts also emit `impact_occurred` (hitstop/shake/sparks reuse).
- [x] `DebrisPool` (`destruction/debris_pool.gd`): hard cap from `DestructionTuning` (default 200 active rigid bodies); overflow converts oldest to frozen ghost rubble (collision off) and fades it out. Active-count getter for HUD/tests.
- [x] Persistence (`DestructionRegistry`): per-building-ID snapshot {state, detached chunk keys, region_hp[]} to versioned JSON (`user://destruction_save.json`, SAVE_VERSION + load guard); range keys F8 save / F9 load. (Full SaveSystem integration = M10; registry is the seam.)
- [x] Damage plumbing: `DamageEvent.hit_position` (optional fields, runner sets it); player/enemy collision masks include layer 4 (buildings/actors solid). Punch = light tier (cracks, region HP grind), slam/clap = heavy (breach), laser = light chip damage (by design — smashers breach).
- [x] Destruction range (`tools/test_scenes/destruction_range.*`): one tower, HUD (state, region HP, detached/total, active debris vs cap), F8/F9 persistence keys, perf overlay already attached.
- [x] Tests (`tests/destruction/`): building state transitions (crack→breach→region collapse→rubble), pool cap conversion, registry snapshot/restore round-trip, tuning defaults incl. `.tres`.

## Out of scope

- Authoring-pipeline mesh fracturing (grid boxes prove the system; real fracture meshes = M5/M6 art pipeline).
- Damage decals (crack tint + dust stand in; decal textures need the M6 look pass).
- Interior modelling, collapse audio (M6), heat from destruction (M7), rewind interaction (destruction persists through rewind by design — Specs §3.4).

## Verify (Roadmap M4 exit criteria)

1. [x] Import clean; full suite green (**49/49**: 38 prior + 11 destruction).
2. [x] Range loads error-free; probe: light=CRACKED/0, heavy=BREACHED/2, region kill→chain→Rubble 40/40, pool_active=40, snapshot→fresh building restores Rubble/40 identical. Screenshot evidence in worklog. Pool cap asserted in unit test (cap=3 converts oldest 2).
3. [ ] **Owner gate:** full-collapse session — frame time holds budget (overlay), recovers <2 s, cap respected under repeated slam/clap stress. Gate decision recorded in worklog before M5. (Headless fps numbers are meaningless; owner overlay readout is the evidence.)

## project.godot changes (explicit)

- None (no new autoloads — pool/registry are scene nodes; EventBus gains two signals in code only).
