# Worklog — SuperWorlds

Lightweight sprint log: what shipped, decisions made, and playtest critique notes.
Git history shows *what* changed; this file records *why* and how it felt to play.

**Format per entry:** date · sprint/milestone · shipped · decisions · critique (feel / bugs / ideas) · next.

Keep entries short. Update at sprint close, not per commit.

---

## 2026-12-13 — Sprint 0: Repo bootstrapping (pre-M0)

**Shipped**
- Read the full design suite: Vision/Pillars/Architecture, GDD, System Specs, Roadmap, Narrative Bible (+ existing `AGENTS.md`). Docs are internally consistent; Roadmap M0 is the agreed next step.
- Created `README.md` (pitch, pillars, docs index, setup commands, sprint workflow).
- Decided: **keep `worklog.md`** (this file). **No** separate decision-log or ideas file until Sprint 1 needs them — `worklog.md` carries decisions; `docs/ideas.md` gets created only when the first out-of-scope idea appears.
- Moved the five design docs from repo root into `docs/` (flat root with long filenames was unworkable; done before any git history exists, so zero cost).
- Scaffolded minimal Godot 4.7 project (`project.godot`, Forward+) + folder skeleton from `AGENTS.md` §4 with `.gitkeep` placeholders.
- Added Godot `.gitignore` (`.godot/`, export artifacts; `*.import` stays tracked per Godot convention, never hand-edit).
- Git init + GitHub public repo `jamesdileva/superworlds` and first push.

**Decisions**
- Engine verified locally: Godot `4.7.2.stable.official` on `PATH` as `godot`; `gh` authenticated as `jamesdileva`. `AGENTS.md` §3 template commands updated to reflect the verified binary.
- Test framework (GUT vs gdUnit4) deliberately **deferred to Sprint 1** as an explicit decision task — not silently assumed.
- Worklog location: repo root (discoverable next to `README.md`/`AGENTS.md`); sprint plans live in `docs/`.

**Critique**
- Feel: n/a (no playable content yet).
- Bugs: none. Import check (`godot --headless --path . --quit`) used as the verify step.
- Ideas: none recorded yet.

**Next**
- Sprint 1 (M0 Foundations): pick test framework, add one passing example test, stub test scenes, performance overlay. See `docs/sprint-01-m0-foundations.md`.

---

## 2026-12-13 — Sprint 01: M0 Foundations (Roadmap milestone M0)

**Shipped**
- Test framework DECIDED and installed: **gdUnit4 6.2.1** copied verbatim from `C:\Users\j\Projects\FIRSTBLOOD\addons\gdUnit4` (same Godot 4.7.2, same Forward+). No download; `project.godot` gained `[editor_plugins] enabled=...gdUnit4...`.
- `tools/testing/run_tests.cmd` wrapper (mirrors FIRSTBLOOD's, `GODOT_BIN` overridable; defaults to winget Godot 4.7.2 exe). `reports/` git-ignored.
- Example test `tests/core/scaffold_test.gd`: 3 pure-logic tests, **green** (`3 test cases | 0 errors | 0 failures`, exit 0).
- 8 stub test scenes in `tools/test_scenes/` (System Specs §12): all load headless, exit 0, no script errors: `movement_playground`, `power_arena`, `combat_arena`, `destruction_range`, `heat_sandbox`, `director_sim`, `boss_conductor`, `customization_room`.
- Perf overlay `tools/perf_overlay/perf_overlay.gd` (`class_name PerfOverlay`, CanvasLayer): FPS, frame ms, VRAM, active 3D physics objects. Attached to `movement_playground` only; NOT an autoload, NOT in main scene; text refresh throttled to 4 Hz (exportable).
- `assets/{models,audio,vfx}/` + `assets/README.md` conventions. Removed now-redundant `.gitkeep` files (tests/, tools/test_scenes/, assets/).
- Docs: `AGENTS.md` §3 + `README.md` commands/framework/status updated to the real gdUnit4 setup; sprint checklist closed out.

**Decisions**
- **gdUnit4 over GUT**: already installed/proven on this machine at the exact engine version (FIRSTBLOOD Sprint 10, D-032); zero new dependency risk. Revisit only if it breaks on 4.7 point releases.
- Suites mirror runtime dirs under `tests/` (`*_test.gd`, `extends GdUnitTestSuite`) — same convention as FIRSTBLOOD, so future system tests (cooldowns, heat decay, plot advance, save migration, rewind buffer) slot straight in.
- Overlay placement: manual attach per test scene beats an autoload (AGENTS.md §13 asks first for new autoloads anyway; debug tooling must never ship in the main scene).

**Critique**
- Feel: n/a (no playable content yet).
- Bugs found+fixed: `Performance.PHYSICS_3D_ACTIVE_BODY_COUNT` does not exist in 4.7 (parse error caught by the playground load test). Probed `ClassDB` enum `Performance.Monitor` → correct name is `PHYSICS_3D_ACTIVE_OBJECTS`. Fixed; playground now error-free. Lesson banked: verify engine API names by execution, not memory.
- Ideas: none out-of-scope spotted; nothing to `docs/ideas.md` yet.

**Verification (all exit 0)**
- `godot --headless --path . --quit` import check: clean.
- `tools\testing\run_tests.cmd`: 3/3 passed.
- 8 stub scenes via `godot --headless --path . <scene> --quit-after 5`: all exit 0, no `SCRIPT ERROR`.
- No new tuning values, no gameplay code; performance cost = none (editor plugin + debug-only overlay in one test scene).

**Known limitations**
- Test scenes are empty roots (no geometry) — content arrives with M1+.
- `run_tests.cmd` default `GODOT_BIN` is this machine's winget path (override env var).
- gdUnit4 headless prints a harmless "Remote Debugger: Unable to connect" line; suites still exit 0.

**Next**
- Sprint 02 = Roadmap **M1 Movement Playground [GATE]**: `PlayerIntent` (controller+KBM), player state machine (ground/parkour/airborne/flying), third-person camera + FOV, tuning resources, playground courses. This is the make-or-break milestone: do not proceed to M2 until movement feels good for 10 objective-free minutes at <16.6 ms frame time.

---

## 2026-12-13 — Sprint 02: M1 Movement Playground [GATE — owner playtest pending]

**Shipped**
- `PlayerIntent` (`player/player_intent.gd`): sole `Input` reader; move/look/buttons + mouse-look accumulation; scramble system per Specs §1 (swap/invert/rotate/lag/blank, ≤4 s clamp, 6 s per-type cooldown from expiry, single hostile at a time, `scramble_changed` signal). Lag = timestamped sample queue in `feed_frame()`; synthetic-frame testable.
- InputMap actions (12) written into `project.godot` via throwaway `ProjectSettings` generator (deleted after use; runtime-probed: all actions+events load). `cam_first_person` = F / joypad Start in M1 (GDD LT-aim comes with M2 powers).
- `MovementTuning` (`data/tuning/movement_tuning.gd` + generated `.tres`): all Specs §2 numbers as exports; jump-velocity + FOV helpers. No movement numbers in code.
- State machine: `PlayerController` + `player/states/{grounded,parkour,airborne,flying}_state.gd` (one script per state). Slide (momentum-gated ≥10 m/s), vault/mantle (raycast-probed tops, scripted hop arcs), wall-run (side rays + press-to-wall + wall-jump), coyote+buffer jump, flight (hover/cruise, turn-rate-limited steering, ascend/descend). `CombatDash/Stunned/Suppressed` = reserved enum stubs for M2/M9.
- `CameraRig` (`player/camera_rig.gd`): SpringArm collision, speed pullback+FOV, mouse/stick look, FP flight toggle (mesh hides). Body itself never rotates (only `MeshPivot`), so yaw==camera yaw for wish directions.
- Autoloads (new, flagged): `GameState` (`players[]`, register/unregister in controller) + `EventBus` (`player_state_changed`, `player_hard_landed`).
- Playground: code-built courses (vault wall, mantle steps, gap platforms, ramp, wall-run wall, flight rings, tiny block), spawn, HUD (state/speed/camera/scramble), F1–F5 scramble demo, hard-landing print hook. PerfOverlay retained.
- Tests: `tests/player/player_intent_test.gd` (8) + `tests/player/movement_tuning_test.gd` (4). Suite total **15/15 green**.

**Decisions**
- Takeoff: tap = jump, **hold jump airborne = fly** (pop assist). Literal ground-hold takeoff is ambiguous vs the jump pulse; revisit only if playtest hates it.
- States as `RefCounted` logic objects (no per-state Nodes) — cheap, testable, AGENTS.md "one script per state when practical" satisfied.
- `.tres` + InputMap generated by throwaway scripts, not hand-serialized (engine-correctness > hand-editing `Object(...)` blobs). Generators deleted; artifacts committed + probed.
- Controller calls `intent.poll()` explicitly (parent-first tree order would otherwise lag input a frame; explicit poll is deterministic and test-friendly).

**Critique**
- Feel: **UNKNOWN until owner gate playtest** — this is the milestone gate; machine verification cannot judge fun. Run: `godot --path . res://tools/test_scenes/movement_playground.tscn`.
- Bugs found+fixed:
  1. `get_gravity()` name clash with inherited `PhysicsBody3D.get_gravity()` (parse error) → renamed `get_gravity_strength()`.
  2. Scramble cooldown never started at expiry (caught on review before tests) → cooldown set in expiry branch.
  3. Probe artifact (not a game bug): custom `SceneTree` main-loop scripts compile before autoload identifiers register (`GameState` not found). Scene-based probe fixed it — normal boot unaffected (all suites/playground green).
- Watch item: synthetic drive pressing jump mid-vault showed one vy spike (+25.9 m/s sample) — scripted-move × jump-buffer overlap suspect. Check vault feel first in playtest.
- Ideas: camera roll on wall-run + lock-on stay M3; nothing filed to `docs/ideas.md` yet.

**Verification**
- `godot --headless --path . --quit`: clean. Editor import: clean.
- `tools\testing\run_tests.cmd`: **15/15 passed, exit 0** (3 scaffold + 8 intent + 4 tuning).
- Playground load `--quit-after 120`: exit 0, no script errors.
- **Synthetic-input probe** (scene-based, `Input.action_press` drive @ fixed-fps 60, deleted after use): LANDED_IDLE Grounded@(0,0,6) → SPRINTING z 6→−3.3 in 1 s Grounded → FLIGHT_CHECK **Flying** y=13.8 → HOVER_IDLE Flying, vel 0 (altitude held, y=24.1) → DESCENDED vel.y=−14.0 (exact tuning descend speed) → FINAL still Flying hovering after release. Every implemented state exercised headless with zero script errors.
- Performance: overlay exists; playground is ~15 static boxes — no perf risk expected, but the <16.6 ms criterion is part of the pending owner gate readout.

**Known limitations**
- No animations/mesh art (capsule + nose box); facing/feel will transform with M6/M10 assets.
- Vault/mantle/wall-run are kinematic assists, not IK climbs; scripted moves drive via velocity (collision can fight them on weird geometry — watch item above).
- Joypad mappings untested on physical hardware here (events registered; feel/deadzone = owner gate).
- Streaming speed cap (`max_safe_speed`) not wired — cruise 60 m/s is tuning-capped only until M5.

**project.godot changes:** `[input]` 12 actions (generated+probed); `[autoload]` GameState+EventBus. No physics/render changes.

**Next**
- **OWNER GATE PLAYTEST (blocks M2):** 10 min in the playground; critique in feel/bugs/ideas buckets → tuning tweaks (`data/tuning/movement_tuning.tres` is the knob) or Sprint 03 fixes. Then Sprint 03 = Roadmap **M2 Powers and Time**.

---

## 2026-12-13 — Sprint 02 gate addendum: owner PASS + polish (`sprint-02-gate-polish`)

**Owner verdict:** fun, felt good on keyboard AND controller. **M1 GATE PASSED.** Notes + diagnoses:

1. *"Accidental fly when just trying to jump"* — flight engaged on the first airborne held frame. Fix: `flight_takeoff_hold_time` (0.4 s continuous airborne hold + not-rising-fast) in tuning/.tres; probe-verified (0.15 s hold = plain jump arc vy+4.1; 0.83 s = Flying, ascend at exactly 14.0 m/s). Ledge walk-off + hold still flies (owner liked it — kept).
2. *"Small ledge didn't parkour up; a taller wall right before worked"* — chest ray at y=1.0 passes over sub-1.0 m ledges (and grazes the exactly-1.0 m vault wall). Fix: `WallRayLow` (y=0.35) + unified `get_forward_obstacle()`; vault threshold rel>0.05. New 0.5 m step block in playground; probe-verified traversal (y=0.5009 on top, exits the far side).
3. *"Press A against tall wall → fly up significantly faster"* (and a mystery F5 flight) — scripted vault/mantle recomputes velocity from position error; collision stalls fed back into a launch spike. Fix: jump press cancels scripted moves into a normal jump + commanded velocity clamped to 2× average scripted speed (floor 10 m/s). Also Blank now suppresses held jump (was pulse-only, so flight-engage/ascend leaked through Blank).
4. *Scrambles undiscoverable on controller* — F1–F5 are keyboard-only; added D-pad (L/R/U/D) + Back mappings in playground, rewrote HUD help with per-scramble effects (Swap/Invert/Rotate180/Lag200ms/Blank, 3 s). Primer for owner: Swap swaps jump/slide buttons; Invert flips forward+look; Rotate spins stick 180°; Lag delays inputs 200 ms; Blank kills jump. All capped 4 s / 6 s cooldown / one at a time (Specs §1).

**Verification:** editor import clean, import check exit 0, tests **15/15** (updated Blank-held + takeoff-hold asserts in script AND `.tres`), probe2 evidence above, zero script errors. Probe files deleted after use.

**Next:** Sprint 03 = Roadmap **M2 Powers and Time** (slow-mo spike first, per Roadmap).

---

## 2026-12-13 — Sprint 03: M2 Powers and Time

**Shipped**
- `TimeService` autoload (`core/time_service.gd`): sole writer of `Engine.time_scale`; real-clock expiry; compensation = clamp(1/scale, cap 4); `slowmo_changed` signal.
- Player compensation in `PlayerController` (player-time sdelta for states/timers/intent; velocity scaled only around `move_and_slide`) + camera stick-look compensation in `CameraRig`.
- Data model (`powers/`): `AbilityDef`, `EffectDef` (5 kinds), `HeroDef`. Data generated into `data/abilities/{punch,slam,laser,clap,slowmo}.tres` + `data/heroes/flier_bruiser.tres` by throwaway generator (hero references ability files via ext_resource — fixed after first gen embedded copies). Unlocks per GDD (punch 1, slam/slow-mo 3, laser 5, clap 10); punch+slow-mo cooldown-based, others energy+cooldown (M2 data choice, tuning lives in .tres).
- `AbilityRunner` (player child): energy 100 (5/s out / 2/s in-combat), cooldowns, XP/level stub (need=100×level), unlock gating, effect execution (layer-4 shape-query damage + knockback to `take_damage`, punch lunge, beam/ring/burst VFX with owned lifetimes, slow-mo via TimeService), power-wheel hold/release quadrant casting.
- Intent: `ability_punch/slam/laser/clap/slowmo` + `power_wheel` (J/K/L/U/I+Tab; X/Y/RT/DpadUp/DpadRight/LB), lag-pipelined like other pulses; SWAP scramble documented as jump/slide-only.
- Power arena: static dummy row (60 XP), 2 patrol dummies, spinner AnimationPlayer proxy, ambient particles, HUD (level/XP/energy/cooldowns/slow-mo), wheel quadrant labels, F6 +1000 XP debug, level/slow-mo console echoes. `TrainingDummy`: hp, flash, knockback settle, death fall+3 s respawn, patrol.
- Tests: `time_service_test` (5), `ability_runner_test` (7); intent tests updated for new feed params. Suite **27/27 green**.

**Slow-mo spike verdict (probe, real-clock headless rates, deleted after use):** NORMAL window — player sprint-rate 13.1 m/s, patrol dummy 2.00 m/s (= patrol_speed exactly), spinner 5.03 rad/0.8 s (=1 rev/s). SLOW-MO (0.3×, comp 3.33) — player **14.1 m/s (within 7% of normal)**, dummy 0.63 m/s (~0.3×), spinner 1.54 rad (~0.3×); expiry restored `Engine.time_scale=1.0`. **Approach validated for physics + animation; per-object fallback not needed.** Particles ride engine time scaling (owner visual check in arena); audio pitch deferred to M6 (no assets yet).

**Decisions**
- Linear per-level growth fields instead of `Curve` resources (documented deviation; swap when balance needs shape).
- FX spawn under scene root, never player body (parenting bug caught on review pre-run).
- Costs/cooldowns/unlocks are data; runner bookkeeping is owner-less-safe so tests need no world.
- Wheel = hold + move-stick quadrant + release cast (Up punch / Right slam / Down clap / Left laser); slow-mo stays a dedicated key/Dpad-right. Full radial UI polish → M6/M10.

**Critique**
- Feel: owner arena spot-check pending (non-blocking): cast feel, beam/ring readability, wheel discoverability, slow-mo hitch check on target hardware.
- Bugs found+fixed pre-run: FX parenting (player-local double offset), hero .tres embedding copies instead of file references. Zero script errors in arena/probe runs.
- Ideas: damage numbers + impact package land M3 (already planned).

**Verification:** editor import clean; import check exit 0; tests 27/27; arena 60-frame load clean; spike probe numbers above. No performance regression expected (arena is light; slow-mo compensation is O(1) per frame).

**project.godot changes:** `[autoload]` +TimeService; `[input]` +6 actions (generated+probed previously pattern-repeated; deleted generator).

**Known limitations:** no rewind (cut-list, post-slice); no audio in slow-mo yet; beam alpha doesn't fade (pivot node, frees at TTL — visual pop acceptable M2); dummy `take_damage` via `call()` (decoupling over typing until M3 combat types land).

**Next:** Sprint 04 = Roadmap **M3 Combat and Impact** (`DamageEvent` pipeline, hitstop/shake/distortion package, thug+cop archetypes, combat arena, grabs/throws stub).

---

## 2026-12-13 — Sprint 04: M3 Combat and Impact (+ M2 owner-note fixes)

**M2 owner notes (fixed first, same branch):**
- Wheel aim no longer turns you around: player rooted while wheel held (wish forced zero ground+flight; S/back still selects Down quadrant; right-stick preferred when present). Probe: displacement 0.3 m / yaw Δ0.0 during wheel+S hold.
- Clap projects forward: data `range_m=6, radius=4.5` via throwaway load-modify-save script; runner detonates sphere ahead with force away from player (radial fallback kept for range-0 defs).
- Punch-juggle/hover chains: owner-loved emergent tech — kept deliberately, no change.

**Shipped**
- `DamageEvent` (RefCounted): source/target/amount/type(impact/energy/sonic/psychic/tech)/force_vector/tags + tier helper. Runner builds events per target (melee/slam=impact, laser=energy, clap=sonic); legacy `take_damage` kept as fallback, TrainingDummy migrated onto HealthComponent behind the same `apply_damage_event` contract.
- `HealthComponent`: clamp/die-once/no-post-death-heal/reset semantics, `damaged/died/health_changed`, emits `EventBus.impact_occurred(pos, force_magnitude)` on applied damage.
- Impact package: `TimeService.request_hitstop` (msec expiry, restores slow-mo scale, compensation=1.0 during hitstop so player freezes too, slow-mo requests rejected mid-hitstop), `CameraRig.add_shake` (trauma² FastNoise h/v offsets both cameras), `CombatTuning` resource (hitstop 0.033/0.083/0.15 s, tiers at force 12/22, sparks 6/14/26) + `ImpactService` autoload (tier→hitstop+shake+sparks; bursts freed by ignore-timescale timer). **Deferred explicitly:** sound layers (no audio assets until M6) and screen distortion (M6 look-dev shader) — sprint doc notes both.
- Enemies: `EnemyDef` data (`thug.tres` rusher/melee/flees <25% HP; `cop.tres` ranged standoff 8 m, 0.5 s telegraph hitscan w/ aim error), `EnemyActor` (health comp, knockback+force-scaled stagger, separation cache, death fall+4 s respawn, thrown-impact self+splash). Single-script sectioned states (documented deviation from per-state files; one skeleton shared by archetypes).
- Grab/throw: `GrabController` (player child, named node) — nearest front enemy within 2.4 m held at chest-forward point (damageable while held), press again throws facing×17+up×6; player death auto-releases. Intent `grab` (N/Back) through the lag pipeline.
- Player health (100) + death stub: respawn at first-frame spawn capture with reset (observed live in probe). Cop/thug damage routes through `DamageEvent` with a small horizontal player shove.
- Combat arena: 6 thugs + 3 cops, cover blocks, HUD (HP/alive/state), F7 stress ring (+10 thugs ≈19 actors) for the owner ≥45 fps overlay check.
- Tests: health (4), damage-event tiers (3), combat-tuning (2) → suite **36/36**. (First run: 1 failure = GDScript lambda capture-by-value in the test counter — fixed with FIRSTBLOOD's array-counter pattern; component was correct.)

**Probe evidence (synthetic drive, real-time, deleted after use):** thug Idle→Chase→Attack; punch 50→32 HP (exact 18); player HP 100→88 (thug melee 12); cop Attack pressure (68→44→12 across reports while standing still); grab→thug Held at hold point (held=true, y=1.42); throw→Thrown, 8.8 m travel; wheel-root displacement 0.3 m, yaw Δ0.0; player death→respawn cycles observed; `TIMESCALE_AT_FINAL=1.0` after continuous combat. Probe's last phase hung on a single-shot frame check (probe bug — arena idled/looped deaths until tool timeout, all by-design behavior); evidence above is from the log before the hang. No script errors in any run.

**Decisions:** `take_damage` legacy fallback retained one sprint (dummy/tests); cop fire = analytic hitscan+error (no projectile entities until M5/M7 tech tiers); thrown-impact numbers are first-tune stubs in code constants (promote to CombatTuning when M4 destruction rebalances forces); enemy fill light — no per-enemy lights (VRAM).

**project.godot changes:** `[autoload]` +ImpactService; `[input]` +grab. No physics/render changes.

**Known limitations:** hitscan cops can hit through the aim-error model only (LOS ray is world-masked; no crouch/cover states); thrown-enemy splash uses one sphere query at impact frame; player death stub (proper respawn points M7); sound/distortion deferred as above; 20-enemy fps is owner-overlay-verified, not headless-assertable.

## 2026-12-13 — Hotfix: cast-denied feedback + combat-arena F6 (owner report)

Owner playtested combat arena: only punch worked, slam/laser keys "did nothing". Root cause (verified in code, not user error): player starts Lv1 in every scene; slam/slow-mo need Lv3, laser Lv5, clap Lv10; mana… XP only crawls via kills (thug 40) so a fresh arena run has punch-only for many kills — AND the combat arena lacked the power arena's F6 debug-XP key, AND failed casts were completely silent.

Fixes (`fix-cast-feedback`): `AbilityRunner.cast_denied(def, reason)` signal (locked/energy/cooldown/missing) + red HUD line in BOTH arenas ("Laser locked (needs Lv5)" etc. for 2 s); F6 +1000 XP added to combat arena; combat HUD now shows player level; help text states unlock levels. Test added (`test_cast_denied_emits_reason`); suite **37/37**. Arena reload clean. Punch-juggle praise already logged in Sprint 04 — unchanged.

## 2026-12-13 — Hotfix 2: laser beam tree error + "invisible enemies" (`fix-laser-beam`)

Owner reports: (1) laser throws `!is_inside_tree()` at `_spawn_beam` — beam pivot's `global_position` was set before entering the tree. Fixed by add-child-first ordering. Verified headless: all five abilities cast true, zero tree errors, timescale restored.
(2) "Invisible enemies" in combat arena — diagnosed via two real screenshots (probe scenes, deleted after): living enemies render fine (swarm + sparks + HUD count agree). Culprits were edge cases: corpses rotated about the feet pivot sank half under the floor (fixed: lift pivot +0.4 while falling, reset on respawn; same fix in TrainingDummy), and fled thugs stranded at arena edges alive-but-unfindable (fixed: Idle leash — actors >12 m from home walk back). Probe-launched corpse (intentional 30 m/s test force) confirmed death/respawn flow; not a game bug.
Bonus fix from laser probe: casting slow-mo during a hitstop silently ate its cooldown (TimeService rejected internally). Now slow-mo requests during hitstop QUEUE and start on expiry (`_has_pending_slowmo`, cleared by stop). New unit test; suite needed hitstop-pump isolation helpers (combat-suite impacts leak 33 ms hitstops across suites) — **38/38 green**.

## 2026-12-13 — Sprint 05: M4 Destruction Proof [GATE — owner fps/feel pending]

**Shipped**
- `BuildingDef` + `test_tower.tres` (12×8×12 m, 5×4×2=40 chunks, floors=regions, seed 20261213). `DestructibleBuilding` grid-fractures it in `_ready`: frozen `BuildingChunk` RigidBodies (layer 4, mask 5, per-chunk mass/tint, alpha-capable materials for pool fades).
- Damage routing chunk→building: region HP−amount, `building_damaged` + `impact_occurred` emits, crack tint per region, tiered detach (light 0 / heavy ≤2 @3.2 m / massive ≤5 @5 m, CombatTuning thresholds), region-zero collapses the floor and unsupported floors above chain-collapse. States Intact→Cracked→Breached→Collapsing→Rubble (+`building_collapsed` once). Detach impulse = event dir × magnitude×0.7 + seeded spread; dust bursts per chunk.
- `DebrisPool`: cap from `DestructionTuning` (200 hard, 6 s ghost fade); register converts oldest overflow synchronously (freeze + collision-off + fade + free). `active_count()` for HUD/tests.
- `DestructionRegistry`: snapshot {state, detached keys, region_hp[]} by building ID, versioned JSON save/load (v1; mismatch rejected — migration seam documented for M10).
- Plumbing: `DamageEvent.hit_position/has_hit_position` (back-compat trailing params), runner stamps sphere centers (laser hits exact), player + enemy masks include layer 4 (buildings/actors solid; debris can land on you).
- Range scene: tower + HUD (state, detached/total, active/cap, per-floor HP), F8/F9 save/load, F6 debug XP reminder in help.
- Tests: building states (4), pool cap (2), registry dict+JSON+version (3), tuning (2) → **49/49**.

**Probe evidence (windowed synthetic drive + screenshot, deleted after use):** SETTLE Intact 0/40 → light CRACKED 0/40 → heavy BREACHED 2/40 (pool_active=2) → massive region kill → **Rubble 40/40, pool_active=40**, snapshot→fresh building restores Rubble/40 identical. Screenshot at collapse+0.5 s shows just-detached silhouette (chunks separate over following seconds in play) and ground floor crack-darkened. Zero script errors.

**Decisions:** frozen-rigidbody chunks (one node type attached/detached, no reparenting); grid fracture now, mesh-fracture pipeline seam kept in BuildingDef; cascade HP zeroed on collapse (HUD honesty fix from screenshot); laser=pure chip vs buildings by tier math (force 6 = light) — smashers breach, thematic; no Decals/audio until M6.

**Critique:** feel/perf UNKNOWN until owner gate — specifically: does a full 40-chunk collapse hold <16.6 ms and recover <2 s on the target machine (overlay top-left in range)? Does repeated slam/clap spam (stress) settle into ghost-rubble gracefully at cap? If perf fails, Roadmap-prescribed levers in order: fewer chunks (def grid), cap↓ (tuning .tres), particle fakery↑, fewer destructible buildings.

**project.godot changes:** none (no new autoloads/input; signals in code only). Collision-mask changes are scene/code-side (player.tscn mask 1→5, combat-arena enemy builder mask 1→5).

## 2026-12-13 — Hotfix 3: range F6/denied feedback + collapse scatter (owner report)

Owner: punch worked (crack tint ✓, boxes scattered behind ✓) but slam/clap "didn't work" and "the tower didn't fall/disappear". Two root causes:
1. **Slam/clap silent-lock again, scene-specific:** destruction range help promised F6 but the handler was never wired there (only F8/F9), and the range had no denied-cast HUD. Fixed: F6 +1000 XP wired, denied label + runner connection (same pattern as both arenas), help text corrected.
2. **"Tower didn't fall" was real-feeling, not a freeze bug:** instrumented probe proved chunks detach (freeze=false, sleeping=false), integrate gravity (y 10.5→2.0), and rest correctly. The problem was choreography: collapse impulse was only 4 m/s straight-ish down, so 40 chunks pancaked into a tower-shaped pile in the same footprint — reads as standing from the front. Fix: region-collapse detach now adds radial-outward scatter (3–7 m/s from building axis) + spread. Re-probe screenshot: tower visibly gone, rubble burst across footprint, regions all 0. Punch-grind chain re-verified (8 punches → Rubble 40/40). Suite **49/49**.

## 2026-12-13 — Sprint 06: M5 City Slice and Streaming (+ M4 gate PASSED by owner)

**M4 gate:** owner playtested destruction (post scatter fix) — "gate passed, looked good". M4 closed; collapse fps accepted on owner pass.

**Shipped**
- `CityDef` + `slice_city.tres`: 5 chunks × 100 m (Ruined Core center/spawn, Market N, Rail E, West generic, Club S), parallel coord/kind/seed arrays.
- `CityChunkBuilder`: seeded per-kind blockout (building slots off road bands; ruined rubble/crater/tilted; market awnings/stalls; rail warehouse/containers/rails+MultiMesh ties; generic towers; club facade+neon) + 3 interiors (club ring/stage/bar, apartment partition rooms, lab tables/glow pillars) + doors (Apartment/Office→apartment alt-entry, Lab, Club) + crowd-lite pedestrians/cars (waypoint movers, no bodies).
- Generation pipeline: throwaway scene-boot generator packs builder output to `world/chunks/*.tscn` (17–49 KB) + `world/interiors/*.tscn`. Two generator pitfalls found+fixed: `-s` SceneTree mode can't compile autoload-referencing scripts (use scene boot), and `pack()` drops non-owned runtime nodes (recursive owner assignment before pack).
- `ChunkStreamer`: threaded loads (`load_threaded_request`), 3×3 radius + 1.5 s velocity prediction, ≤2 instantiations/frame, unload hooks; pure static `needed_chunks`/`compute_max_safe_speed` (60/30/12 tiers) unit-tested. `FlyingState` clamps target speed via existing move_toward (smooth).
- City slice: spawn Ruined Core, Test Tower injected into ruined chunk (snapshot on unload → restore on load via registry hooks), DebrisPool, portal manager (threaded interior load at far origin 1000,0,1000; city streams out/in around you; facing+position restored), HUD (chunk/loaded/cap/interior + denied line), F6 debug. **Screenshot-caught fix:** slice shipped without sun/sky (near-black city) — environment rig added, re-shot lit.
- Door robustness fix from probe: overlap polling in `_physics_process` — teleporting into a door during the 1 s cooldown eats edge-triggered `body_entered` and standing inside never refires; poll after cooldown.
- Tests: streamer math (5), builder shape (3) → **57/57**.

**Probe evidence (windowed, deleted after use):** SETTLE all 5 chunks → tower heavy-damaged (Breached, 2 detached) → teleport beyond slice: **0 loaded** → return: chunks reload, **tower restored 2 detached via snapshot** → market position unloads club chunk → club door (50,1.3,136.4) → threaded enter at (1000,0.4,1005.5) → exit door → **returned 0.27 m from door**. Zero script errors. Spawn screenshot verifies lit blockout + tower + rubble.

**Decisions:** interiors at far world offset in the SAME scene (no scene swap — streamer logic stays single-path; unloads city while inside by design); tower lives inside its chunk node (freed with it, snapshot is the persistence); crowd has no collision/navmesh (M8); chunk scenes generated-now/packed (M6 swaps builder internals freely).

**project.godot changes:** none.

**Known limitations:** blockout graybox only (M6 look); Borders: flying beyond slice edge unloads everything into void ground (fall to y−∞ soft-lock? ground slab only in chunks — player falls until… chunks reload when returning? If player falls below, streamer needed set follows falling pos x/z still in last chunk → ground chunk stays loaded under… actually falling THROUGH the slab impossible (collision) unless beyond edge: beyond-edge fall = void until steering back — acceptable M5, kill-plane/respawn handling folds into M7 respawn work); interiors: 3 built +1 alt-entry (5-door target in sprint doc = 4 doors delivered).

## 2026-12-13 — Sprint 07: M6 Look Development (owner direction pick pending)

**M5 gate:** owner passed ("everything looks great") with one note — doors detached from buildings. Fixed here.

**Shipped**
- Door fix: `_door()` now fuses a host building block behind the facade (flush front face); screenshot-verified at Market apartment door (reads as entrance annex). Chunks regenerated (scene-boot generator + recursive owner fix carried over).
- Look experiments in `look_stress_shot` (keys 0–3): RAW / GRADE (ACES, contrast 1.12, saturation 0.85, fog) / INK (grade + inverted-hull outlines) / TOON (`assets/shaders/comic.gdshader`: 2-band diffuse, halftone shadow dots, fresnel rim-to-dark). Shader iterated twice from screenshot evidence (typed-declaration syntax error → plain declarations; blown-out exposure 1.0→0.62→0.4 + shadow floor). Final mode-3 shot: hues retained, halftone speckle visible, flat comic read.
- Tentative winner INK applied to city: `CityChunkBuilder.USE_OUTLINES=true` (inverted hulls on buildings/door hosts), city env grade+fog in `city_slice`. Flip = one const + regen.
- Power VFX identity: rig-driven slow-mo grade (saturation 0.45/contrast 1.18 while `TimeService` slow-mo runs, restored after — all scenes, no per-scene wiring), flight speed-line particles past cruise ratio 0.65 (3P only).
- `docs/style-guide.md`: palette anchors, per-system rules, effect color language, budget notes, decision checkbox for owner pick.
- Tests: suite **57/57** unchanged (visual work; shader compile + all modes probe-verified error-free).

**Critique:** mode 1 vs 2 difference is subtle at blockout scale (outlines thin on huge boxes — will read stronger on detailed meshes); mode 3 flatness is the boldest departure and the most expensive to art-direct consistently (every material becomes shader-driven). Recommendation stays INK: cheapest, keeps standard materials/lighting pipeline, silhouettes pop for flight readability. Owner pick locks the guide; losers remain in stress scene as regression reference.

**project.godot changes:** none.

## 2026-12-13 — M6 direction LOCKED: INK city / GRADE interiors (`m6-direction-lock`)

Owner pick: "lets go your recommendation, I did like 1 grade as well — we could do grade interiors, ink city?" Locked as hybrid. Implementation: exteriors already INK (outlines + grade env); interiors verified outline-free except the exit-door host sneaking one in — fixed via `_door(..., outline_host=false)` for interior exit doors + full regen (scene-boot generator, owners set). Interior screenshot (club): GRADE read confirmed — muted grade, neon practical pop, no outlines, city streamed out (Loaded 0). Stress-scene labels updated (mode 2 = OWNER PICK). Guide Decision ticked with date. Suite **57/57**, import clean. Note: interiors currently lit by ambient/sky only (dim club mood is readable; practical interior lights join the later art pass, not M6 scope).

## 2026-12-13 — Sprint 08: M7 Heat and Police

**Shipped**
- `HeatService` autoload + `HeatTuning` (.tres drift-guarded): value 0–100, tiers 10/30/50/70/90, villain multiplier seam (1.0 now, 1.5× tuning ready for M10 flag), own + EventBus `heat_changed`.
- `PoliceDirector` (city + sandbox): tier composition T1 2 cops / T2 +2 armed +2 barricades / T3 +1 dampener (despawn farthest on drop), spawn ring ground-raycast placement, witness LOS<35 m, decay grace 20 s→1/s near / 3/s far, hidden (indoors meta or grounded+still+unseen 2 s) grace 5 s ×2 rate, district-cell change −15 unseen (10 s cd). Pure static `decay_amount()` unit-tested.
- Heat sources: building heavy-hit +2 / collapse +8 (EventBus), attack police +10 / kill +25, civilian +5 (2 s throttle) / +15 — all attributed via `EnemyActor.damaged_by(event)` source==player.
- `EnemyFactory` shared builder (combat arena refactored onto it); defs unified under `data/enemies/` (probe caught sprint-04 thug/cop living in `ai/enemies/` — moved, references audited, arena reload verified clean).
- Dampener: unit carries destroyable emitter (30 HP, cyan→red overheat→gray dead); field 9 m suppresses flight+casts, exposure cap 4 s×strength (strength −3%/level, floor 40%), 8 s overheat with steam; emitter kill = permanent field down + unit flees. Player: `is_suppressed()` gates flight-engage, forces FLYING→AIRBORNE, casts denied `suppressed` (HUD line in all 4 scenes).
- Respawn: per-chunk markers (builder) + sandbox markers; death → nearest marker (pure static helper, tested), health/state reset, heat→0.
- Sandbox: tower+cover+4 tracked civilians+director, HUD (heat/tier/decay-state/suppressed/counts), F9/F10/F6 debug.

**Probe evidence (deleted after use):** SETTLE heat 0 → set 55 → tier 3 composition **Cops 2 Armed 2 Damp 1** → step to emitter: SUPPRESSED + punch cast=false → held: OVERHEATED released → emitter destroyed: field stays off at point-blank → lethal: RESPAWNED at nearest marker (0,0,12), HP 100, heat 0. Suites **66/66** (heat tiers/mult, decay grace/rates/hide, suppression strength/cap, tuning, nearest-respawn). Two compile bugs caught pre-probe by tests/import (1-arg tier call in service _ready; Node lacking get_world_3d in director — fixed via root viewport).

**Decisions:** director is sole heat writer (debug keys excepted); building chip damage <20 free (heavy-hit threshold literal); dampener unit itself also melee-capable at point-blank (attack_range 2.2) so cornering it isn't free; civilians use EnemyActor+flee-forever def (no separate civilian AI fork).

**project.godot changes:** `[autoload]` +HeatService. No input changes.

**Known limitations:** no helicopters/barricade *AI* (props only), tier 4–5 unspawned (composition caps at T3 by design until post-slice), villain multiplier inert until M10 flag, crowd-lite pedestrians in city chunks are NOT the tracked civilians (visual only, no heat) — tracked civilians live in sandbox for now; city civilian actors join with M8 encounter pool.

## 2026-12-13 — Sprint 09: M8 World Director and Villain (+ M7 field-visual fix)

**M7 owner note fixed:** dampener field was invisible — now a translucent dome on the emitter (faint cyan live / brighter suppressing / red overheated / hidden destroyed; visible from inside via cull-disabled).

**Shipped**
- `PlotDef`/`PlotStageDef` + `conductor_plot.tres`: Recruit (defeat 3 controlled civilians, Market) → Build (destroy 2 relays, Rail) → Strike (survive 2 waves, Rail), 240/300/360 s.
- `WorldDirector` autoload (inactive until configure): plot loop (ignored→blight+15/20, foiled→blight−10 + rank down), encounter evaluator (30 s tick, 60 s quiet, ≤1 active here vs spec ≤2, flee>80 m fails +2 blight), weighted table adjusted by district blight (×2 agents ≥50) and heat tier (×1.5 rival ≥T2), Power Rank 1–5 (death-edge poll during villain content, 10-min cooldown; down on foil/agent-clear), Blight per chunk coord (env grade tiers: sat .85→.4/fog 140→30 by tier, graffiti slabs ≥51, cleared <51), versioned JSON persistence (stage/rank/blight; restore respawns objective).
- Encounters: Street Crime (thug+civilian victim; completes on hostile-clear), Villain Agent (2–5 controlled civilians scaling with rank), Rival Hero (fast ranged def), Fight Club (pending flag → spawn 3 fighters on club-interior entry via city portal hook).
- `RelayObjective` (40 HP StaticBody, topples on death, destroyed signal) for Build stage.
- City integration: configure + save-load on boot, HUD plot/rank/blight line, F4 advance / F5 foil / F8 save / F9 load debug, club hook. Director sim scene (20× clock, districts-scale ground, tower, F2/F3/F8/F9).
- XP: director/police kills grant runner XP in city/sim now (was arena-only).

**Probe evidence (sim, synthetic kills, deleted after use):** Recruit→foiled, Build relays=2→foiled, Strike waves 1/2→2/2→foiled→plot complete; forced street-crime cleared; snapshot restore OK (stage −2). **Bugs caught by probe:** (1) configure() during scene `_ready` propagation → add_child("busy") orphaned objective actors + transform errors — all director spawns now deferred via `call_deferred`; (2) street-crime never completed (civilian counted as remaining hostile) — completion now hostile-based.

**Decisions:** one active encounter (spec allows 2; slice keeps readable), blight visuals = env grade + proc props (no per-chunk materials), rank-up only on death-edge during villain content (plot-success-by-timeout doesn't raise rank), director purely scene-configured autoload (arenas unaffected).

**project.godot changes:** `[autoload]` +WorldDirector.

**Known limitations:** Strike "tower grounds" has no physical broadcast tower prop yet (M9 boss arena builds it); blight gameplay hazards (hostile crowds at ≥76) not wired — visual tiers + encounter weighting only; plot persists via its own JSON until M10 unified save.

## 2026-12-13 — Sprint 10: M9 The Conductor Boss (+ playtest backlog started)

Owner note: Sprint 09 not yet playtested — keep a running backlog instead of pausing. `docs/playtest-backlog.md` created (Sprint 09 items + Sprint 10 items + carried M5/M6/M7 checks); sprints continue, notes fold back here.

**Shipped**
- `ConductorBoss` (self-building hover actor, `BossTuning` data): standoff hover orbit + periodic teleports; phase thresholds 66%/33% with transition stagger + bursts.
- P1 Static: telegraphed scrambles (1 s antenna/HUD warning, kinds cycle swap/invert/rotate, 8–10 s) + controlled-civilian minions (25 s, cap 4, XP on kill).
- P2 Echo: Backlash aura cycles (18 s period, 4 s): hitting him reflects 5% player max HP (floor 10% — can never kill), staggers player 0.6 s (new STUNNED branch in controller), boss takes 30%; fast movement (>4 m/s) during aura charges Reversal (3 s of movement) → shell shatters, 3 s stagger, ×1.5 damage taken.
- P3 Chorus: scrambles 5–7 s incl. lag, psychic pulse (1 s ground-ring telegraph; grounded-in-radius takes 18 + shove, airborne dodges), controlled-super reinforcement (30 s, one alive).
- Relays: destroying an arena relay staggers boss 2 s + resets scramble timer (all phases).
- Accessibility (`GameState`): scramble FULL/REDUCED (×0.5 duration, gentler rotate/lag params)/WARNING_ONLY (telegraph only, intent untouched) + `shake_scale`/`hitstop_scale` wired (rig/ImpactService multiply). Arena F4 cycles; M10 settings menu persists later.
- Defeat: slow-mo beat, plot resolved via `WorldDirector.on_boss_defeated()` (stage spent, blight −20 everywhere).
- Arena scene: broadcast tower prop, 3 relays, HUD (HP/phase/telegraph/scramble/Backlash+Reversal %/mode), R reload, F6 XP.
- Tests: scramble duration per mode/rank (cap 4.0), reflect floor boundaries, boss tuning drift guard → **74/74**.

**Probe evidence (deleted after use):** Rotate scramble applied (3.0 s) → expired clean; reflect at 15 HP → landed exactly 10 (floor) with boss resisted −3; continuous-sprint Reversal → vulnerable hit −15 (×1.5); phase 3 at frac 0.303; WARNING_ONLY: telegraph shown, intent stayed clean; lethal → defeated + WorldDirector hook fired. Probe sequencing caught its own flaw (hitting boss during stagger = ×1.5 lethal — correct game behavior, probe waits out stagger).

**Decisions:** boss as standalone actor (not EnemyActor subclass — hover/teleport/phases don't fit its state machine; minions reuse EnemyActor); scramble application failures (cooldown/active) silently consume the cycle (boss retries next interval); pulse grounded-only damage (airborne = clean dodge, per spec counterplay); player stagger reuses reserved STUNNED enum with a decay branch (states untouched).

**project.godot changes:** none.

**Known limitations:** no Choir named lieutenants (M10), no boss voice/intro (M10), accessibility settings not persisted (M10 menu), boss hover ignores collision with tower/relays (floating body, visual only overlaps possible at standoff range).

## 2026-12-13 — Sprint 11: M10 Story Slice

**Shipped**
- `SaveSystem` autoload: versioned JSON (player/story/world_director/destruction/heat-recorded), atomic tmp+rename writes, `migrate()` seam (v1 identity, unknown versions rejected), settings file (scramble mode/shake+hitstop scales/volume/fullscreen, applied at boot, headless-guarded window calls). Death/load resets heat per spec. Registry joins the `destruction_registry` group for collection.
- `Customization` component (controller-created): name/pronouns/3 bodies/4 faces/4 hair styles+colors/4 costume schemes/cape/mask, clamped cycles, dict + standalone JSON round-trips, visual application (pivot scale, head/hair variants, cape, mask, costume materials). Mirror room scene (broken mirror, name LineEdit, F8/F9 appearance save/load) + opening Tab panel sharing the same gated input.
- Story core: GameState flags + reputation (−100..100); `MissionDef`/`MissionStepDef` data; `MissionRunner` (zones/dialogue/choice/enemy spawns/NPC/clue kinds, checkpoint meta consumed by controller death before marker fallback, flashback label, per-step autosave); `NPCActor` (nameplate), `LoreClue` (rung-tagged pickup).
- Opening diorama (`opening_mission`): Wake Up (move zone → fly ring + flashback → cop ambush → Market → Dell choice ±15 rep) chained into Static (Tam dialogue → 3 controlled civilians → Metronome lieutenant → evidence-photo clue + black-van flashback). Towervista + pool/registry included; F6 XP.
- Intent `interact` (E/Dpad-Left) through the pipeline.

**Probe evidence (deleted after use):** customization save→mutate→load restored name/costume in-scene; Wake Up zones advanced (fly flashback fired), cops cleared, choice set rep −15 + flag; Static: Tam talk completed, agents + Metronome defeated, clue collected (flag + autosave file exists). Suites **81/81** (save round-trip/version-reject/settings/reputation clamps, customization cycles/clamps/file).

**Bugs caught pre-ship:** `set_name` collides with `Node.set_name` (renamed `set_character_name` — same class as the Sprint 02 gravity clash); SaveSystem autoload line initially missing from project.godot (test discovery caught it); room `_box` arity (collide param) caught by scene load check; zone `global_position` pre-tree ordering in runner (fixed, probe clean after).

**Decisions:** single save slot file (slots UI = polish), settings applied at boot (no pause menu yet — M11), boss death-respawn stays R-reload full refight (phase checkpoints fold into M11 polish), villain heat multiplier stays 1.0 until the fork flag exists (reputation stub records the choice).

**project.godot changes:** `[autoload]` +SaveSystem; `[input]` +interact.

## 2026-12-13 — Sprint 12: M11 Polish and Demo (vertical slice complete)

**Shipped**
- Perf: PoliceDirector witness LOS throttled to 5 Hz (cached seen/nearest); ImpactService burst pool (10 preallocated → 24 max, round-robin steal) + building dust routed through it (no per-hit/per-chunk allocation); PerfOverlay.attach_to() wired into city/opening/combat/boss/sandbox/range/sim/power scenes; city void-fall safety (last-grounded-spot restore under y<−20).
- `AudioService` autoload: ALL audio synthesized to PCM at boot (thud/slam/laser/clap/swing/whoosh/pickup/denied/telegraph/levelup + 8 s Am–F–C–G pad loop), pooled positional players, wiring to impacts (tier pitch/volume), casts, denials, level-ups, slow-mo whoosh, clue pickups, boss telegraphs. Master-volume/fullscreen settings already round-trip via SaveSystem. Zero binary assets.
- Demo export: `export_presets.cfg` (Windows Desktop → `builds/SuperWorlds.exe`, git-ignored) + README instructions. Attempted on this machine: preset parses, export fails only "No export template found" (templates not installed) — one-time editor install unblocks.
- Tests: audio generation/loop/playback smoke (3) → **84/84**.

**Soak evidence (headless, deleted after use):** 2900 physics frames (~48 s) in the live city — district teleports, slam/clap casts, heat spike 65 (director composition churn), tower collapsed via real casts to Rubble, heat decayed 65→18. **Zero script errors.** Callback-interval avg 16.7 ms is the fixed-timestep artifact (not a work measurement); max 20.9 ms spike in the collapse window. GPU frame/VRAM budget proof remains owner-overlay territory (backlog carried items).

**Decisions:** procedural audio over asset pipeline for the slice (M12.1/later can swap streams 1:1 — names are the contract); burst pool cap-steal beats unbounded growth; demo binary deferred to template install rather than vendoring templates in-repo.

**project.godot changes:** `[autoload]` +AudioService; `.gitignore` +`builds/`.

**Known limitations:** no recorded music/SFX assets (all synth), no trailer capture (owner records from demo), tutorial hints reuse existing help labels (dedicated onboarding pass rides backlog notes), interior practical lights still ambient-only.

**Next:** **Sprint 12.1 (owner-driven):** play `docs/playtest-backlog.md` (S9 free-roam, boss fairness, M10 no-help run, carried M5/M6/M7 checks) and drop notes — fixes/polish land in 12.1. Vertical slice (M0–M11) is code-complete. — one pre-fractured building (30–60 chunks), damage regions + state machine, debris pool + hard cap (200), dust/decals (cheap), persistence by building ID, destruction range. Gate: full collapse within frame budget + cap holds under stress.
