# Sprint 04 — M3 Combat and Impact

*Roadmap milestone M3 (see `Superhero Open World Roadmap.md` §M3 + System Specs §4). Carries the M2 owner-note fixes. Sprint loop: plan → scope → implement → verify → commit → push. Logged in `worklog.md`.*

**Goal:** hits feel weighty at three force levels; basic enemies fight back; 20 enemies hold frame rate.

## M2 owner-note fixes (in this sprint, done first)

- [x] Power wheel: player rooted + facing frozen while wheel held (holding S/back no longer turns you around); quadrant prefers right-stick, falls back to move stick (KBM).
- [x] Clap projects forward: blast sphere detonates `range_m` (6 m) ahead, force away from player (data + runner branch). Punch juggling/hover chains: owner-loved emergent tech — kept as-is, noted in worklog.

## Scope (in)

- [x] `DamageEvent` (`combat/damage_event.gd`, RefCounted): source/target/amount/type (impact/energy/sonic/psychic/tech)/force_vector/tags + force-tier helper (light/heavy/massive by force magnitude, tuning-driven). `AbilityRunner` refactored to build events (legacy dummy `take_damage` migrates to the same contract).
- [x] `HealthComponent` (`combat/health_component.gd`): typed current/max, `damaged`/`died` signals, apply/heal/reset with die-once + no-post-death semantics (mirrors the proven FIRSTBLOOD rules). Emits `EventBus.impact_occurred` on applied damage.
- [x] Impact package (`combat/impact_service.gd` autoload + `TimeService.request_hitstop` + `CameraRig.add_shake`): hitstop by tier (2/5/9 frames ≈ 0.033/0.083/0.15 s at 60 fps — tuning resource), camera shake (trauma² noise on h/v offset), spark bursts at impact point. Sound layers + screen distortion deferred with explicit notes (audio assets M6; distortion shader with M6 look dev).
- [x] Enemies (`ai/`): `EnemyDef` data (thug: rusher/melee/flees hurt; cop: keeps ~8 m, telegraphed hitscan bursts), `EnemyActor` (health, knockback, hit-stagger, death fall+respawn, separation), sectioned state machine (idle/chase/attack/flee/staggered/held/thrown/dead — one-script deviation noted if actor stays manageable).
- [x] Grabs and throws (`combat/grab_controller.gd` + `grab` intent action N/Back): hold enemy in front, press again to throw (facing+up impulse); thrown impacts damage self + nearby enemies. Player `HealthComponent` + M3 death stub (respawn at spawn transform; proper GTA points = M7).
- [x] Combat arena (`tools/test_scenes/combat_arena.*`): thugs+cops, HUD (player HP, enemy counts), F7 stress toggle (+10 thugs → ~20 actors for the ≥45 fps owner check via overlay).
- [x] Tests: `tests/combat/health_component_test.gd`, `tests/combat/damage_event_test.gd`, `tests/combat/combat_tuning_test.gd` (defaults incl. `.tres`). Runner/time/intent suites must stay green.

## Out of scope

- Dampener unit, lieutenant, villain-tier enemies (M7–M9); lock-on camera (M3 Roadmap lists arena only — lock-on folds into M6/M10 camera polish); damage numbers (v0.2); destructions (M4).

## Verify (Roadmap M3 exit criteria)

1. [x] Import clean; full suite green (**36/36**: 27 prior + 4 health + 3 event + 2 tuning… 9 new).
2. [x] Arena loads error-free; probe evidence: thug Chase→Attack, punch 50→32 HP exact, player HP 100→88 (thug melee) + cop pressure (68→44→12 across reports), grab→Held at hold point, throw→8.8 m flight, wheel-root displacement 0.3 m / yaw Δ0.0, player death→respawn observed. (Probe's final phase hung on a single-shot frame check — probe bug, deleted; game systems all behaved, evidence in worklog.)
3. [ ] Owner feel/perf pass: three hit weights readable; F7 stress (~19 actors) ≥45 fps via overlay on target hardware — owner-reported, non-blocking for M4 start if readable.
4. [x] Hitstop restores: `TIMESCALE_AT_FINAL=1.0` sampled after continuous combat (earlier 0.02 sample was a legitimately active hitstop mid-attack-chain, resolved in the deterministic re-run).

## project.godot changes (explicit)

- `[autoload]` +`ImpactService`.
- `[input]` +`grab` (N / joypad Back).
