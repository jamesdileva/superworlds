# Sprint 12 — M11 Polish and Demo

*Roadmap milestone M11 (see `Superhero Open World Roadmap.md` §M11). Sprint loop: plan → scope → implement → verify → commit → push. Logged in `worklog.md`; owner playtest queue continues in `docs/playtest-backlog.md` (Sprint 12.1 reserved for owner-driven fixes).*

**Goal:** the vertical slice is presentable — within frame/VRAM budgets, audible, crash-free in soak, exportable as a demo.

## Scope (in)

- [x] **Performance pass:** throttle `PoliceDirector` witness LOS raycasts (0.2 s cadence, cached seen-state); pool impact burst particles in `ImpactService` (+ building dust routes through it); `PerfOverlay.attach_to()` wired into city/opening/combat/boss/sandbox/range/sim scenes; city void-fall safety (last-safe-position respawn when y < −20 beyond chunks).
- [x] **Procedural audio** (`audio/audio_service.gd` autoload): all SFX synthesized to PCM at boot (thud tiers, laser, slam, clap, whoosh, chime, level-up, denied buzz, telegraph ping, pickup) + looping pad music bed; pooled 3D players; wired to impacts, casts, level-ups, slow-mo, clues, boss telegraphs. No binary assets (4 GB-friendly, zero pipeline).
- [x] **Soak + perf probes:** city cruise/stress frame-CPU timings, destruction-collapse frame timings, 60 s synthetic soak (travel/casts/heat spikes) with zero script errors asserted.
- [x] **Demo export:** preset committed + command attempted (fails only on missing templates — preset itself parses; README documents the one-time template install). `export_presets.cfg` (Windows desktop) + build attempt if templates are installed; otherwise preset + documented one-command export in README. `builds/` git-ignored.
- [x] **Tests:** audio generation smoke (streams non-empty, pooled play doesn't error headless).

## Out of scope

- Recorded trailer (owner captures from the demo build), composed score (procedural pad is the M11 placeholder), owner-backlog gameplay fixes (Sprint 12.1).

## Verify (Roadmap M11 exit criteria)

1. [x] Import clean; suite green (**84/84**: 81 + 3 audio).
2. [x] Soak probe: 2900 physics frames (~48 s) of district teleports/casts/heat-spike/tower collapse in the live city — **zero script errors**, tower Rubble via real slam casts, heat decayed 65→18 under the director. Callback-interval timings (avg 16.7 ms = fixed timestep, max 20.9 ms in collapse window) are scheduling artifacts headless; GPU fps remains owner-overlay territory (backlog).
3. [x] Export attempted: preset `Windows Desktop` parses; fails only "No export template found" (templates not installed on this machine) — README documents install + command.

## project.godot changes (explicit)

- `[autoload]` +`AudioService`; `builds/` in `.gitignore`; `export_presets.cfg` added (not a project.godot edit).
