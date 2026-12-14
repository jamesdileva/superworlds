# Sprint 09 — M8 World Director and Villain

*Roadmap milestone M8 (see `Superhero Open World Roadmap.md` §M8 + System Specs §8). Carries the M7 owner note (invisible dampener field). Sprint loop: plan → scope → implement → verify → commit → push. Logged in `worklog.md`.*

**Goal:** the city plots against you on a clock — a 3-stage villain plot with objectives, random encounters, a villain who grows stronger when you lose, and districts that visibly corrupt.

## M7 owner-note fix (in this sprint)

- [x] Dampener field visual: translucent dome mesh on the emitter (faint cyan when live, brighter while suppressing, red/hidden on overheat, gone when destroyed) — the zone must be readable before you're in it.

## Scope (in)

- [x] `PlotDef`/`PlotStageDef` (`story/`) + `data/plots/conductor_plot.tres`: 3 stages (Recruit 240 s → Build 300 s → Strike 360 s) with district targets (Market/Rail/Rail), blight-if-ignored, objective kinds (defeat agents / destroy relays / survive waves).
- [x] `WorldDirector` autoload (`world/world_director.gd`): plot loop (stage timer → ignored-success blight, objective completion → foiled rank-down), encounter evaluator (30 s tick, ≤2 active, ≥60 s quiet), Power Rank 1–5 (up on death during villain encounters/objectives, 10-min cooldown; down on foil/clear), Blight per district chunk (0–100, env grade tiers + graffiti props at ≥51), persistence (versioned JSON snapshot: stage/rank/blight; restore respawns objective).
- [x] Encounters (Specs §8.3 slice set): Street Crime (thug + fleeing civilian), Villain Agent (controlled civilians, count scales with rank), Rival Hero (fast ranged rival def), Fight Club (enter Club interior → 3 fighters). Weighted table in `WorldDirectorTuning` (blight/heat/stage-adjusted), fail if player flees >80 m.
- [x] Relay objectives (`ai/relay_objective.gd`): damageable props (40 HP) with destruction signal + fall-over.
- [x] City + director-sim integration: `director_sim` scene (20× clock, F2 advance/F3 foil/F8/F9 save-load, objective HUD); city HUD gets plot/rank/blight/objective line, F4/F5 debug stage keys, F8/F9 director save/load, club-door encounter hook on interior entry.
- [x] Tests (`tests/world/world_director_test.gd`): rank caps/cooldown, blight clamps, encounter pick boundaries, plot def load, snapshot dict round-trip (pure state, no scene needed).

## Out of scope

- Boss fight itself (M9: scrambles/Backlash/phases), full hero/villain fork (M10), blight tiers 3–4 gameplay hazards (visual tiers only here), civilian crowd AI beyond flee (M8 encounters use existing actor states).

## Verify (Roadmap M8 exit criteria)

1. [x] Import clean; suite green (**71/71**: 66 + 5 director).
2. [x] Sim probe full chain: Recruit agents→foiled, Build relays=2→foiled, Strike waves 1/2→2/2→foiled→plot complete; forced street-crime encounter cleared (civilian-victim completion rule fixed); snapshot restore OK. Probe also caught+fixed deferred-spawn bug (configure during `_ready` propagation orphaned actors — all director spawns now deferred).
3. [ ] Owner gate: free-roam variety, ignore-vs-stop blight readability (env grade tiers + graffiti props), rank growth on deaths in villain content.

## project.godot changes (explicit)

- `[autoload]` +`WorldDirector` (inactive until a scene configures it — playground/arenas unaffected).
