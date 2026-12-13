# Superhero Open World: Roadmap

*Roadmap v0.1. Final core doc in the suite. Builds on the Vision/Architecture doc, the GDD, and the System Specs. Time estimates assume one person working part time (roughly 10 to 15 hours a week) with AI agents doing much of the implementation. Treat them as rough guesses and re-plan after each milestone.*

## 1. Decisions Recorded from the Specs Review

These resolve the open questions at the end of the System Specs doc and should be treated as updates to it.

| Question | Decision |
| --- | --- |
| Backlash | Attacking during Backlash causes a **short stagger** (about 0.5 to 0.8 s) on top of the self-damage, giving the villain an opening. To make it obvious and fair, the villain shows a clear **mirror-shell aura** with a distinct sound while Backlash is active. Counterplay idea: dodging or using a non-attack power during the aura charges a **Reversal** that breaks the shell and staggers the villain instead. |
| Open-world respawn | GTA-style: a set of spawn points (hospitals, hideouts, rooftop safe spots) across each district. You respawn at the nearest one to where you died. Story missions and boss fights still use checkpoints. |
| Accessibility | Yes. A "reduced intensity" option for scrambles (shorter duration, softer visuals) and a "warning only" mode that shows the effect without applying it. Also covers screen shake, flashing, and hitstop scaling. |
| Costume stats | Minimal. Power comes from **levels and abilities**, not gear. Costume pieces are cosmetic, with at most small flavor perks (for example a cosmetic trail or a minor reputation line in dialogue). No stat-based gear chase. |

## 2. Roadmap Principles

1. **Feel before content.** The first milestone gates everything else: if moving around isn't fun in an empty test room, we fix that before building more.
2. **Prove each risky system in isolation**, in its own test scene, before combining it with others.
3. **One of everything.** One building, one villain, one district set, one boss. Multiply content only after the slice works.
4. **Every milestone ends with a playtest and your critique.** The critique notes become the first tasks of the next milestone.
5. **Cut early, not late.** A prepared cut list (section 6) protects the schedule.
6. **Keep it runnable.** The project should always launch and play, even if half the features are placeholders.

## 3. Milestone Overview

| # | Milestone | Goal | Size | Rough time |
| --- | --- | --- | --- | --- |
| M0 | Foundations | Repo, agent workflow, test scaffolding | S | 1 week |
| M1 | Movement Playground | Input layer, player controller, camera: movement feels good | L | 3 to 5 weeks |
| M2 | Powers and Time | Ability system, energy, slow-motion spike, flight scaling | L | 3 to 4 weeks |
| M3 | Combat and Impact | Damage events, impact feedback, basic enemies | M | 2 to 3 weeks |
| M4 | Destruction Proof | One destructible building with a debris cap | L | 3 to 4 weeks |
| M5 | City Slice and Streaming | Blockout city, chunk streaming, interiors | L | 3 to 5 weeks |
| M6 | Look Development | Gritty comic style shader, lighting, VFX identity | M | 2 to 3 weeks |
| M7 | Heat and Police | Tiers 1 to 3, dampener unit, respawn points | M | 2 to 3 weeks |
| M8 | World Director and Villain | Plot stages, encounters, Power Rank, basic Blight | L | 3 to 4 weeks |
| M9 | The Conductor Boss | Control scrambles, Backlash, three phases | L | 3 to 4 weeks |
| M10 | Story Slice | Customization, opening mission, save/load, accessibility | L | 3 to 5 weeks |
| M11 | Polish and Demo | Performance pass, bug fixes, demo build | M | 2 to 4 weeks |

**Total estimate:** about 30 to 45 weeks for the vertical slice at part-time pace. Faster if you can put in more hours or if agents move quickly; slower if the destruction or slow-motion spikes need rework.

## 4. Milestone Details

Each milestone has deliverables, **exit criteria** (what must be true to move on), and risks.

### M0: Foundations (about 1 week)

**Deliverables**

- Godot 4 project with the folder structure from the architecture doc
- Version control with branch-per-experiment workflow
- `AGENTS.md` (or `CLAUDE.md`) at the repo root: architecture summary, naming rules, data-driven and event-bus principles, how to run tests
- Test framework (GUT or gdUnit4) with one passing example test
- Empty test scenes created for each system (see the specs doc, section 12)
- A performance overlay (FPS, frame time, VRAM, active physics bodies)
- Placeholder asset folder and style rules

**Exit criteria:** the project launches, the test runs, and an agent can follow `AGENTS.md` to add a trivial feature without help.

### M1: Movement Playground (3 to 5 weeks) \[GATE\]

**Deliverables**

- `PlayerIntent` layer with controller and keyboard/mouse support and remapping
- Player state machine: ground, parkour (vault, slide, mantle), airborne, flying
- Third-person camera with collision and speed-based FOV, plus first-person flight toggle
- Movement playground scene with courses for parkour and flight
- Tuning resource files for every movement parameter

**Exit criteria**

- You enjoy moving around the playground for 10 minutes with no objective.
- Takeoff, cruise, and landing feel good on controller and on keyboard.
- Frame time under 16.6 ms in the playground.

**Gate:** if movement doesn't feel good, spend extra time here. Do not proceed to later milestones hoping content will fix it.

**Risks:** camera issues in tight spaces, jittery physics at high speed, controller deadzone and feel tuning. Mitigation: build the tuning resources first so you can adjust live.

### M2: Powers and Time (3 to 4 weeks)

**Deliverables**

- `AbilityDef`, `HeroDef`, energy system, input slots, and the power wheel
- First abilities: strong punch, ground slam, laser, clap (data only where possible)
- `TimeService` with slow-motion, including player-time compensation
- Level progression curves and an XP stub
- Power arena test scene

**Exit criteria**

- Adding a new ability requires only a new resource file in most cases.
- Slow-motion works with physics, animation, particles, and audio on target hardware.
- Unit tests cover cooldown, energy, and level scaling.

**Early spike (do first, 2 to 3 days):** prove the slow-motion compensation approach on a minimal scene. **Fallback if it fails:** use per-object time scales (player and each enemy read a time factor) instead of a global engine time scale.

### M3: Combat and Impact (2 to 3 weeks)

**Deliverables**

- `DamageEvent` pipeline, health, knockback, hit reactions
- Impact package: hitstop, camera shake, distortion, sound layers, debris sparks
- Enemy archetypes: thug, cop, plus a basic AI state machine
- Grabs and throws
- Combat arena test scene

**Exit criteria**

- Hits feel weighty at three force levels.
- 20 enemies in the arena hold at least 45 fps.
- Hitstop never causes audio or animation desync.

### M4: Destruction Proof (3 to 4 weeks) \[GATE\]

**Deliverables**

- One building with 30 to 60 pre-fractured chunks, damage regions, and the state machine (intact, cracked, breached, collapsing, rubble)
- Debris pooling and the hard cap on active rigid bodies
- Dust, decals, and sound for the destruction
- Persistence of destroyed state
- Destruction range test scene

**Exit criteria**

- A full collapse stays within frame-time budget on target hardware and recovers in 2 seconds.
- The debris cap holds under a stress test.
- It looks and feels impactful during a fight (play it, not just measure it).

**Gate:** if performance is poor, reduce chunk count, lower the cap, lean harder on particle fakery, or restrict destruction to key buildings. Decide here, before the city is built around it.

### M5: City Slice and Streaming (3 to 5 weeks)

**Deliverables**

- Blockout of 4 to 6 blocks with the four slice districts
- Chunk streamer (threaded loading, prediction by velocity, `max_safe_speed` reporting)
- Interior transitions for about 5 interiors
- Basic traffic and civilian crowds (cheap versions)
- Navigation for AI

**Exit criteria**

- Flying the length of the slice at cruise speed shows no hitches above 33 ms.
- Entering and exiting interiors takes under 3 seconds.
- The destructible building from M4 sits in the city with no problems.

**Risks:** streaming hitches and memory spikes. Mitigation: profile early and often; keep chunk content simple.

### M6: Look Development (2 to 3 weeks)

**Deliverables**

- Gritty comic-book stylized look: edge or outline treatment, limited palette, halftone accents in effects, strong lighting
- Style guide document (palette, shader rules, effect rules, do and don't examples)
- Power VFX identity: laser, clap shockwave, slow-motion look, flight speed effect
- A "stress shot" scene showing the look at its heaviest

**Exit criteria**

- The look holds within the 4 GB VRAM budget and keeps the frame rate target.
- You approve the direction after a critique pass. All later assets follow the style guide.

**Process note:** this is a good milestone to let an agent experiment freely with several options and then critique and choose.

### M7: Heat and Police (2 to 3 weeks)

**Deliverables**

- Heat value, sources, decay, hide state, and tier thresholds
- Patrol units, armed squads, and the dampener unit with a destroyable emitter
- GTA-style respawn points and death handling for the open world
- Heat sandbox test scene

**Exit criteria**

- Heat tiers 1 to 3 trigger correctly and decay as specified (automated test).
- Dampeners never suppress for more than 4 seconds, and have visible counterplay.
- Respawn selects the nearest spawn point reliably.

### M8: World Director and Villain (3 to 4 weeks)

**Deliverables**

- `PlotDef`, director loop, encounter table, and the four slice encounter types
- Villain Power Rank with rank-up and rank-down events
- Basic Blight: per-district value, plus the first two visual tiers (cheap shader and lighting parameters)
- Mind-controlled civilian and agent enemies
- Director simulation scene (can run headless for testing)

**Exit criteria**

- A 20-minute free-roam session shows varied, non-repetitive events.
- Ignoring the plot visibly changes the city. Stopping it visibly improves it.
- Rank and Blight persist across save and load.

### M9: The Conductor Boss (3 to 4 weeks)

**Deliverables**

- Control scramble modifiers with HUD indicators, caps, and cooldowns
- Backlash with the mirror-shell aura, stagger, and Reversal counterplay
- Three-phase boss logic, relays, broadcast tower, and controlled-super reinforcements
- Accessibility options for scrambles (reduced intensity and warning-only)
- Boss test scene

**Exit criteria**

- Every scramble type works and expires on schedule.
- Backlash never drops the player below the health floor.
- Playtesters beat the boss in a reasonable number of attempts without confusion about what is happening. Fairness is judged by whether failures feel like the player's fault.

### M10: Story Slice (3 to 5 weeks)

**Deliverables**

- Customization room and save/load of appearance
- Opening mission "Wake Up" and one follow-up mission, with dialogue and flashback fragments
- Lore clue collectibles in the world
- Death and respawn flows for missions and boss fights
- Full save system with migration tests
- Settings: controls, accessibility, audio, graphics
- Basic hero versus villain reputation tracking (the full fork comes later)

**Exit criteria**

- A new player can start the game, create a character, finish the opening mission, and fight the first boss without developer help.
- Save, quit, and load restores everything.

### M11: Polish and Demo (2 to 4 weeks)

**Deliverables**

- Performance pass against the budgets (frame time, VRAM, debris cap)
- Bug triage and fixes; crash-free 30-minute sessions
- Audio mix and music pass
- Tutorial hints and onboarding
- Demo build and a short trailer or capture

**Exit criteria:** you are happy to show it to others.

## 5. Parallel Tracks

These run alongside the milestones and don't need their own gates.

- **Audio:** collect or generate impact, power, and ambient sounds as each system lands.
- **Art assets:** placeholders at first, replaced after M6 sets the style. Keep a list of assets by priority.
- **Writing:** draft the story beats, dialogue barks, and villain lines before M9 and M10 to avoid blocking.
- **Documentation:** keep `AGENTS.md` and the architecture doc updated whenever a decision changes.

## 6. Cut List (if behind, remove in this order)

1. Rewind (manual and auto)
2. First-person flight mode
3. Fight-club event
4. Blight visual tiers beyond the first two
5. Extra costume pieces and voice sets
6. Rival-hero encounters
7. Higher heat tiers (already excluded from the slice, but do not let them creep in)

**Never cut:** movement feel, impact feedback, the debris cap, the one-villain plot with Power Rank, and the opening mission. These are the identity of the game.

## 7. Playtest and Critique Loop

At the end of each milestone:

1. Record a short play session (or write notes as you play).
2. Write critique in three buckets: **feel**, **bugs**, **ideas**.
3. Give the notes to the agent as the first tasks of the next milestone.
4. Update the docs if a decision changed.

For art experiments, ask the agent for 2 to 3 options, then pick and refine.

## 8. Risk Register

| Risk | Likelihood | Impact | Mitigation |
| --- | --- | --- | --- |
| Destruction exceeds the performance budget | High | High | M4 gate; debris cap; fakery; fewer destructible buildings |
| Slow-motion compensation breaks physics or animation | Medium | Medium | Early spike; per-object time scale fallback |
| Flight outruns streaming | Medium | High | `max_safe_speed` clamp; fog and transitions; test at M5 |
| Movement doesn't feel good | Medium | Very high | M1 gate; live tuning; reference games |
| Scope creep (more heroes, worlds, features) | High | High | Slice rules; cut list; docs as source of truth |
| Agent-generated code becomes inconsistent | Medium | Medium | `AGENTS.md`; tests; small commits; periodic refactor pass |
| 4 GB VRAM limits art ambitions | High | Medium | Stylized look; simple textures; effects carry the style |
| Burnout or loss of momentum (solo, hobby) | Medium | High | Short milestones; always-runnable build; celebrate each gate |

## 9. After the Slice: Expansion Plan

Once the vertical slice proves the pillars, expansion is mostly content and a few new systems.

1. **Finish World 1:** more districts, more missions, a few hours of play, the full hero and villain fork, and the full Blight tiers.
2. **Complete the power set:** rewind (auto and manual), breath, higher-level strength and speed unlocks.
3. **Second hero:** the speedster, with freeze-frame and wall-running, built as a new `HeroDef`.
4. **Heat tiers 4 and 5:** lab animals, mutants, and mind-controlled supers.
5. **World 2:** a new city or realm, a new villain, a new twist on the rules, using the same systems.
6. **Villain path in depth:** full alternate mission chains and endings.
7. **Long shot:** the 5v5 arena mode, as a separate project built on the stabilized core.

## 10. First Two Weeks: Concrete Next Steps

**Week 1 (M0)**

- Create the Godot project and folders.
- Write `AGENTS.md` from the architecture doc.
- Set up version control, the test framework, and the performance overlay.
- Create empty test scenes.

**Week 2 (start of M1)**

- Build the `PlayerIntent` layer with controller and keyboard support.
- Build a basic `CharacterBody3D` with walk, run, jump, and a simple camera in the movement playground.
- Put every movement value in a tuning resource.
- Playtest, write your first critique notes, and begin iterating.

## 11. Optional Additions to the Suite

The core suite is now complete: Vision and Architecture, GDD, System Specs, and this Roadmap. Useful extras, in order of value:

1. **`AGENTS.md`:** the single most useful file for working with agents (drafted in M0).
2. **Art style guide:** produced in M6.
3. **Narrative bible:** characters, villain backstory, the truth behind the lost memory, and tone examples.
4. **Asset list:** every model, sound, and effect needed for the slice, with priority.
5. **Risk and decision log:** a running record of why choices were made.
