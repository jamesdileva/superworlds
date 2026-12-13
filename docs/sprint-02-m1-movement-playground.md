# Sprint 02 — M1 Movement Playground [GATE]

*Roadmap milestone M1 (see `Superhero Open World Roadmap.md` §M1 + System Specs §1–§2). Sprint loop: plan → scope → implement → verify → commit → push. Logged in `worklog.md`.*

**Goal:** moving around the playground is fun for 10 minutes with no objective. **GATE:** do not start M2 until the owner playtest passes.

**Size / time:** L — 3 to 5 weeks part-time (this sprint delivers the first playable implementation + tuning hooks; feel iteration continues on owner critique).

## Scope (in)

- [x] `PlayerIntent` (`player/player_intent.gd`): reads InputMap only (gameplay never touches `Input` directly), produces move/look/buttons; mouse-look accumulation + right-stick look; control-scramble modifiers per Specs §1 (swap / invert / rotate / lag / blank) with fairness caps (≤4 s duration, ≥6 s per-type cooldown, never two hostile at once) and `scramble_changed` signal.
- [x] InputMap actions in `project.godot` `[input]`: `move_*` (WASD/arrows/left stick), `look_*` (right stick; mouse via motion), `jump` (Space/A), `sprint` (Shift/RB), `slide` (Ctrl/B; in flight = descend/brake), `cam_first_person` (F/Start — M1 mapping; GDD LT-aim arrives with M2 powers).
- [x] `MovementTuning` resource (`data/tuning/movement_tuning.gd` + `.tres`): every Specs §2 number (walk/run/sprint, jump, slide, vault/mantle, wall-run, coyote/buffer, hover/cruise/turns, FOV, camera distances). No movement numbers hard-coded in scripts.
- [x] Player state machine (Specs §2): `Grounded`, `Parkour` (slide, vault, mantle, wall-run), `Airborne`, `Flying` (hover/cruise, takeoff = hold jump airborne, speed-FOV, landing). `CombatDash`/`Stunned`/`Suppressed` exist in the enum as reserved states (classes land with M2/M9) — stubbed, never entered in M1.
- [x] Camera rig (`player/camera_rig.gd`): third-person SpringArm (collision), speed pullback + FOV widening, mouse/stick look, first-person flight toggle (same movement, different camera). M1 simplifications documented in worklog (e.g. vault/mantle = assisted hops from raycast heights; no camera roll on wall-run yet).
- [x] Core autoloads minimal: `GameState` (`players[]` list per Specs §0) + `EventBus` (`player_state_changed`, `player_hard_landed`). `TimeService` waits for M2.
- [x] Movement playground (`tools/test_scenes/movement_playground.*`): ground slab, vault wall, mantle steps, gap platforms, ramp, wall-run wall, flight ring course, tiny city block; spawn + player; HUD (state/speed/scramble readout + controls help); F1–F5 scramble demo keys; perf overlay already attached.
- [x] Automated tests: `tests/player/player_intent_test.gd` (scramble transforms, expiry, cooldown, lag pipeline), `tests/player/movement_tuning_test.gd` (Spec §2 defaults incl. `.tres` load, jump-velocity/FOV helpers).

## Out of scope

- Abilities/powers, combat, damage, enemies, destruction, streaming, story, save (M2+).
- Camera lock-on (M3), camera roll on wall-run, first-person ground mode (flight only per GDD).
- Physical-controller feel verification (no pad on the dev machine assumed — InputMap carries joypad events; owner playtest covers pad feel).

## Verify (Roadmap M1 exit criteria)

1. [x] `godot --headless --path . --quit` clean; `tools\testing\run_tests.cmd` green (15/15 incl. new player suites).
2. [x] Playground loads headless (`--quit-after 120`) with no script errors; player stands idle on ground. Plus a synthetic-input probe run (walk/sprint/jump/fly/hover/descend all exercised headless; probe deleted after use, evidence in worklog).
3. [x] **Owner gate (manual): PASSED 2026-12-13** — owner playtested KBM + controller: "fun and felt good". Polish notes (all addressed in `sprint-02-gate-polish`): longer hold-to-fly (0.4 s tuning `flight_takeoff_hold_time`, probe-verified), low-ledge vault miss fixed via low probe ray (0.5 m step block + probe-verified traversal), wall-press jump velocity spike fixed (scripted-move clamp + jump-cancel), Blank now dead-slots held jump, controller D-pad/Back scramble keys + clearer HUD help. Frame-time criterion accepted on owner's machine feel pass (overlay shipped for future checks). Gate closed; M2 unblocked.

## project.godot changes (explicit, per AGENTS.md §8)

- `[input]` — actions listed above (generated via a throwaway editor script writing `ProjectSettings`, then reviewed in diff + runtime-probed; generator deleted after use).
- `[autoload]` — `GameState`, `EventBus` (new; called out here + in worklog).
- No physics/render changes.

## Known M1 simplifications (playtest-tunable)

- Takeoff rule: tap jump = jump; **holding jump while airborne engages flight** (pop-up assist). Documented deviation from a literal "jump-and-hold from ground" reading — prevents jump/fly input ambiguity; revisit if feel suffers.
- Analog ground speed: stick magnitude ≤1 lerps walk→run; sprint needs `sprint` held.
- Vault/mantle: raycast-assisted hop trajectories (not IK/climb animations — no animation set until M6/M10 assets).
- Wall-run available to the starting hero in M1 playground (GDD reserves full wall-run for the speedster; keeping it here proves the tech early, gate it via tuning/hero data later).
- Watch item from probe evidence: pressing jump mid-scripted-vault produced one velocity-spike sample (vy +25.9) in synthetic drive — likely scripted-move × jump-buffer overlap. First thing to check in playtest if vaulting feels explosive.
