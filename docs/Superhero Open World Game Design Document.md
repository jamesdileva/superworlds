# Superhero Open World: Game Design Document

*GDD v0.1. Companion to the Vision, Pillars & Technical Architecture doc. All names are placeholders; all numbers are starting points to tune in playtests.*

## 1. Locked Decisions

These came out of the open questions and now apply across all docs.

| Topic | Decision |
| --- | --- |
| Camera | Third person primary. Optional first-person mode for flight (and possibly laser/aim moments) |
| Art style | Gritty comic-book stylized: between realistic and cartoon |
| Input | Controller-first design, full keyboard and mouse support as an option |
| Multiplayer | None at launch. Possible future: 5v5 open-world hero battles (see section 14) |
| Tone | Mixed on purpose: dark and gritty, over-the-top and darkly funny, and grounded normal moments |

## 2. Game Overview

**Genre:** open-world superhero action sandbox.\
**Perspective:** third person, with first-person flight option.\
**Rating target:** mature (graphic violence, destruction, crude humor).\
**Platform:** PC first (target hardware: 4 GB VRAM class GPU).

**Elevator pitch:** You wake in the rubble of a half-destroyed city with no memory and enormous power. Cops hunt you, a villain is already scheming, and clues suggest you caused the destruction yourself. Fly, run, smash, and slow time, then choose whether to atone or finish what you started.

## 3. Core Gameplay Loops

### Moment to moment (seconds)

Move (fly, run, climb) → engage (hit, blast, grab) → feel the impact (hitstop, debris, shockwave) → move again. The loop should be fun with no objective at all.

### Minute to minute

Spot something (a plot event, a crime, a rival, a mystery) → travel there using movement powers → resolve it by force or cleverness → earn XP and reputation, and gain or lose heat.

### Session

Follow story missions, stop or join villain plots, explore for lore clues and power unlocks, and manage heat. Each session should leave the city visibly different.

### Campaign

World 1 reveals who you are and what happened. You defeat or join the world's villain, then travel to a new world with a new villain and new rules. Powers and reputation carry over.

## 4. Controls (Controller-First)

Core principle: one stick moves you, one aims the camera, and a small number of buttons do a lot via context and modifiers. A radial or quick-select handles extra powers so nothing needs 20 buttons.

| Input (controller) | Ground | Flight |
| --- | --- | --- |
| Left stick | Move | Steer |
| Right stick | Camera | Camera / look |
| A | Jump / vault | Ascend or boost |
| B | Slide / roll | Brake / hover |
| X | Light attack | Strike |
| Y | Heavy attack / grab | Heavy strike / grab |
| Right trigger | Power attack (held for charge) | Power attack |
| Left trigger | Aim / focus (slow zoom) | Precision aim / first-person toggle |
| Right bumper | Sprint / super-run | Cruise speed (afterburner) |
| Left bumper (hold) | Power wheel | Power wheel |
| D-pad | Quick abilities (slow-mo, rewind, clap) | Same |

Keyboard and mouse use the same action names with a remappable layout. Input must be built on Godot's action map from day one so both schemes work without code changes.

## 5. Movement Design

Movement is the headline feature and the first thing to build and tune.

### Ground (parkour)

- Sprint, jump, slide, vault low obstacles, mantle ledges.
- Wall-run along vertical surfaces (a Level-up for the speedster hero; limited for the starting hero).
- Wall-climb with ledge snapping.
- Momentum is preserved: chaining vault into slide into jump should feel like flow, not stop-start.
- Ground movement is intentionally good enough that you sometimes prefer it to flight, especially inside tight spaces.

### Flight

- **Takeoff:** instant, from any state, with a short burst of dust or a shockwave on launch.
- **Cruise:** fast travel with a pulled-back camera, speed lines, and wind audio.
- **Hover/combat:** slower and more precise, strafing and orbiting targets.
- **First-person flight (optional):** toggled for immersion and for narrow gaps. It uses the same controller with a different camera.
- Landing can be a hard-landing attack (crater, shockwave), scaling with fall speed.
- Top speed grows with levels. Flight speed is limited by streaming: the engine must be able to load chunks as fast as you can fly. We set the speed cap at the highest value streaming can support, then use fog, landmarks, and transitions to hide the limit.

### Movement Feel Checklist

- Acceleration and deceleration curves are tuned in resource files, not code.
- Camera FOV widens with speed.
- Every movement state has audio, particle, and screen feedback.
- A "movement playground" scene exists for tuning with zero content.

## 6. Powers and Progression

### Principles

- Powers are **earned**, so progress feels like growing into your abilities (and fits the amnesia story: you rediscover them).
- Each hero has a **signature mechanic**, not just a different color of the same moves.
- Every power has an upside, a cost (energy or cooldown), and a counter.

### Starting Hero (flier / bruiser)

Unlock levels are proposals to tune.

| Level | Strength | Speed / Time | Flight | Other |
| --- | --- | --- | --- | --- |
| 1 | Heavy punches, throw small objects | Basic super-run | Basic flight |  |
| 3 | Ground slam shockwave | Slow-motion (short, about 2 s) |  |  |
| 5 | Lift and throw vehicles | Slow-motion lengthens | Faster cruise | Heat vision (lasers) |
| 8 | Hit-through-walls impact | Slow-motion + run speed bonus |  |  |
| 10 | **Clap** sound wave (area stagger, glass break) |  | Aerial dive attack |  |
| 12 |  | **Auto-rewind** on death (3 s, long cooldown) |  |  |
| 15 | Throw buildings pieces | Slow-motion at high duration | Very fast cruise | **Breath** wind blast |
| 20 | Building-scale blows | **Manual rewind** | Supersonic flight |  |
| 25 | Peak-power strikes with massive debris | Maximum slow-motion |  | Signature move (placeholder) |

### Speedster Hero (later unlock or alternate character)

Same framework, different curves:

- Slow-motion is the main attack tool: longer, with a bigger speed bonus.
- **Wall-running** from the start, and vertical running unlocked early.
- **Freeze-frame:** pause time to set up a scene (reposition enemies, arrange objects, then resume). Heavy energy cost, designed as a puzzle and combat tool.
- Time effects are stronger than the starting hero's, but strength is weaker. The strength/time tradeoff is the identity.

### Time System Notes

There is one global `TimeService`. Slow-motion scales the world while the player keeps acting at a modified scale. Rewind stores a short buffer of snapshots of the player and nearby actors (see the architecture doc). Rewind does not undo destruction, which is a deliberate scope decision.

### Future Hero Ideas (data-driven)

- Telekinetic: lifts and throws objects, shields, crushes.
- Mind controller: takes over enemies and civilians briefly.
- Shapeshifter, energy projector, plant/earth manipulator, and so on.

Heroes are `HeroDef` resources, so adding one is mostly adding data and a few effect types.

## 7. Combat and Destruction Feel

- **DBZ-style fights:** big hits send people through buildings. The environment is a weapon and a victim.
- **Impact package** on every strong hit: a few frames of hitstop, camera shake, distortion, layered sound, debris, and comic-style impact frames.
- **Grabs and throws:** pick up an enemy, car, or chunk of wall and use it.
- **Enemy types (slice):** street criminals, cops, dampener units, villain lieutenant, villain boss.
- **Civilians:** panic and flee. Casualties raise heat and affect reputation. In the villain path, the tone of consequences shifts but still exists.
- **Destruction rules:** buildings crack, shed debris, and collapse in stages. A hard debris cap protects performance. The destroyed state persists per building.

## 8. World Design

### The City (World 1, placeholder name: Neon Harbor)

A fictional city blending Los Angeles and New York: sunbaked boulevards, dense downtown towers, a harbor, an elevated rail line, and a faded entertainment district. Parts are already ruined from the event you caused.

### Slice Districts (4 to 6 blocks)

| District | Role |
| --- | --- |
| Ruined Core | Where you wake up; rubble, collapsed towers, tutorial space |
| Market Strip | Living streets with shops, civilians, normal interactions |
| Rail Yard | Parkour playground; elevated tracks and industrial sections |
| Underground club | Fight-club interior; side events and rivals |

### Interiors

Small separate scenes: apartments, a corner store, a lab, the club. Used for story beats, lore clues, and fights where destruction is limited by room size.

### Later Worlds

Each is a compact sandbox with its own villain, visual theme, ambient events, and a twist on the rules. Examples: a neon cyberpunk district, a mythic or fantasy-flavored realm, a sunken or industrial world, a suburban "too-normal" world hiding something. Worlds load separately, so each has its own performance budget.

## 9. Police and Heat System

The cops hate every super, good or bad, because of the damage and the deaths. Villains are hated more.

| Heat tier | Response | Notes |
| --- | --- | --- |
| 1 | Patrol units, warnings | Low pressure; flee or ignore |
| 2 | Armed squads, barricades | Heavier fire, roadblocks |
| 3 | **Dampener units**: tools that suppress flight and powers briefly | Short duration, telegraphed, destroyable emitters |
| 4 | Lab-tested animals and mutants | Weird, fast, hard to predict |
| 5 | **Mind-controlled supers** | Boss-like fights; breakable via a control device |

**Fun rules (from the pillars):** dampeners never lock you out for long, always have counterplay, and lose effectiveness as you level. Heat decays when you hide, change location, or clean up. Villain-path play raises heat faster and unlocks harder responses sooner.

## 10. Villains and the World Director

- Every world has a main villain with a **Plot**: a staged plan (recruit, steal, build, strike) that advances on a clock.
- Player actions can accelerate, slow, or redirect a plot. Ignored plots escalate and change the city (new hazards, occupied districts, new enemy types).
- **Random encounters** come from a weighted pool: robberies, hostage situations, rival-hero clashes, fight-club challenges, rogue mutants, mind-controlled civilians.
- The city should feel different on each return visit, and not safe for long.
- The **fight club** is a recurring side system: enter underground fights against escalating opponents for XP, reputation, and story hooks.

## 11. Campaign and Story

### Structure

1. **Awakening:** wake in the ruined district with amnesia. Learn movement, then basic combat.
2. **Rediscovery:** each power you regain triggers a fragment: flashbacks, environmental clues, other characters' reactions.
3. **The villain moves:** a world villain begins their plot; you are drawn in.
4. **The truth:** midway, you learn you caused the destruction in a fight where you lost your memory.
5. **The fork:** you choose how to respond (see section 12).
6. **The finale:** confront the villain (or ally with them) and close World 1.
7. **New worlds:** travel onward, carrying power, reputation, and consequences.

### Opening Mission (slice)

"Wake Up": you wake in rubble, a civilian pulls you out, and the cops arrive hostile. You learn movement and your first power, and escape through the Ruined Core. A piece of memory returns as a short, unclear flashback. The mission ends at the Market Strip, where you hear about a villain's plot.

### Normal Interactions

Not everything is combat. Shop owners, neighbors, and civilians give quieter moments: small favors, jokes, human reactions to the damage. This supports the tonal range and makes the city feel lived in.

## 12. Hero vs. Villain Path

| Element | Hero | Villain |
| --- | --- | --- |
| Missions | Protect, rescue, stop plots | Intimidate, steal, take territory |
| Heat | Slower to rise | Faster; higher response tiers sooner |
| Civilians | Grateful (some), wary | Fearful; some join you |
| Allies | Underground resistance, ex-cops | Gangs, a rival villain's lieutenants |
| Story beats | Atonement, uncovering the truth | Embracing power, rewriting the truth |
| Ending flavor | Redemption (with cost) | Domination (with cost) |

The fork shares most locations and assets and diverges in missions, dialogue, faction reactions, and encounter weighting. Reputation values shift continuously, so players can be shades of gray, with a major branch at the story fork.

## 13. Tone, Art Direction, and Presentation

### Tone

The game deliberately mixes three registers, tied to context:

- **Dark and gritty:** main story beats, the ruined core, the truth reveal.
- **Over-the-top and darkly funny:** random encounters, villains' schemes, fight club, enemy barks.
- **Grounded and normal:** market strip, civilians, quiet missions.

The key risk is tonal whiplash. Control it by assigning registers to areas, encounter types, and mission types, rather than mixing them randomly mid-scene.

### Visual Style: gritty comic-book stylized

- Strong silhouettes, bold outlines or edge highlights, and slightly exaggerated proportions.
- Muted, dirty city palette with saturated power effects as the visual punch.
- Comic-inspired flourishes used sparingly: impact frames, halftone in effects, onomatopoeia on big hits as an option.
- This style is also friendly to 4 GB VRAM: simple textures, shaders and effects carry the look.

### Audio

Heavy impact sound design, a dynamic score that shifts with tone and heat level, and flavorful dialogue barks. Distinct audio cues for each power.

### UI

Minimal HUD: health, energy, heat, and a compact power wheel. Diegetic touches where possible (comic panels for flashbacks, for example).

## 14. Future: Co-op and 5v5 Hero Battles

Not in scope now, but we avoid decisions that would make it impossible.

- Keep gameplay logic independent from rendering and input, so state could be replicated later.
- Avoid hard-wiring "the player" as a global singleton. Use a player reference or list.
- Abilities as data and events as messages are both friendly to networking.
- Realistically, 5v5 with destruction and flight is a major project. A likely path would be a separate arena mode with limited, server-authoritative destruction, built after the single-player game is solid.

## 15. Vertical Slice Content List

- 1 hero with levels 1 to 10 powers (flight, strength, slow-motion, laser, clap)
- 4 to 6 city blocks with 4 districts and about 5 enterable interiors
- 1 destructible building type with debris cap
- Heat tiers 1 to 3 (patrol, squads, dampener unit)
- 1 villain with a 3-stage plot, 2 random encounter types, and 1 fight-club event
- Opening mission plus 1 follow-up mission
- Save and load, controller and keyboard support
- A movement playground and a destruction test range for tuning

## 16. Next Questions

- Which villain concept should World 1 use: a mind controller (fits the later mind-controlled supers), a tech tyrant, or something else?
- How much does player death matter: respawn at checkpoints, or lasting consequences?
- Should the starting hero be customizable (look, name), or a fixed original character?
- What's the target length of World 1 content: a few hours, or a short demo first?
