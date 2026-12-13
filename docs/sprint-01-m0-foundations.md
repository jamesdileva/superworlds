# Sprint 01 — M0 Foundations

*Roadmap milestone M0 (see `Superhero Open World Roadmap.md` §M0). Sprint loop: plan → scope → implement → verify → commit → push. Logged in `worklog.md`.*

**Goal:** project launches, tests run, and an agent can follow `AGENTS.md` to add a trivial feature without help.

**Size / time:** S — about 1 week part-time.

## Scope (in)

- [x] Godot 4 project + folder structure from `AGENTS.md` §4 (minimal `project.godot`, Forward+, Jolt; `.gitkeep` skeleton) — done in Sprint 0 bootstrap, verify import passes.
- [ ] **Decide test framework: GUT vs gdUnit4** — pick one, record rationale in `worklog.md`. Criteria: headless CLI runner, works on Godot 4.7, simple enough for logic tests (cooldowns, heat decay, plot advance, save migration, rewind buffer).
- [ ] Install the chosen framework under `addons/`, add **one passing example test** in `tests/`, wire the headless test command in `AGENTS.md` §3 / `README.md`.
- [ ] Create empty stub test scenes listed in System Specs §12 (`tools/test_scenes/`): `movement_playground`, `power_arena`, `combat_arena`, `destruction_range`, `heat_sandbox`, `director_sim`, `boss_conductor`, `customization_room`. Each loads headless with no errors (placeholder geometry is fine).
- [ ] Performance overlay stub: FPS, frame time, VRAM, active physics bodies (autoload or debug scene under `tools/` — decide placement, keep it out of release builds behind a flag).
- [ ] Placeholder asset conventions: `assets/` subfolders (models/audio/VFX) + one-line style note pointing at Roadmap M6 style guide (not the full guide yet).

## Out of scope

- Any gameplay: movement, abilities, combat, destruction, AI, streaming, story (M1+).
- Test *content* beyond the one example test; real system tests arrive with their milestones.
- `icon.svg` art (default placeholder removed on first real asset pass; keep the file referenced in `project.godot` or drop the reference).

## Verify (Definition of Done exit criteria — Roadmap M0)

1. `godot --headless --path . --quit` — imports, no new errors/warnings.
2. Test command runs green with the example test (exact command recorded in `AGENTS.md` §3).
3. Every stub test scene loads headless.
4. `git status` clean except intended files; `.godot/` not tracked.
5. `worklog.md` Sprint 01 entry written (shipped / decisions / critique / next).

## Tasks (order)

1. Decide + install test framework; example test green. *(blocks test-scene verification style)*
2. Stub test scenes (can be script-generated placeholders).
3. Performance overlay stub + flag.
4. Asset folder conventions.
5. Update `AGENTS.md` §3 commands with verified test command; close sprint in `worklog.md`; commit + push.

## Risks / notes

- Framework addon version must match Godot 4.7 — check before installing; pin the version in the worklog if it matters.
- Keep the project always-runnable: stubs must not break the import check.
- No `project.godot` input-map/autoload changes in this sprint without calling them out in the sprint summary (overlay autoload counts — document it).
