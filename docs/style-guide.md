# Style Guide — SuperWorlds (M6, Sprint 07 draft)

*Gritty comic-book stylized. Owner direction pick pending (see Decision); tentative shipped direction = **INK** (Grade + inverted-hull outlines). This guide is the contract every later asset follows — update it when the pick lands.*

## The three candidate looks (stress scene: `tools/test_scenes/look_stress_shot.tscn`, keys 0–3)

| Mode | What | Cost | Read |
| --- | --- | --- | --- |
| 0 RAW | Vanilla materials/lighting (pre-M6 blockout) | — | Baseline |
| 1 GRADE | ACES tonemap, contrast 1.12, saturation 0.85, depth fog 140→420 m (city) | ~free (post) | Muted, gritty |
| 2 INK ★ | GRADE + inverted-hull outlines (black, unshaded, cull-front, scale ~1.04) on architecture | +1 draw per outlined mesh | Comic ink edges, silhouettes pop |
| 3 TOON | GRADE + `assets/shaders/comic.gdshader` (2-band diffuse, halftone dots in shadow, fresnel rim-to-dark) | 1 cheap spatial shader | Flat color fields, print texture |

Evidence screenshots (owner machine): `look_mode1_grade.png`, `look_mode2_ink.png`, `look_mode3_toon.png` in the local temp evidence folder; live-switch in the stress scene yourself (`godot --path . res://tools/test_scenes/look_stress_shot.tscn`, keys 0–3, F6 unlocks abilities for smashing under each look).

## Palette anchors (current blockout values, keep muted/dirty)

| Role | Color | Use |
| --- | --- | --- |
| Player | orange `0.85,0.45,0.15` | Always the saturated focal point |
| Concrete | `0.42–0.56` warm grays | Buildings, ruined core darker `0.38` |
| Thug red | `0.72,0.36,0.3` | Enemy readability at distance |
| Cop blue | `0.28,0.38,0.72` | Authority readability |
| Neon accent | magenta `1.0,0.3,0.75` (unshaded) | Club/signage only — never body colors |
| Powers | laser/slam orange-red, clap ice-blue rings, sparks yellow→orange→red by tier | Effect language below |

Rules: city stays desaturated so powers/enemies pop; saturation budget goes to gameplay signals first. One neon hue family per district max.

## Rules by system

- **Architecture:** strong silhouettes (massing first), roofs get slabs/units, outlines (INK) hug geometry — never floating decal outlines. Damaged/destroyed states tint darker (already in DestructibleBuilding crack tint).
- **Characters:** readable at 30 m+ (capsule blockout today; final models keep the silhouette + one accent color).
- **Effects:** impact sparks color = tier (yellow light / orange heavy / red massive); slam/clap rings expand on the ground plane; laser stays a hot core beam; slow-mo desaturates the world (rig-driven grade) while the player stays readable; flight speed lines only past cruise ratio 0.65.
- **Lighting:** one shadow-casting sun, procedural sky, fog for depth (140→420 m city). No per-actor lights (VRAM). Interiors: emissive strips read as practicals.

## Budgets (unchanged, AGENTS.md §7)

Outlines double-draw architecture meshes only — blockout boxes make this trivial now; re-measure when real meshes land (owner overlay in stress scene mode 2/3). Shader stays single-pass, no screen-space passes until a direction pick justifies them.

## Decision

- [x] **Owner pick 2026-12-13: INK exteriors / GRADE interiors (hybrid).** City exteriors = Grade + inverted-hull outlines (`CityChunkBuilder.USE_OUTLINES=true`); interiors = Grade only (no outline children — builder `_door(..., outline_host=false)` for exit doors, interior props never outlined). TOON shader remains in the stress scene as a future selective option (UI moments/interior accents if wanted later).
- Stress scene keeps all modes as the regression shot; mode 2 label now reads "INK (city) — OWNER PICK".
