# Sprint 08 — M7 Heat and Police

*Roadmap milestone M7 (see `Superhero Open World Roadmap.md` §M7 + System Specs §6). Sprint loop: plan → scope → implement → verify → commit → push. Logged in `worklog.md`.*

**Goal:** crime escalates a responding police force (patrol → armed squads → dampener units), decay/hide brings it down, death respawns you at the nearest safe point with heat reset.

## Scope (in)

- [x] `HeatService` autoload (`ai/heat_service.gd`) + `HeatTuning` (`data/tuning/heat_tuning.*`): value 0–100, tiers at 10/30/50/70/90 (static `tier_for_value`, unit-tested), villain-path multiplier seam (1.5×, flag arrives M10), `heat_changed` (service + EventBus).
- [x] Heat sources wired: building breach/collapse (`EventBus.building_*`: heavy damage +2, collapse +8), attacking police +10 / killing police +25, civilian injury +5 (2 s per-civilian throttle) / death +15 — all via `PoliceDirector` connections, the only heat writer besides debug keys.
- [x] `PoliceDirector` (`ai/police_director.gd`): spawn composition by tier (T1: 2 patrol cops; T2: +2 armed cops + 2 barricades; T3: +1 dampener unit; despawn excess on tier drop), witness model (cop LOS <35 m refreshes last-seen), decay (20 s grace → 1/s unseen-near, 3/s far, ×2 hidden, grace 5 s hidden), district-change drop (−15 unseen), static pure `decay_amount()` (unit-tested).
- [x] Enemies as data: `armed_cop.tres` (tougher shooters), `civilian.tres` (flee-only, damageable for heat), `dampener.tres`; shared `EnemyFactory` (combat arena refactored onto it); `EnemyActor.damaged_by(event)` signal for director heat attribution.
- [x] Dampener unit (`ai/dampener_unit.gd` + `dampener_emitter.gd`): carries a destroyable emitter (own 30 HP); field suppresses player flight+abilities within 9 m, exposure cap 4 s×strength (strength = clamp(1−3%/level, 40%)), then 8 s overheat (steam, red emitter); destroying the emitter kills the field permanently and the unit flees. Player side: `is_suppressed()` (flight engage blocked, flying forcibly exits to airborne, casts denied `suppressed`).
- [x] Respawn points: one marker per city chunk (builder) + sandbox markers; death → nearest marker (static `nearest_respawn_pos`, unit-tested), heat reset to 0, state/health reset. (Interior/bsoss checkpoint respawns stay M9/M10.)
- [x] Heat sandbox (`tools/test_scenes/heat_sandbox.*`): tower + cover + player + director, HUD (heat/tier/decay state/suppression/counts), F9 +20 heat / F10 reset debug, F6 XP.
- [x] Tests (`tests/ai/`): heat tiers/multiplier/clamp, decay math, tuning defaults, suppression strength/cap math, nearest-respawn math.

## Out of scope

- Tiers 4–5 (mutants, mind-controlled supers — post-slice), helicopters (visual only later), villain-path heat flag (M10), police AI beyond EnemyActor states (M8 director owns plots/encounters), proper save of heat (M10; death/load resets per specs).

## Verify (Roadmap M7 exit criteria)

1. [x] Import clean; suite green (**66/66**: 57 + 9 heat/ai).
2. [x] Sandbox probe full cycle: heat 55 → Cops 2 Armed 2 Damp 1 → SUPPRESSED (punch denied) → OVERHEATED released → EMITTER_DEAD field stays off → lethal → RESPAWNED at nearest marker, heat 0. (Probe also caught+fixed a real bug: patrol `cop.tres` lived in `ai/enemies/` while new defs used `data/enemies/` — unified into `data/enemies/`.)
3. [ ] Owner gate: tiers feel right in sandbox (punch a cop → escalation; hide → decay), dampener counterplay readable (shoot the glowing emitter / break distance).

## project.godot changes (explicit)

- `[autoload]` +`HeatService`. No input changes.
