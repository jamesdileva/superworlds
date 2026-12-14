# Sprint 11 — M10 Story Slice

*Roadmap milestone M10 (see `Superhero Open World Roadmap.md` §M10 + System Specs §9–§11 + Narrative Bible §7/§14 slice scope). Sprint loop: plan → scope → implement → verify → commit → push. Logged in `worklog.md`; owner notes queue in `docs/playtest-backlog.md`.*

**Goal:** a new player can start, customize, finish the opening, and reach the boss without developer help — and everything saves.

## Scope (in)

- [x] **SaveSystem** (`core/save_system.gd` autoload): versioned JSON, atomic write (tmp+rename), sections player/story/world_director/destruction/heat(recorded, reset on load per Specs §11); `migrate()` seam + version-reject; settings file (scramble mode/scales/volume/fullscreen) applied on boot (`load_settings` called by scenes' first frames via autoload `_ready`).
- [x] **Customization** (`player/customization.gd` component, created by controller): name/pronouns/body(3)/face(4)/hair style+color/costume schemes(4)/cape/mask with clamped cycle APIs + dict round-trip + own JSON file; visual application on the player pivot (scale, head/hair variants, cape, mask, costume materials). **Customization room** scene: ruined-apartment corner + broken mirror, full key controls + name LineEdit, save/load appearance (F8/F9 local file).
- [x] **Story state** in GameState: `story_flags` dict + `reputation` (-100..100, hero+/villain−) with helpers.
- [x] **Missions** (`story/`): `MissionDef`/`MissionStepDef` (reach/defeat/talk/collect/choose objectives, dialogue lines, flashback text, complete flags, reputation deltas), `MissionRunner` (zone areas, enemy spawns via factory, NPC proximity dialogue, key/Joypad choices, checkpoint meta, screen flashback label), `NPCActor` (named capsule + nameplate), `LoreClue` (collectible pickup → flag + text).
- [x] **Opening scene** (`tools/test_scenes/opening_mission.*`): continuous diorama (Ruined Core wake → Market end): Wake Up (move/flight zones, Dell, cop ambush, market arrival, hero/villain choice) chained into Static (Tam dialogue, controlled civilians, Metronome lieutenant, evidence-photo clue, black-van cliffhanger flashback, autosave). Customization panel on Tab (mirror prop at wake point; same component API as the room).
- [x] **Death/respawn flows:** mission checkpoints via `respawn_override` meta consumed by controller death (priority over nearest marker); boss arena keeps R-reload (phase respawn = full refight for the slice, noted).
- [x] **Intent:** `interact` action (E / joypad Dpad-Left) through the lag pipeline.
- [ ] Interpretation choices (M10 "basic"): villain multiplier on HeatService stays 1.0 until the M10 fork flag exists — reputation stub sets `story_flags.path` choice only; settings menu is keyboard-driven (no pause menu yet — M10 exit is about systems, menu art is M11 polish).

## Out of scope

- Full hero/villain mission fork (post-slice expansion), named-lieutenant boss phases (Metronome is a tuned enemy def here), Ward Nine, save slots UI (single slot + settings file), cloud anything.

## Verify (Roadmap M10 exit criteria)

1. [x] Import clean; suite green (**81/81**: 74 + 7 save/customization/story).
2. [x] Probe (opening scene, synthetic drive): zones advance, flashbacks fire, cops defeated, choice sets reputation −15 + flag, Tam dialogue completes, agents + Metronome defeated, clue collected (flag + autosave file exists), customization save/load round-trip in-scene. Room scene loads clean (arity bug in its `_box` caught by load check + fixed).
3. [ ] Owner gate (backlog): start→customize→Wake Up→Static→boss arena path with no developer help; save/quit/load restores everything listed.

## project.godot changes (explicit)

- `[autoload]` +`SaveSystem`; `[input]` +`interact`.
