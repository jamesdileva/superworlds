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
