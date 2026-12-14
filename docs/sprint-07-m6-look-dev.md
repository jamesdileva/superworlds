# Sprint 07 — M6 Look Development

*Roadmap milestone M6 (see `Superhero Open World Roadmap.md` §M6 + System Specs §13 tone/art). Carries the M5 owner note (doors detached from buildings). Process: agent experiments with 2–3 options, owner critiques, winner becomes the style guide (AGENTS.md §9).*

**Goal:** gritty comic-book identity that holds the 4 GB VRAM / frame budgets, with power VFX reading distinctly.

## Scope (in)

- [x] **Door attachment fix (M5 owner note):** portal doors get a host building fused behind the facade in `CityChunkBuilder._door()` so entrances read as part of a building, not standalone slabs. Regenerate packed chunks; screenshot-verify at the Market apartment door.
- [x] **Look experiment scene** (`tools/test_scenes/look_stress_shot.*`): street corner + destructible tower slice + targets + player, with runtime-switchable looks:
  - `0` RAW — current vanilla blockout materials/lighting.
  - `1` GRADE — environment adjustments (contrast/saturation), fog, ACES-ish tonemap via Environment.
  - `2` INK (recommended) — GRADE + inverted-hull black outlines on architecture/player/enemies.
  - `3` TOON — GRADE + custom spatial shader (`assets/shaders/comic.gdshader`): quantized diffuse bands, halftone dots in shadow, fresnel edge darkening.
- [x] **Tentative winner applied to the city:** outlines in the chunk builder (flag `USE_OUTLINES`, easy flip) + grade adjustments in `city_slice` environment — pending owner pick (flip = builder const + regen).
- [x] **Power VFX identity touches:** slow-motion grade (desaturate/dim via WorldEnvironment while `TimeService` slow-mo active, driven from `CameraRig`), flight speed lines (camera-local particle streaks above cruise ratio), existing beam/ring/burst palette documented in the guide.
- [x] **Style guide** (`docs/style-guide.md`): palette, outline/shader rules, effect color language, do/don't, budget notes, decision record (owner pick pending at ship time).
- [x] Evidence: screenshots of modes 1/2/3 + city door close-up (probe scenes, deleted after; PNGs in the local temp evidence folder).

## Out of scope

- Final art assets/meshes (M6 is identity, not content), audio identity (M6 audio pass when assets exist), post-processing distortion (custom shader/full-screen pass — candidate after direction pick).

## Verify (Roadmap M6 exit criteria)

1. [x] Import clean; suite green (**57/57**, no new suites needed for visual work). Stress scene error-free in modes 1/2/3 (probe screenshots; shader syntax + exposure fixed across two iterations).
2. [x] City regenerated chunks stream (probe settle + door close-up: facade now fused to host building, outlines visible at blockout scale).
3. [x] **Owner gate PASSED 2026-12-13:** pick = **INK city + GRADE interiors hybrid**, locked (`m6-direction-lock` branch: interior exit-door outline exception + regen + interior screenshot verified outline-free).
4. [ ] Budgets owner overlay check in stress scene modes 2/3 (blockout-trivial now; re-measure with real meshes).

## project.godot changes (explicit)

- None planned.
