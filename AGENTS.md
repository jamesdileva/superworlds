# AGENTS.md

Guidance for AI coding agents working in this repository. Read this fully before making changes. If something here conflicts with a request, ask before proceeding.

## 1. Project Summary

A third-person, open-world superhero action game built in **Godot 4** (GDScript). Core fantasy: fluid flight and parkour movement, impactful DBZ-style combat, destructible buildings, and a city that never sits still (roaming villains, escalating police, a corrupting city). Hero or villain path. Tone mixes gritty, darkly funny, and grounded. Art: gritty comic-book stylized.

**Target hardware: 4 GB VRAM.** Performance is a feature. Always consider frame time and VRAM.

Design docs (source of truth, in `docs/`):
1. Vision, Pillars & Technical Architecture
2. Game Design Document (GDD)
3. System Specifications
4. Roadmap
5. Narrative Bible

Process docs: `README.md` (setup + workflow), `worklog.md` (sprint log), `docs/sprint-*.md` (sprint plans).

If code and docs disagree, tell the developer, then update whichever is wrong. Do not silently diverge.

## 2. Pillars (use as tiebreakers)

1. Movement is the game.
2. Impact over realism.
3. The city never sits still.
4. Power is fun, restriction is spice (counters are short and escapable).
5. Choice changes the story.
6. Small, deep worlds.

## 3. Commands

Verified 2026-12-13: Godot **4.7.2.stable.official** (winget exe; also on `PATH` as `godot`). Test framework: **gdUnit4 6.2.1** (`addons/gdUnit4/`, reused from the FIRSTBLOOD project — same engine version). Suites under `tests/` mirroring runtime dirs (`*_test.gd`, `extends GdUnitTestSuite`). See `docs/sprint-01-m0-foundations.md`.

```bash
# Check that the project imports and scripts parse
godot --headless --path . --quit

# Run the test suite (gdUnit4 via wrapper; sets GODOT_BIN, append -a tests/core for one suite)
tools\testing\run_tests.cmd

# Run a specific test scene or the game
godot --path . res://tools/test_scenes/movement_playground.tscn
godot --path .
```

Run the import check and the tests before declaring any task done.

## 4. Repository Layout

```
res://
  core/          autoloads: GameState, EventBus, TimeService, SaveSystem, WorldDirector
  player/        controller, state machine, camera, PlayerIntent
  powers/        AbilityDef/HeroDef runtime, effects
  combat/        DamageEvent, impact feedback, hit reactions
  destruction/   building scenes, damage states, debris pool
  ai/            enemies, cops, civilians, crowd-lite
  world/         chunk streamer, interiors, districts, blight
  story/         missions, dialogue, flags
  ui/            HUD, menus, power wheel
  data/          .tres resources: abilities, heroes, villains, plots, tuning
  assets/        models, audio, VFX (follow style guide)
  tools/         editor scripts, test scenes, helpers
  tests/         automated tests
```

Put new code in the matching folder. Do not create new top-level folders without asking.

## 5. Architecture Rules (important)

1. **Data-driven.** Abilities, heroes, villains, plots, encounters, heat tiers, and tuning values are `Resource` (`.tres`) files. Adding content should rarely require new code. Never hard-code balance numbers in scripts; put them in `res://data/tuning/`.
2. **Event bus.** Systems communicate through signals on the `EventBus` autoload (examples: `building_damaged`, `heat_changed`, `villain_stage_advanced`, `player_died`). Do not make systems call each other directly across module boundaries.
3. **Player intent.** Gameplay reads `PlayerIntent`, **never** `Input` directly. This supports controller and keyboard, and lets the mind-control villain scramble controls.
4. **Time.** All slow-motion and rewind goes through `TimeService`. Do not set `Engine.time_scale` anywhere else. Anything with its own timers, animation, or particles must respect the time scale.
5. **Players as a list.** Access players via `GameState.players`, not a hard-wired singleton, to keep a future co-op path open.
6. **State machines.** Player movement and enemy behavior use explicit state machines (one script per state when practical).
7. **Single source of truth.** Saveable state lives in `GameState`. Systems read and write via defined functions.
8. **Save versioning.** Any change to saved data requires a version bump and a migration function plus a test.

## 6. Code Style (GDScript)

- Use **static typing** everywhere: typed variables, parameters, and return types.
- `snake_case` for variables, functions, and files; `PascalCase` for `class_name`; `UPPER_SNAKE` for constants.
- Give shared scripts a `class_name`. Use `@export` for tunables that belong in the inspector.
- Prefer composition (child nodes, components) over deep inheritance.
- Keep functions short and single-purpose. Add a brief comment for intent, not for obvious mechanics.
- Signals: name in past tense (`health_changed`). Connect in `_ready`; disconnect or free on cleanup.
- Avoid `get_node` with long hard-coded paths. Use `@onready` with unique names (`%Name`) or exported node references.
- No `await` in physics-critical code unless clearly safe.
- Use C# or GDExtension only when profiling proves a hotspot, and only after asking.

## 7. Performance Rules

| Budget | Target |
|---|---|
| Frame rate | 60 fps goal, 30 fps floor |
| VRAM | under 3 GB in a typical scene |
| Active rigid-body debris | hard cap, default 200 (tunable) |
| Full-AI actors | about 30 to 50, more as cheap crowd-lite |
| Loading | async only, never block a frame |

- No per-frame allocations in hot paths; use pools (debris, projectiles, VFX, damage numbers).
- Prefer `MultiMeshInstance3D`, visibility ranges, and LODs for repeated or distant content.
- Use the threaded loader (`ResourceLoader.load_threaded_request`) for chunks and interiors.
- Prefer cheap fakery (particles, decals, dust, shake) over extra physics.
- Textures stay modest in resolution. Effects and shaders carry the visual style.
- Use the performance overlay and profiler before and after changes that may affect speed. Report numbers.

## 8. Godot-Specific Cautions for Agents

- `.tscn` and `.tres` files are text, but edit them carefully. Keep node paths, `ext_resource` ids, and `uid` entries consistent. Prefer making scene changes through scripts or small, focused edits, then verify the scene still loads.
- Never hand-edit files in `.godot/` or `*.import`. Never commit `.godot/`.
- Do not rename or move files without checking references (scenes, resources, autoload paths, `preload` strings).
- Changes to `project.godot` (input map, autoloads, physics settings) must be called out explicitly in your summary.
- Physics: use Jolt for rigid bodies where configured. Be careful with high-speed objects (use continuous collision or raycasts where needed).
- When changing anything with time scale, particles, animation, or audio, test it in slow-motion.

## 9. Workflow

- Work on a **branch per task**. Keep commits small with clear messages.
- Build against the **test scene** for the system you are changing (listed in the System Specs). Create the test scene if it is missing.
- Add or update **automated tests** for logic: ability scaling, cooldowns, heat decay, plot advancement, save migration, rewind buffer.
- Keep the project **always runnable**. If a feature is incomplete, hide it behind a flag or stub, do not leave the build broken.
- Do not start a milestone's work before the prior milestone's exit criteria are met, unless asked.
- For art, VFX, and feel experiments: offer 2 to 3 options when asked to explore, keep experiments reversible (separate branch or scene), and describe what you changed so the developer can critique it.

## 10. Scope Discipline

- Build **one of everything** first (one building, one villain, one boss, one district set), then expand through data.
- Stay inside the current milestone. If you spot a useful extra, note it in `docs/ideas.md` instead of building it.
- The cut list, if behind schedule: rewind, first-person flight, fight club, extra Blight tiers, extra costumes, rival-hero encounters.
- **Never cut:** movement feel, impact feedback, the debris cap, the villain plot with Power Rank, the opening mission.

## 11. Gameplay Rules to Preserve

- Dampeners (anti-power tools) never suppress longer than 4 seconds, are always telegraphed, and always have counterplay.
- Control scrambles and Backlash never exceed 4 seconds, always have a visible tell, never stack unfairly, and never reduce the player below the health floor. Accessibility options (reduced intensity, warning-only) must always work.
- Destruction is not rewound. Destroyed building state is saved by building ID.
- Heat, Power Rank, and Blight are saved and are reversible by player action (no permanent lockouts).
- Costumes are cosmetic. Power comes from levels and abilities.

## 12. Definition of Done

A task is done when:
1. The project imports and launches with no new errors or warnings.
2. Tests pass, including any new tests you added.
3. The relevant test scene demonstrates the change.
4. Performance is unchanged or improved, or the cost is reported with numbers.
5. No hard-coded tuning values were introduced.
6. Docs or this file are updated if a decision changed.
7. Your summary states: what changed, files touched, how to test it, known issues, and any `project.godot` changes.

## 13. When to Ask the Developer

Ask before:
- changing architecture rules in this file,
- adding addons, plugins, or external dependencies,
- changing the engine version or renderer,
- adding a new top-level folder or autoload,
- making a design change that contradicts the docs,
- doing anything destructive (deleting content, rewriting history).

When uncertain about feel (movement, impact, tone), implement the simplest version, expose the values as tuning resources, and ask for critique.

## 14. Naming Note

All character, villain, and city names in the docs are **placeholders** (for example, the first villain "The Conductor" and the city "Neon Harbor"). Do not hard-code them in logic. Use ids and data resources so names can change freely. Do not use names, costumes, or likenesses of existing commercial characters.
