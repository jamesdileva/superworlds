# SuperWorlds

A third-person, open-world superhero action game built in **Godot 4** (GDScript).

You wake up in the rubble of a half-destroyed city with no memory and enormous power. Cops hunt you, a villain is already scheming, and clues suggest you caused the destruction yourself. Fly, run, smash, and slow time — then choose whether to atone or finish what you started.

**Target hardware: 4 GB VRAM.** Performance is a feature: 60 fps goal / 30 fps floor, under 3 GB VRAM in a typical scene, hard cap of 200 active rigid-body debris chunks (tunable).

## Design pillars

1. **Movement is the game** — flight, wall-running, and parkour must feel good before anything else.
2. **Impact over realism** — hitstop, camera shake, debris, shockwaves. Buildings pay the price.
3. **The city never sits still** — villains plot, events spawn, cops escalate.
4. **Power is fun, restriction is spice** — counters (dampeners, scrambles) are short, telegraphed, and escapable. Never more than 4 seconds.
5. **Choice changes the story** — hero or villain is a real fork, not a reskin.
6. **Small, deep worlds** — compact, dense sandboxes with their own villain, loaded one at a time.

## Tech stack

| | |
| --- | --- |
| Engine | Godot 4.7.2 (Forward+, Jolt physics where configured) |
| Language | GDScript (static typing); C#/GDExtension only if profiling proves a hotspot |
| Test framework | gdUnit4 6.2.1 (`addons/gdUnit4/`, reused from FIRSTBLOOD) |
| Architecture | Data-driven `.tres` resources, `EventBus` signals, `PlayerIntent` (never raw `Input`), `TimeService` (never raw `Engine.time_scale`) |

See [`AGENTS.md`](AGENTS.md) for the full architecture rules, code style, and performance budgets. **Read it before contributing.**

## Documentation

Design docs live in [`docs/`](docs/):

| Doc | What it covers |
| --- | --- |
| [Vision, Pillars & Technical Architecture](docs/Superhero%20Open%20World%20Vision%2C%20Pillars%20%26%20Technical%20Architecture.md) | Pitch, pillars, Godot decision, module layout, performance budgets |
| [Game Design Document](docs/Superhero%20Open%20World%20Game%20Design%20Document.md) | Core loops, controls, movement, powers, hero/villain fork, world design |
| [System Specifications](docs/Superhero%20Open%20World%20System%20Specifications.md) | Per-system numbers + acceptance criteria (input, movement, abilities, time, combat, destruction, heat, world director, save) |
| [Roadmap](docs/Superhero%20Open%20World%20Roadmap.md) | Milestones M0–M11 with exit criteria, gates, and cut list |
| [Narrative Bible](docs/Superhero%20Open%20World%20Narrative%20Bible.md) | Story canon, reveal ladder, characters, tone guide (spoiler-heavy) |

Process docs:

| Doc | Purpose |
| --- | --- |
| [`AGENTS.md`](AGENTS.md) | Rules for AI coding agents and contributors |
| [`worklog.md`](worklog.md) | Sprint log: what shipped, decisions made, playtest critique notes |
| [`docs/sprint-01-m0-foundations.md`](docs/sprint-01-m0-foundations.md) | Current sprint plan (Roadmap M0) |

All character, villain, and city names in the docs are **placeholders**. Logic must use ids and data resources, never hard-coded names.

## Getting started

Requirements:

- Godot 4.7+ on `PATH` as `godot` (verified: `godot --version` → `4.7.2.stable.official`)
- Git and GitHub CLI (`gh`) for the sprint workflow

```bash
# Import check — must pass with no new errors before any task is done
godot --headless --path . --quit

# Run the game
godot --path .

# Run a test scene (once scenes exist, e.g. movement playground)
godot --path . res://tools/test_scenes/movement_playground.tscn

# Run tests (gdUnit4 wrapper; append -a tests/core for one suite)
tools\testing\run_tests.cmd
```

> `.godot/` and editor cache are git-ignored. Never hand-edit `.godot/` or `*.import` files.

## Repository layout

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
  docs/          design docs, sprint plans
```

## Workflow (every sprint)

1. **Plan** — write/confirm the sprint doc under `docs/` (scope, tasks, exit criteria).
2. **Scope** — keep it inside one Roadmap milestone; extras go to `docs/ideas.md`, not the build.
3. **Implement** — branch per task, small commits, data-driven (no hard-coded tuning numbers).
4. **Verify** — import check + tests + relevant test scene must pass; report performance numbers.
5. **Commit + push** — clear messages; log the sprint in [`worklog.md`](worklog.md).

Definition of done and milestone gates are in [`AGENTS.md`](AGENTS.md) §9/§12 and the [Roadmap](docs/Superhero%20Open%20World%20Roadmap.md).

## Demo build (Windows)

Preset `Windows Desktop` ships in `export_presets.cfg` (output: `builds/SuperWorlds.exe`, git-ignored). One-time setup: open the project in the editor → **Project → Install Export Templates** (downloads the official 4.7.2 templates), then either **Project → Export Project** or:

```powershell
godot --headless --export-release "Windows Desktop" "builds/SuperWorlds.exe"
```

Verified 2026-12-13: preset parses and the exporter runs; it fails only with "No export template found" until templates are installed (expected on a fresh machine).

## Status

**Pre-production.** Design suite complete (v0.1, Dec 2026). Sprint 1 (Roadmap **M0 Foundations**) done: gdUnit4 wired with a green smoke test, 8 stub test scenes, perf overlay stub. Sprint 2 (**M1 Movement Playground [GATE]**) **passed** owner playtest 2026-12-13 (KBM + controller) with gate polish applied (0.4 s hold-to-fly, low-ledge vault fix, wall-jump spike fix — see worklog). Sprint 3 (**M2 Powers and Time**) done: slow-mo spike passed headless probe (player compensated, world at 0.3×), data-driven abilities (punch/slam/laser/clap/slow-mo) + power arena. Sprint 4 (**M3 Combat and Impact**) done: `DamageEvent`/`HealthComponent` pipeline, hitstop + camera-shake impact package, thug/cop AI, grab & throw, combat arena. Sprint 5 (**M4 Destruction Proof [GATE]**) owner-gate **passed** 2026-12-13. Sprint 6 (**M5 City Slice and Streaming**) done: 5-chunk slice city (Ruined Core/Market/Rail Yard/West/Club) with threaded streaming, velocity prediction + flight speed cap, 3 enterable interiors (club/apartment/lab), crowd-lite + traffic, destructible tower that persists across chunk unload/reload. Sprint 7 (**M6 Look Development**) done — owner pick locked: **INK exteriors / GRADE interiors** (see `docs/style-guide.md`; stress scene `tools/test_scenes/look_stress_shot.tscn` keys 0–3 keep all options). Doors fuse into host buildings. Sprint 8 (**M7 Heat and Police**) done: heat 0–100 + tiers 1–3 (patrol/armed/dampener), witness/decay/hide model, dampener suppression field with destroyable emitter, GTA respawn markers; live in city + `tools/test_scenes/heat_sandbox.tscn` (F9 +20 heat, F10 reset). Sprint 9 (**M8 World Director and Villain**) done: Conductor 3-stage plot (Recruit/Build/Strike) with objectives, random encounters (street crime/agent/rival/fight-club), Power Rank growth, per-district Blight (grade tiers + props) — live in city + `tools/test_scenes/director_sim.tscn` (20× clock; F2/F3 stage debug, F8/F9 save/load). Sprint 10 (**M9 The Conductor Boss**) done: 3-phase hover boss (telegraphed scrambles, Backlash mirror-aura with movement-charged Reversal, psychic pulses, controlled-super), arena relays, accessibility scramble modes (F4 in arena) — `tools/test_scenes/boss_conductor.tscn`. Sprint 11 (**M10 Story Slice**) done: customization (mirror room + opening panel), Wake Up + Static opening missions with dialogue/flashbacks/choice, lore clue, versioned SaveSystem + settings persistence — `tools/test_scenes/opening_mission.tscn`, `tools/test_scenes/customization_room.tscn`. Sprint 12 (**M11 Polish and Demo**) done: pooled impact bursts, throttled witness raycasts, procedural audio service (synth SFX + pad music), perf overlay in every scene, city void safety. Owner playtest queue (+ Sprint 12.1 fix slot): `docs/playtest-backlog.md`. Fly it: `godot --path . res://world/city_slice.tscn`. Destruction range: `tools/test_scenes/destruction_range.tscn`; combat arena: `tools/test_scenes/combat_arena.tscn` (F7 stress).

Roadmap: M0 Foundations → M1 Movement Playground **[GATE]** → M2 Powers & Time → M3 Combat & Impact → M4 Destruction Proof **[GATE]** → M5 City Slice & Streaming → M6 Look Development → M7 Heat & Police → M8 World Director & Villain → M9 The Conductor Boss → M10 Story Slice → M11 Polish & Demo.

## License

Source-visible for development. All rights reserved — no license granted for reuse until a `LICENSE` file is added.
