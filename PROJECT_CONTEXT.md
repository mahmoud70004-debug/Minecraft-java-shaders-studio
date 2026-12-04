# Harvex Shaders — Project Context & Change Log

> **Read this file first when continuing the project in a new conversation.**
> It holds every decision, constraint, and change. Update the change log on every change.

## 1. The project

- **Name:** Harvex Shaders (renamed from "OptiShade" in v0.2.0 — that name is already used by a Modrinth modpack).
- **Owner / rights:** Pottsfield Studio. **All rights reserved** (not open source). See `LICENSE`.
- **Goal:** a family of Minecraft Java shader packs. Each **edition** has its own look; all share one
  ultra-light engine with excellent performance.
- **First edition:** **Harvex Pure** — "golden realism": realistic sun, sky and atmosphere, comparable in mood
  to top Java shaders, at mobile-class cost.
- **Language:** all pack text, menus and docs in **simple English**. (The owner chats in Egyptian Arabic.)

## 2. Hard constraints (from the owner)

| Constraint | Value |
|---|---|
| Minecraft | **1.20.4 only** for now |
| Loader | Fabric + **Iris 1.7.2** + **Sodium 0.5.8** (newest Iris for 1.20.4) |
| Test device | Android phone, **MediaTek Helio G99 / Mali-G57 MC2**, **Mojo Launcher** (MJLauncher) |
| Renderer | **LTW** first, **Zink legacy** (Mali plugin) second. **Not Holy GL4ES** (GL2-class, breaks Iris packs) |
| Performance | Must be extremely light on that phone, even when that is hard |
| Scope order | Overworld first. Nether and End later |
| Add-ons | No Distant Horizons / mod integrations until a stable version |
| PBR | Not yet; realism through lighting first |
| Downloads | Through **GitHub Pages** direct link (owner cannot download from the repo branch) |
| Visual target | The 4 images in `docs/references/` (3 day, 1 night) |

## 3. Visual targets (docs/references/)

| Image | Key look |
|---|---|
| `day-cherry-grove.jpg` | Low golden sun, warm haze, back-lit glowing grass/leaves, pink-orange glow |
| `day-bamboo-forest.jpg` | Strong volumetric sun beams between trunks, saturated green, soft bloom |
| `day-greenhouse.jpg` | Dappled sunlight patches through glass roof and leaves, bright warm interior |
| `night-ruins.jpg` | Deep saturated blue night, many bright stars, glowing moon with halo, lantern accents |

How each look is produced cheaply: see `docs/ARCHITECTURE.md` §4.

## 4. Engine summary

- Forward rendering only, one `R11F_G11F_B10F` colour target. Vertex-hoisted lighting. No discard in solid terrain.
- Analytic sky (Rayleigh + Mie + ozone). Constants in `lib/atmosphere.glsl` must match
  `tools/preview/atmosphere_preview.py`.
- Shadow pass: depth only, terrain + player, leaves alpha-tested (dappled light).
- `composite` (1/4 px): sun rays (colortex1.r) + volumetric light (colortex1.g) + bloom seed (colortex2).
- `composite1` (1/16 px) and `composite2` (1/64 px): blur pyramid (colortex3, colortex4) for bloom and DOF.
- `final`: DOF, bloom, light colours, exposure (computed in VSH), moonlight shift, ACES, grade, vignette, dither.
- Three profiles in `shaders.properties`:

| Profile | Shadows | Volumetric light | Sun rays | Bloom | DOF | Shadow map / dist | VL samples |
|---|---|---|---|---|---|---|---|
| LITE | off | off | on (4) | on | off | 512 / 32 | 3 |
| BALANCED (default) | on | on | on (6) | on | off | 1024 / 48 | 5 |
| CINEMATIC | on | on | on (12) | on | on | 2048 / 96 | 10 |

- Block ids (`block.properties`): 10001 small plants · 10002 leaves/vines · 10003/10004 tall plant lower/upper ·
  10010 water · 10020 light emitters (masked glow) · 10021 lava.
- Edition look lives in `src/editions/<id>/shaders/lib/edition.glsl`
  (`GRADE_CONTRAST`, `GRADE_SATURATION`, `GRADE_TINT`, `SUN_TINT`, `NIGHT_COLOR`).

## 5. How to build and publish

```bash
# glslang is needed for --validate (CI installs glslang-tools via apt)
python3 tools/build.py --validate --publish
git add -A && git commit -m "..." && git push
```

- `--publish` copies the zip to `docs/download/` as both a fixed-version file and `*-latest-*.zip`,
  and rewrites `docs/index.html`.
- **GitHub Pages** serves the `/docs` folder of the working branch:
  `https://mahmoud70004-debug.github.io/Minecraft-java-shaders-studio/`
  Latest file: `.../download/Harvex-Pure-latest-mc1.20.4.zip`.
  If the work moves to `main`, change the Pages source in repo Settings → Pages.
- **Pages must be switched on once by the owner** (the agent token gets HTTP 403 on the Pages API):
  Settings → Pages → Build and deployment → Source "Deploy from a branch" →
  branch `arena/656f1b39-minecraft-java-shaders-studio`, folder `/docs` → Save.
- Direct file link that works without Pages:
  https://github.com/mahmoud70004-debug/Minecraft-java-shaders-studio/raw/arena/656f1b39-minecraft-java-shaders-studio/docs/download/Harvex-Pure-latest-mc1.20.4.zip
- GitHub Releases cannot be used from the agent sandbox (uploads.github.com is blocked).
- Code rules: `#version 120` compatibility GLSL; no `textureGather`, `texelFetch`, `layout()`, `#extension`,
  compute, SSBO. Validate every profile before publishing.

## 6. Change log

### v0.2.0 — 2026-12-04
- **Renamed** OptiShade → **Harvex Shaders**; edition is now **Harvex Pure**. Macro guards `OS_*` → `HX_*`.
- **All text in simple English:** menu labels rewritten; `docs/ARCHITECTURE.md` and `docs/TESTING.md` translated.
- **New look features (toward the references):**
  - Foliage translucency / leaf glow (`FOLIAGE_GLOW`), per-vertex, shadow-masked.
  - Warm ground bounce light in ambient.
  - Volumetric light (`VOLUMETRIC_LIGHT`, `VL_SAMPLES`, `VL_STRENGTH`): shadow-map march at 1/4 resolution.
  - Bloom (`BLOOM`, `BLOOM_STRENGTH`): 3-level blur pyramid at 1/4, 1/16, 1/64 pixels.
  - Depth of field with auto-focus (`DOF`, `DOF_STRENGTH`), reuses the bloom blur. On in CINEMATIC only.
  - Night: moon light 2.2× brighter and bluer, bluer night sky floor, stars 7.5× brighter, moon drawn bright
    enough to bloom into a halo, scotopic blue shift in final (`NIGHT_TINT`, dark pixels only).
  - Pure grade: warmer sun (`SUN_TINT`), +10 % saturation, +5 % contrast, warm white balance.
- `programs/godrays.glsl` replaced by `programs/gather.glsl` + `programs/blur.glsl`; new wrappers composite1/2.
- Debug views 3 (light beams) and 4 (glow) added.
- **Downloads moved to GitHub Pages** (`docs/download/`, `docs/index.html`, `tools/build.py --publish`).
  The old `builds/` folder was removed.
- New `docs/SETUP.md`: exact Mojo Launcher / renderer / mods / video settings.
- Reference images stored in `docs/references/`.
- Validated: 42 programs × 3 profiles compile with glslang 15.1.0.

### v0.1.0 — 2026-12-04 (as "OptiShade Pure")
- First engine: forward pipeline, analytic sky, vertex-hoisted lighting, distorted shadow map with hardware PCF,
  quarter-resolution sun rays, auto-exposure in the final VSH, ACES tonemap, waving plants, water waves.
- Build tool with glslang validation of every profile, CI workflow, offline sky preview tool.

## 7. Status and next steps

- **Not yet tested on the phone.** First job: owner runs `docs/TESTING.md` and sends FPS + screenshots + log.
- Known risks: LTW has incomplete GL 3.2 on GLES 3.0; Iris entity-model glitches reported on some phones
  (MojoLauncher issue #72). Shader has no explicit precision qualifiers (MobileGlues may need them).
- Next ideas after testing: tune VL/bloom strength from screenshots; cheap screen-space water reflections;
  cloud layer; lantern/torch flicker; Nether and End lighting; a second edition.
