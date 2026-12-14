# Sprint 10 — M9 The Conductor Boss

*Roadmap milestone M9 (see `Superhero Open World Roadmap.md` §M9 + System Specs §8.6). Sprint loop: plan → scope → implement → verify → commit → push. Logged in `worklog.md`; owner playtest items tracked in `docs/playtest-backlog.md` (non-blocking queue).*

**Goal:** a fair, readable mind-control boss: telegraphed scrambles, Backlash mirror-shell with Reversal counterplay, three phases, relays + broadcast tower in the arena.

## Scope (in)

- [x] `ConductorBoss` (`ai/conductor_boss.gd`, self-building CharacterBody3D, `BossTuning` data): hover movement at standoff range + teleport repositions; phase thresholds 66%/33% HP with transition stagger; P1 scrambles (8–10 s, swap/invert/rotate) + controlled-civilian minions; P2 + Backlash aura cycles (mirror shell visual, player reflect 5% max HP/hit with 10% floor, 0.6 s player stagger, boss takes 30% while aura up, movement-charged Reversal breaks shell → 3 s vulnerable ×1.5); P3 faster scrambles + psychic pulse (telegraphed ring, grounded AoE) + controlled-super reinforcement.
- [x] Relays in arena (existing `RelayObjective` ×3): destroying one staggers the boss 2 s and resets its scramble timer (all phases).
- [x] Accessibility (`GameState` scramble modes FULL/REDUCED/WARNING_ONLY + `shake_scale`/`hitstop_scale` wired into rig/ImpactService): durations/params scale per mode; WARNING telegraphs without applying. Boss arena `F4` cycles mode (settings-menu persistence = M10).
- [x] Player stagger state (reserved `STUNNED` enum finally used): brief input-free fall, used by Backlash reflect.
- [x] Boss arena (`tools/test_scenes/boss_conductor.*`): broadcast tower prop, 3 relays, HUD (boss HP/phase, telegraph, active scramble, backlash/reversal state, accessibility mode), `R` reload fight.
- [x] Boss defeat hook: `WorldDirector.on_boss_defeated()` (plot complete + blight relief; M10 story beats build on it).
- [x] Tests (`tests/ai/boss_test.gd`): scramble duration per mode/rank, backlash reflect floor math, tuning defaults + tres.

## Out of scope

- Boss intro/QTE, voice barks (M10 story/audio), Choir lieutenants Soprano/Bass/Metronome as named bosses (minion reskins land M10), victory cinematic.

## Verify (Roadmap M9 exit criteria)

1. [x] Import clean; suite green (**74/74**: 71 + 3 boss).
2. [x] Arena probe full cycle: scramble Rotate 3.0s applied→expired; reflect 15→10 HP floor exact + boss resisted −3; sprint-charge Reversal → vulnerable −15; phase 3 at frac 0.303; WARNING_ONLY telegraphs with intent clean; lethal → defeated + WorldDirector hook.
3. [ ] Owner gate (playtest backlog): fairness — failures feel like player's fault, telegraphs readable, beatable in 5–10 attempts.

## project.godot changes (explicit)

- None (GameState gains plain vars; no new autoloads/actions).
