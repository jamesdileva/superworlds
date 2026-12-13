# Superhero Open World: Vision, Pillars & Technical Architecture

*Foundation document v0.1. Solo dev + AI agents, Godot 4, 4 GB VRAM target hardware.*

## 1. One-Line Pitch

A violent, fluid, destructible superhero sandbox where you wake up with no memory in a half-ruined city, discover you are the reason it fell, and choose whether to be the hero or the villain, while the world plots, escalates, and fights back without you.

## 2. Design Pillars

Every decision gets tested against these. If a feature doesn't serve at least two, cut or defer it.

1. **Movement is the game.** Flight, wall-running, and parkour must feel good before anything else is built. If moving around the city isn't fun with zero content, nothing else matters.
2. **Impact over realism.** Hits have weight: hitstop, camera shake, debris, shockwaves. Fights should feel like DBZ: buildings pay the price.
3. **The city never sits still.** Villains plot, events spawn, and the cops escalate. A stroll is never the same twice and never safe for long.
4. **Power is fun, restriction is spice.** Counter-powers (cops, anti-power tech) are short, dodgeable, and escalating, never a constant lockout.
5. **Choice changes the story.** Hero or villain is a real fork in missions, factions, and consequences, not a reskin.
6. **Small, deep worlds.** Each world is a compact, dense sandbox with its own villain, rather than one huge empty map.

## 3. Core Fantasy and Scope Rules

- You are an original hero with flight, strength, and speed. No borrowed names, costumes, or likenesses; powers and archetypes are fair game.
- Violence and spectacle are a stylistic goal, so the target rating is mature.
- **Scope rule:** build one thing that proves each system, then multiply content. Systems are expensive; content should be cheap (data files, not code).

## 4. Engine Decision: Godot 4

| Factor | Godot 4 | Why it matters here |
| --- | --- | --- |
| VRAM budget | Light renderer, scalable | 4 GB means we can't lean on Nanite/Lumen-style tech |
| Agent workflow | Scenes (`.tscn`), scripts (`.gd`), and resources (`.tres`) are plain text | An agent can read, write, diff, and refactor almost everything |
| Iteration speed | Editor starts in seconds | Movement-feel tuning needs hundreds of quick tests |
| Physics | Jolt Physics available as a built-in option (from 4.4) | Better stability for lots of rigid-body debris |
| Destruction | **Not built in** | We build a budgeted system ourselves (see section 7) |
| Large worlds | No built-in streaming | Solved by the mini-world design (section 5) |

**Language policy:** GDScript for nearly all gameplay (fast to iterate, agent-friendly). Move hot spots to C# or GDExtension only if profiling proves they need it.

**Renderer policy:** develop on Forward+ with conservative settings (no SDFGI, limited shadows, baked or probe lighting). Keep the Mobile renderer as the fallback if frame time suffers. Always test on the weakest target machine, not the best.

**Revisit trigger:** if we later want cinematic-quality visuals and have hardware for it, the architecture below (data-driven, engine-agnostic design docs) keeps a port possible. We don't plan for it.

## 5. World Structure: Hub-and-Shard

Instead of one giant map, the game is a set of **self-contained worlds** loaded one at a time.

- **World** = one city district or realm with its own villain, theme, ambient events, and ruleset flavor. Loaded as a single large scene with streamed chunks.
- **Chunk** = a \~200x200 m city block. Loaded and unloaded around the player using threaded loading (`ResourceLoader.load_threaded_request`).
- **Interior** = small, separately loaded scenes (houses, labs, clubs) entered through a doorway or a transition. Missions and fight-club events live here.
- **Travel between worlds** = a loading screen or in-fiction portal, which also hides load time. No seamless streaming between worlds is required.

**Why it works:** each world has a fixed performance budget, we can tune it individually, and adding a new world never slows down the existing ones.

**Slice target (World 1):** about 4 to 6 city blocks, 20 to 30 enterable or destructible buildings, one villain, one mission chain.

## 6. Technical Architecture

### 6.1 Module Layout

```
res://
  core/            # autoloads: GameState, EventBus, SaveSystem, WorldDirector
  player/          # controller, state machine, camera
  powers/          # ability system (data-driven)
  combat/          # damage, hitstop, knockback, impact effects
  destruction/     # fracture definitions, debris pool, damage states
  ai/              # enemies, cops, civilians, crowd lite
  world/           # chunk streamer, interiors, time of day
  story/           # missions, dialogue, branching flags
  ui/              # HUD, menus
  data/            # .tres resources: abilities, heroes, villains, missions
  assets/          # models, audio, VFX (generated + curated)
  tools/           # editor scripts, test scenes, agent helpers
  tests/           # automated tests (GUT or gdUnit4)
```

### 6.2 Core Principles

- **Data-driven everything.** Abilities, heroes, villains, missions, and cop tiers are `Resource` files, not code. New content equals new data.
- **Event bus for decoupling.** Systems talk through signals on a global `EventBus` (for example `building_damaged`, `heat_changed`, `villain_stage_advanced`). The player controller never calls the cop system directly.
- **State machines.** Player movement and enemy behavior use explicit state machines. Agents can reason about them, and bugs are easier to find.
- **One source of truth for game state.** `GameState` holds everything saveable. Systems read it and write to it via defined functions.

### 6.3 Player Controller

A state machine with these states: `Grounded`, `Parkour` (vault, wall-run, climb), `Airborne`, `Flying`, `Combat-Dash`, `Stunned`, `PowerSuppressed`.

- Flight has two modes: **cruise** (fast, camera pulled back, speed lines) and **hover/combat** (precise, strafing).
- Camera is its own system with speed-based FOV, collision handling, and a lock-on for fights.
- Speed scales with level, so streaming must be fast enough at the top speed. This sets the **maximum flight speed vs. chunk load distance** budget, which we tune early.
- Movement variables live in a resource file so they can be tuned live without recompiling.

### 6.4 Ability System (the most important data design)

An `AbilityDef` resource describes:

- Identity: id, display name, icon, input binding slot
- Costs: energy, cooldown, or both
- Effect list: sequence of effect nodes (projectile, area blast, status, movement impulse, time dilation)
- Unlock: which level and which hero
- Scaling curves: how damage, range, or duration grow per level (curve resources)

A `HeroDef` is a list of ability definitions plus passive stats, progression curves, and a signature mechanic. This lets us define:

- **Flier/bruiser hero:** flight, strength, speed, laser eyes, clap shockwave, breath blast, with the late-game unlocks you described.
- **Speedster hero:** extended slow-motion, wall-running, freeze-frame scene setup, and stronger speed scaling.

New heroes or enemy powers are mostly data plus a few new effect types.

### 6.5 Slow-Motion and Rewind

- **Slow-motion:** implemented as a global time scale applied to the world while the player keeps a modified scale, so the player stays fast while everything slows. Duration and strength scale with level. Particles, audio pitch, and AI all need to respect the scale, so we route everything through one `TimeService`.
- **Rewind:** a ring buffer stores snapshots of the player, nearby enemies, and tagged key objects for the last N seconds (start at 3 to 5). Snapshots hold transform, velocity, health, and ability state.
  - Rewinding **does not** rewind full destruction. Destroyed chunks may re-assemble through an effect, or we accept that damage persists. This is a deliberate scope cut we can revisit.
  - Auto-rewind on death has a long cooldown; a manual trigger is a higher unlock.

### 6.6 Combat and Impact

- Damage events carry a type, force vector, and source. Everything that cares (enemies, props, buildings) listens.
- Impact feedback is a standard package: hitstop (a few frames), camera shake scaled by force, screen-space distortion, sound layers, particles.
- Enemy tiers: civilians (flee), cops, tech-armed units, mutants/animals, mind-controlled supers, and villains.

### 6.7 World Director (villains and random events)

A central `WorldDirector` runs the "city never sits still" pillar.

- Each villain has a **Plot**: an ordered list of stages (recruit, steal, build, attack) with timers and conditions.
- The director advances plots on a clock, accelerates or delays them based on player actions, and spawns **encounters** at stage transitions.
- An **encounter pool** (robbery, hostage, rival fight, fight-club event, rogue mutant) is weighted by district, time, current plot stage, and player reputation.
- Plot progress is saved, so leaving and returning shows consequences.
- Hero vs. villain mode swaps encounter weighting and faction reactions without rewriting the director.

### 6.8 Heat / Cop Escalation (GTA-style)

- Heat is a number with decay. Destruction, civilian casualties, and attacks on cops raise it; hiding, time, and escaping lower it. Villain path gains heat faster.
- Tiers unlock responses: patrol units, tactical squads with **power-dampening tools**, lab-tested animals and mutants, and finally mind-controlled supers.
- **Fun rules for dampeners:** short duration, visible telegraphs, counterplay (destroy the emitter, break line of sight, burst through), and diminishing effect at higher player levels. Never a permanent lockout.
- Each tier is a data resource listing spawn types, counts, and behaviors.

### 6.9 Destruction (budgeted, proof-of-concept first)

Godot has no built-in destruction, so we use a layered approach:

1. **Pre-fractured buildings.** Authored (or generated by script) as a set of chunk meshes held together until damaged. Start with simple building types.
2. **Damage states.** Buildings have health regions. Light hits produce cracks, decals, and surface debris; heavy hits detach chunks.
3. **Detached chunks** become `RigidBody3D` objects (Jolt), with a **hard cap** on active bodies. Beyond the cap, oldest debris is converted to static rubble or fades out.
4. **Debris pooling** so nothing is constantly allocated.
5. **Cheap fakery** for the rest: dust, sparks, camera shake, and decals are all cheaper than real physics and carry most of the feeling.
6. **Persistence:** destroyed state is saved per building ID, not per chunk of debris.

**Slice goal:** one building type, fully destructible with the cap in place, held at stable frame rate during a big fight. The aim is a repeatable pipeline, not many buildings.

### 6.10 Story and Branching

- Missions are data: objectives, triggers, dialogue nodes, and flags.
- A single `StoryState` holds flags (`is_villain_path`, `knows_truth`, `world1_villain_defeated`).
- The **memory-loss structure** is helpful here: early game gives few, simple missions while the player rediscovers powers. Lore reveals (the city was wiped out by you) are flag-gated discoveries scattered through the world.
- Hero vs. villain forks happen at defined story beats, with parallel mission files sharing locations and assets.

### 6.11 Save System

Save `GameState` as versioned JSON or a resource file: player stats, unlocked abilities, story flags, plot progress, destroyed building IDs, heat, and reputation. Version every save so we can migrate as the game changes.

## 7. Performance Budgets (4 GB VRAM target)

These are starting numbers to adjust once profiling begins.

| Budget | Target |
| --- | --- |
| Frame rate | 60 fps goal, 30 fps floor |
| VRAM | under 3 GB in a typical scene |
| Active rigid-body debris | cap around 150 to 300, tunable |
| Active AI | 30 to 50 full AI, more as cheap "crowd lite" |
| Chunk load | async only, never block a frame |
| Textures | modest resolution with a consistent stylized look |

**Art direction note:** a stylized-realistic look (strong silhouettes, limited texture detail, bold lighting and effects) is far more achievable at these budgets than photorealism, and it ages better. Effects (shockwaves, energy, speed lines) deliver the "graphics" feel more cheaply than high-poly assets.

## 8. Working with AI Agents

Because you're solo and plan to let agents experiment, set up the project so they succeed:

- Keep a short `CLAUDE.md` or `AGENTS.md` at the repo root explaining the architecture, naming rules, and the "data-driven, event-bus" principles.
- Use version control with small commits. Let agents work on branches.
- Add **test scenes** for each system (a movement playground, a destruction range, a power testing arena) so an agent can verify changes in isolation.
- Add automated tests for logic (ability scaling, heat decay, plot advance) with GUT or gdUnit4.
- Let agents experiment freely with art, VFX, and movement tuning, then you critique. Keep each experiment reversible.
- Asset pipeline: start with primitive blockout shapes and generated or free assets, all in a consistent style folder so they can be swapped later.

## 9. Vertical Slice Definition

The first playable proves the pillars with the smallest content:

- [ ] One flier/bruiser hero with flight, super-run, and strength attacks
- [ ] Parkour on the ground (vault, wall-run, climb)
- [ ] One city slice: 4 to 6 blocks with a handful of enterable interiors
- [ ] One destructible building type with the debris cap working
- [ ] Slow-motion (rewind can come right after)
- [ ] Heat levels 1 to 2: patrol and one dampener unit type
- [ ] One villain with a 3-stage plot and two random encounter types
- [ ] Opening mission: amnesia wake-up in the ruined district, first lore clue
- [ ] Save and load

## 10. Main Risks

| Risk | Mitigation |
| --- | --- |
| Destruction tanks the frame rate | Hard debris caps, fakery, pre-fractured assets, test early |
| Flight outruns streaming | Tune max speed vs. chunk distance first; use fog and landmarks; hide with fast-travel transitions |
| Scope creep from many heroes and worlds | Data-driven abilities; one world at a time; slice before expansion |
| Art consistency from experimenting agents | One style guide, one asset folder structure, regular cleanup passes |
| Movement doesn't feel good | Build and tune the movement playground **before** anything else |

## 11. Recommended Document Order

1. **This document** (vision, pillars, tech architecture), done as v0.1
2. **Game Design Document**: the core loop, progression, hero/villain fork, world list
3. **System specs**: movement, powers, destruction, heat, world director, each with exact numbers and test criteria
4. **Roadmap**: milestones with exit criteria, written last because estimates depend on everything above

## 12. Open Questions

- Camera and perspective: third person only, or an optional first-person flight mode?
- Art style target: stylized comic-book, gritty realistic, or something in between?
- Multiplayer or co-op, ever? (Assumed no; it would change the architecture heavily.)
- Controller vs. keyboard and mouse as the primary input?
- Tone: dark and gritty, or over-the-top and darkly funny?
