# Superhero Open World: System Specifications

*System specs v0.1. Companion to the Vision/Architecture doc and the GDD. Every number is a starting value stored in a data resource and tuned in playtests. Each system ends with acceptance criteria so an agent (or you) can tell when it is done.*

## 0. Conventions

- **Units:** meters, seconds, degrees. 1 Godot unit = 1 meter.
- **Tuning:** all values live in `.tres` resource files under `res://data/tuning/`, never hard-coded.
- **Communication:** systems talk through the `EventBus` autoload. Signals named in this doc are the contract.
- **Player reference:** always accessed via `GameState.players[]` (a list, even though there is one player), to keep a future co-op path open.
- **Test scene per system:** each spec names the scene that proves it works.

## 1. Input and Player Intent Layer

**Purpose:** support controller and keyboard/mouse, and make control-scramble attacks possible.

**Design:** raw input maps to named actions through Godot's `InputMap`. A `PlayerIntent` node reads actions each frame and produces a struct (move vector, look vector, button states). **All gameplay reads `PlayerIntent`, never `Input` directly.**

This gives us three things:

1. Both control schemes work with no gameplay changes.
2. The mind-controller villain can scramble intent (swap buttons, invert or rotate sticks, delay inputs) without touching any other system.
3. Cutscenes, replays, and tests can feed fake intents.

**Scramble modifiers** (applied inside `PlayerIntent`):

| Modifier | Effect | Typical duration |
| --- | --- | --- |
| Swap | Two button actions exchange meaning | 3 to 4 s |
| Invert | Move or look axis flips | 3 to 4 s |
| Rotate | Move vector rotated by 90 to 180 degrees | 2 to 3 s |
| Lag | Inputs delayed 150 to 250 ms | 3 s |
| Blank | One ability slot temporarily dead | 3 s |

**Fairness rules:** every scramble has a strong audio-visual tell (screen ripple, psychic sound, icon changes on the HUD that show the new mapping), a hard maximum of 4 seconds, a cooldown of at least 6 seconds per type, and never two input-hostile effects at once.

**Acceptance criteria**

- Switching between controller and keyboard mid-game works with no restart.
- All actions remappable and saved.
- A test scene applies each scramble modifier and verifies the HUD shows the correct state and it expires on time.

## 2. Movement

**Controller:** `CharacterBody3D` with a state machine (`Grounded`, `Parkour`, `Airborne`, `Flying`, `CombatDash`, `Stunned`, `Suppressed`).

### 2.1 Ground

| Parameter | Start value |
| --- | --- |
| Walk speed | 3 m/s |
| Run speed | 8 m/s |
| Sprint / super-run | 18 m/s (scales to 40+ with levels) |
| Jump height | 1.4 m (higher while sprinting) |
| Slide | Begins above 10 m/s, lasts up to 1.2 s, keeps momentum |
| Vault | Obstacles up to 1.2 m, no stop in motion |
| Mantle | Ledges up to 2.5 m, snaps and pulls up in about 0.4 s |
| Wall-run (speedster) | Up to 4 s on suitable surfaces, speed equals ground sprint |
| Coyote time | 0.12 s |
| Input buffer | 0.15 s |

**Rules:** momentum carries through vault, slide, and jump. Any ground state can transition to `Flying` with the jump-and-hold input (instant takeoff).

### 2.2 Flight

| Parameter | Start value |
| --- | --- |
| Hover/combat speed | 12 m/s |
| Cruise speed | 60 m/s (scales to supersonic-feeling 250+ m/s with levels) |
| Acceleration to cruise | 1.5 s |
| Turn rate (cruise) | 90 deg/s, increasing at low speed |
| Hover turn rate | 270 deg/s |
| FOV | 70 base, up to 100 at cruise |

**Camera:** third person with spring-arm collision, auto-pullback at speed, and a lock-on mode for fights. First-person flight camera toggles with one input; it uses the same movement and a different camera rig.

**Streaming constraint:** maximum flight speed is set by the chunk streamer (see section 7). The streamer must have the next chunk ready before the player reaches it. If not, speed is clamped smoothly, never abruptly.

### 2.3 Acceptance criteria

- Movement playground scene has: ramps, walls, gaps, a ledge course, a flight ring course, and a tiny city block.
- A tester can complete the parkour course without stopping.
- Taking off, cruising, and landing has no camera clipping through the environment.
- Frame time stays under 16.6 ms in the playground on target hardware.

## 3. Ability System and Time

### 3.1 Data model

`AbilityDef` (Resource):

- `id`, `display_name`, `icon`, `input_slot`
- `cost_energy`, `cooldown`, `cast_time`
- `effects`: ordered list of `EffectDef` (projectile, area blast, impulse, status, time scale, spawn, damage over time)
- `scaling`: `Curve` resources keyed by level (damage, radius, duration)
- `unlock_level`, `hero_ids`
- `counters`: tags that counter-systems check (for example `suppressible`, `mind_controllable`)

`HeroDef` (Resource): base stats, ability list, progression curves, signature mechanic, default customization options.

### 3.2 Energy

A single energy pool (start 100, grows with levels), regenerating at 5/s out of combat and 2/s in combat. Light attacks are free. Powers cost energy or use cooldowns, never both on the same ability, to keep the rules simple.

### 3.3 Slow-motion

**Approach:** `TimeService` sets `Engine.time_scale` to a world scale `s` (for example 0.25). The player's movement and animation are multiplied by `1/s` (capped), so the player keeps near-normal speed while the world slows. This is a known pattern, but physics, animation, particles, and audio must each be checked.

| Level range | Slow-motion duration | World scale | Player bonus |
| --- | --- | --- | --- |
| 3 to 4 | 2 s | 0.4 | none |
| 5 to 9 | 4 s | 0.3 | +20% speed |
| 10 to 19 | 6 s | 0.2 | +40% speed |
| 20+ | 8 s | 0.15 | +60% speed |

Cooldown starts at 12 s and shortens with levels. **Risk to spike first:** verify that `CharacterBody3D`, `AnimationTree`, and `GPUParticles3D` all behave correctly under compensation in a small prototype before relying on it.

### 3.4 Rewind

**Buffer:** every physics frame, store a snapshot for the player and for entities tagged `rewindable` within 60 m: transform, velocity, health, energy, current ability state. Keep 5 seconds (about 300 frames at 60 fps), as a ring buffer.

| Mode | Unlock | Behavior | Cooldown |
| --- | --- | --- | --- |
| Auto-rewind | Level 12 | On a lethal hit, rewind 3 s and restore health to the snapshot | 120 s |
| Manual rewind | Level 20 | Player triggers up to 5 s back | 45 s |

**Rules:** destruction is not rewound (deliberate scope cut), but destroyed chunks may visually reassemble as an effect if the performance cost is low. Enemies restored to their snapshot take the same actions with slight variance. Story-critical triggers cannot be undone (for example a mission fail check) except by design.

**Acceptance criteria**

- Slow-motion toggles with no visible hitch and correct audio pitch shift.
- Rewind restores the player and nearby enemies within 1 frame of accuracy and never leaves the player inside geometry.
- Both features have unit tests for cooldown and duration scaling.

## 4. Combat and Impact Feedback

### 4.1 Damage event

`DamageEvent`: `source`, `target`, `amount`, `type` (impact, energy, sonic, psychic, tech), `force_vector`, `tags`. Everything that cares subscribes: enemies, props, buildings, the HUD.

### 4.2 Impact package

Scaled by `force` (0 to 1):

| Effect | Light | Heavy | Massive |
| --- | --- | --- | --- |
| Hitstop | 2 frames | 5 frames | 9 frames |
| Camera shake | small | medium | large |
| Screen distortion | none | brief ripple | shockwave |
| Debris | sparks | chunks | building damage |
| Sound layers | 2 | 3 | 4+ |

Optional comic touches (impact frame flash, text onomatopoeia, halftone in VFX) are toggled in settings.

### 4.3 Enemy archetypes (slice)

| Type | Health | Behavior |
| --- | --- | --- |
| Street thug | low | Rushes, flees when scared |
| Cop | low to medium | Takes cover, calls for backup |
| Dampener unit | medium | Deploys a field projector, keeps distance |
| Lieutenant | high | Mini-boss with one signature move |
| Villain | very high | Phased boss (section 8) |

**Acceptance criteria**

- A combat test arena shows each hit weight clearly.
- Hitstop never desyncs animations or audio.
- 20 enemies fighting at once holds at least 45 fps on target hardware.

## 5. Destruction

### 5.1 Building structure

Each destructible building is a scene with:

- **Shell:** pre-fractured chunk meshes (start with 30 to 60 chunks per building), parented under a `DestructibleBuilding` node.
- **Damage regions:** 4 to 8 health zones (floors or corners).
- **State machine:** `Intact` → `Cracked` (decals, dust) → `Breached` (chunks detach near impact) → `Collapsing` (progressive failure) → `Rubble` (static remains).

### 5.2 Rules

- A hit above a force threshold detaches chunks near the impact point as `RigidBody3D` (Jolt).
- **Hard cap:** 200 active rigid-body chunks at once (tunable). Over the cap, the oldest chunks sleep, then convert to static rubble, then fade.
- Chunks smaller than a threshold use cheap particle debris instead of physics.
- Chunks inherit force direction so hits look directional.
- Interior spaces are simple boxes; do not model detailed interiors for the destructible shell.
- **Persistence:** save per building ID and state, not individual chunks.
- **Civilians** inside or near a collapse take damage; this raises heat and affects reputation.

### 5.3 Authoring pipeline

A tool script takes a building mesh and a fracture pattern and produces the chunk scene. Start by hand-fracturing one building. Once that works, an agent can build the generator. One working building is the deliverable for the slice.

### 5.4 Acceptance criteria

- Destruction test range: one building, one target-hit button, repeatable.
- Collapsing the building keeps frame time under 20 ms spikes on target hardware, and recovers to normal within 2 seconds.
- The debris cap is respected in a stress test (spawn 10 buildings' worth of hits).
- Saved destroyed state reloads correctly.

## 6. Heat and Police Escalation

### 6.1 Heat value

Heat is 0 to 100, shown as five tiers.

| Tier | Threshold | Response |
| --- | --- | --- |
| 1 | 10 | Patrol units, warnings |
| 2 | 30 | Armed squads, barricades, helicopters |
| 3 | 50 | Dampener units |
| 4 | 70 | Lab-tested animals and mutants |
| 5 | 90 | Mind-controlled supers |

### 6.2 Heat sources and decay

| Event | Heat |
| --- | --- |
| Property damage (per building breach) | +2 |
| Building collapse | +8 |
| Civilian injury | +5 |
| Civilian death | +15 |
| Attacking a cop | +10 |
| Killing a cop | +25 |

Villain path multiplier: 1.5x. Decay: 1 per second when unseen for 20 s, 3 per second when far from any witness, instant drop when changing districts or worlds past a threshold. A **hide state** (rooftops, interiors) speeds decay.

### 6.3 Dampeners

- Short-range field projector; suppresses flight and selected powers inside the field.
- Max suppression 4 s, then the field overheats for 8 s.
- Visible projector with a glowing emitter; destroying it ends the effect.
- Effectiveness shrinks 3% per level, minimum 40%.
- Always paired with other threats so the player has something to do while suppressed.

### 6.4 Acceptance criteria

- A test scene lets the tester set heat and confirm each tier's units spawn.
- Heat decay and hide behavior match the table in an automated test.
- Dampeners never suppress for more than 4 s and always have visible counterplay.

## 7. World, Streaming, and Interiors

- **Chunk size:** 200 x 200 m. The streamer keeps a ring of loaded chunks around the player and predicts ahead based on velocity.
- **Load method:** `ResourceLoader.load_threaded_request`, never a blocking load; spread instancing across frames.
- **Levels of detail:** distant chunks use visibility ranges and simple LOD meshes; far silhouettes use a baked skyline.
- **Interiors:** separate scenes loaded on entry. During the load, a short transition (door push, fade) hides the cost.
- **World travel:** a loading transition between worlds; the previous world is fully unloaded.
- **Speed clamp:** the streamer reports `max_safe_speed`; flight reads it and smoothly caps.

**Acceptance criteria**

- Flying the length of the slice at cruise speed shows no hitches over 33 ms.
- Entering and exiting an interior takes under 3 s and returns the player to the same position.

## 8. Villains, Plots, and the World Director

### 8.1 Plot structure

`PlotDef` (Resource): ordered stages, each with:

- Trigger (time, player action, or previous stage)
- Effects on the world (new enemy spawns, district changes, new hazards)
- Encounters unlocked
- Failure and success outcomes
- Duration before auto-advance

Example (World 1 villain, 3 stages): *Recruit* (mind-controlled civilians appear) → *Build* (a broadcast tower is constructed) →*Strike* (city-wide psychic pulse, boss fight).

### 8.2 Director loop

Every 30 seconds the director evaluates: plot stage, time since last encounter, player location, heat, and district corruption. It rolls on a weighted **encounter table**. Constraints: at most 2 active encounters near the player, and a minimum quiet interval of 60 s so the city has breathing room.

### 8.3 Encounter types (slice)

- **Street crime:** robbery or hostage; light and quick.
- **Villain agent:** a mind-controlled group attacks civilians.
- **Fight-club challenge:** enter the club for a staged fight.
- **Rival hero:** a roaming super picks a fight (tone: comedic).

### 8.4 Defeat consequences: villain growth

Each villain has a **Power Rank** from 1 to 5.

- **Rank up on player loss:** if the player dies in a villain encounter, flees a boss fight, or lets a plot stage succeed, rank increases by 1 (maximum once per 10 minutes).
- **Rank effects:** better tech (new minion types, longer or more frequent scrambles), more powerful attacks, higher aggression, and new roaming patterns.
- **Rank down on player success:** defeating lieutenants, destroying key infrastructure, and rescuing victims reduces rank by 1 (with a floor at the initial rank).
- Rank is saved and visible through the story (villain dialogue and barks change), not as a number.

### 8.5 City corruption (Blight)

Each district has a **Blight** value, 0 to 100. Villain wins raise it; player victories and cleanup activities reduce it.

| Blight | Visual change | Gameplay change |
| --- | --- | --- |
| 0 to 25 | Normal | Normal |
| 26 to 50 | Desaturation, fog, grime, flickering lights | More villain-agent encounters |
| 51 to 75 | Graffiti, dying vegetation, ominous skyline, harsher music | Some civilians hostile or mind-controlled; stricter cops |
| 76 to 100 | Near-monochrome with sickly accent color, warped signs | Ambient hazards, hostile crowds, villain-controlled zones |

- Blight is reversible, so the player is not permanently locked out.
- It is implemented as a shader and lighting parameter set plus prop and decal swaps, cheap on VRAM.
- On the **villain path**, the same system is reframed: you shape the city's corruption and decide whether to ally with the mind controller or rival them.

### 8.6 World 1 villain: the mind controller (placeholder name "The Conductor")

**Theme:** manipulation, broadcast signals, puppet-like minions. Boss fights are mind-games, not just health bars.

**Phases (3):**

| Phase | Behavior | Player counterplay |
| --- | --- | --- |
| 1: Static | Uses control scramble (swap/invert/rotate) every 8 to 10 s; sends controlled civilians and cops | Break line of sight, destroy relay antennas, stay mobile |
| 2: Echo | Adds **Backlash**: for 4 s, each of your attacks deals 5% max health damage to you (cannot kill; leaves you at minimum 10%) | Defend, dodge, or use non-attack abilities (movement, slow-motion) until the aura fades; hitting a marked relay breaks it |
| 3: Chorus | Combines scrambles with controlled supers and area psychic pulses | Fight through, rewind if unlocked, cut the broadcast tower feed |

**Rules:**

- Every scramble and Backlash has a loud tell (1 s telegraph).
- No effect lasts longer than 4 s, and effects never stack in unfair ways.
- Higher Power Rank increases frequency and combines effects, but the telegraph and cap never go away.
- The boss is meant to be "a pain to fight" in a way that rewards awareness, not randomness.

**Acceptance criteria**

- Each scramble type can be triggered in a test arena; HUD shows the new mapping in every case.
- Backlash can never reduce the player below the floor.
- Three testers can beat the boss without scripts in 5 to 10 attempts (balance goal), tuned during playtests.

## 9. Death, Respawn, and Checkpoints

| Context | On death |
| --- | --- |
| Open world | Respawn at the nearest safe location (rooftop, hideout, hospital). Heat resets to 0. Small XP loss (max 5% of current level progress), no loss of unlocked powers |
| Boss fight | Respawn at the start of the current phase; the boss keeps its remaining health only for phase 1 to 2 transitions, resets otherwise (tuned) |
| Story mission | Respawn at the last mission checkpoint (placed every few minutes) |

**Consequences:** dying in a plot encounter can advance the plot or raise the villain's Power Rank (section 8.4). The respawn screen shows a short narrative beat (a news clip, a villain taunt) so defeat feels meaningful and not just punitive.

**Acceptance criteria**

- Death in every context respawns the player within 3 s with no state corruption.
- Rank-up events fire exactly once per defeat.

## 10. Character Customization

Customization is a core pillar (freedom and choice), so it is designed in from the start.

### 10.1 What can be customized

| Category | Options (slice) | Notes |
| --- | --- | --- |
| Name and pronouns | free text, list | Used in dialogue |
| Body | 2 to 3 base body types | One shared skeleton |
| Face and hair | 4 to 6 presets, colors | Modular heads |
| Costume | 3 to 4 sets of modular parts (head, torso, arms, legs, cape, mask), recolorable | Unlockable through exploration |
| Power style | Color and VFX themes for each power | Purely cosmetic |
| Voice | 2 to 3 voice sets | Grunts, quips |

### 10.2 Design rules

- One skeleton and animation set for all bodies so animation work is done once.
- Customization happens at the start (during the amnesia opening, as you look into a broken mirror) and can be changed later at wardrobe locations.
- Costume pieces are collectibles scattered through the world, which rewards exploration.
- Story beats reference choices (name, appearance) but mission logic does not depend on them.
- The good/evil choice is behavioral, not a menu: your actions define reputation, and costume changes can reflect it.

### 10.3 Acceptance criteria

- Customization scene saves and loads a character, and the in-game model matches.
- Any costume combination renders with no clipping at default animations.

## 11. Save System

- Format: versioned JSON (`save_version`), written atomically (write temp file, then rename).
- Contents: player customization, level and unlocks, energy upgrades, story flags, plot stage per villain, villain Power Rank, Blight per district, destroyed building states, heat (reset on load), reputation, collectibles, settings reference.
- Autosave at checkpoints and on safe-zone entry; manual save from the pause menu.
- Migration functions handle older versions.

**Acceptance criteria**

- Save, quit, load round trip restores all listed state.
- Loading a save from the previous version migrates without crashing (test with a fixture file).

## 12. Performance Test Scenes (Summary)

| Scene | Proves |
| --- | --- |
| `movement_playground` | Section 2 feel and framerate |
| `power_arena` | Abilities, slow-motion, rewind |
| `combat_arena` | Impact package, 20-enemy load |
| `destruction_range` | Building states, debris cap |
| `heat_sandbox` | Heat tiers, dampeners |
| `director_sim` | Plot advance, encounter weighting (can run headless) |
| `boss_conductor` | Scrambles, Backlash, phase logic |
| `customization_room` | Save/load of appearance |

## 13. Build Order Implied by These Specs

1. Input and Intent layer
2. Movement playground (feel first)
3. Ability system plus time service (spike the slow-motion compensation early)
4. Combat impact package
5. Destruction on one building
6. Chunk streaming and the slice city
7. Heat and police
8. World director and one villain plot
9. Boss fight, death and respawn, customization, save
10. Opening mission polish

The roadmap doc will turn this order into milestones with exit criteria.

## 14. Open Questions

- Should Backlash damage be purely visual-and-health, or also cause a short stagger that gives the villain an opening?
- How punishing should death in the open world be for new players (assist or easy mode toggles)?
- Do you want accessibility options for scramble effects (reduced intensity or a warning-only mode)?
- Should costume pieces affect stats, or stay purely cosmetic?
