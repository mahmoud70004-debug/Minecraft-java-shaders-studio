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
| Performance | Must be extremely light on that phone, even when that is hard. **Performance vs quality is the top priority** (owner, after v0.2 test) |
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

## 4. Engine summary (v0.3 "mobile-first")

- **Display-direct forward:** every gbuffers program lights + fogs + tonemaps once and writes 8-bit colour
  (`colortex0` RGBA8). Exposure, white balance, night shift and (1 - fog) are folded into vertex light colours.
- **CPU sky maths:** custom uniforms in `shaders.properties` (`hxDirect`, `hxAmbSun`, `hxAmbMoon`, `hxSkySun`,
  `hxSkyMoon`, `hxSky`, `hxDay`) computed from `sunAngle` + `rainStrength`. Must stay in sync with
  `lib/atmosphere.glsl`. `sunPathRotation` is fixed at -30 (expressions use cos 30° = 0.8660254).
- Analytic sky (Rayleigh + Mie + ozone); per pixel only in the sky and water reflections, with uniform
  branches that skip the moon by day / the sun by night.
- Shadow pass: depth only, terrain + player, leaves alpha-tested (dappled light); grass/flowers/crops removed
  unless `PLANT_SHADOWS`.
- `composite` (1/4 px): sun rays (colortex1.r) + light beams (colortex1.g). Off in Lite.
- `final`: glow + DOF from hardware mipmaps of colortex0, shafts, vertex-measured sun glare, vignette, dither.
- Three profiles:

| Profile | Shadows | Grass shadows | Sun rays | Light beams | Glow | DOF | Shadow map / dist |
|---|---|---|---|---|---|---|---|
| LITE | off | off | off (glare only) | off | off | off | — |
| BALANCED (default) | on | on | off | on (4) | on | off | 1024 / 32 |
| CINEMATIC | on | on | on (6) | on (6) | on | on | 1536 / 48 |

- Block ids (`block.properties`): 10001 small plants · 10002 leaves/vines · 10003/10004 tall plant lower/upper ·
  10010 water · 10020 light emitters (masked glow) · 10021 lava.
- Edition look in `src/editions/<id>/shaders/lib/edition.glsl`
  (`GRADE_CONTRAST`, `GRADE_SATURATION`, `GRADE_LIFT`, `GRADE_TINT`, `SUN_TINT`, `NIGHT_COLOR`).
- `tools/build.py --validate` compiles all programs for every profile **plus** extra corner cases
  (`EXTRA_TESTS`: all off, beams only, every debug view).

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

### v0.4.0 — 2026-12-04 — clearer shadows, cinematic sun & moon, real beams
Owner feedback on v0.3.0 (one Cinematic screenshot, F3 open): pack loads fine (**custom uniforms work in Iris
1.7.2 + LTW**). FPS Cinematic 10 → 15-16, Balanced 18 → 20. F3 showed **Display 2060×972, GPU 100 %**
(GPU-bound, launcher resolution scale ~100 %), render distance 9, 91 chunks in the shadow pass (Cinematic).
Problems: sun still too bright / blown; shadows on grass faint at noon in all modes (sharper near sunset);
moon too bright; wants more night fog, real-looking light rays, sharper shadows with the right darkness, more FPS.
The owner will send short feedback (not full FPS tables) from now on.
- Shadows: AMBIENT_GAIN 1.7 → 1.25, DESAT 0.50 → 0.40, bounce 0.25 → 0.12, AO 70 % → 85 %, Pure lift 0.025 → 0.012.
  Grass shadows on by default (Balanced + Cinematic). Cinematic uses the sharp 1-tap filter, distance 64 → 48.
- Sun: sky aureole ×0.55 (`MIE_SKY`), disc ×12 → ×5, glare 0.55/0.18 → 0.22/0.07, bloom only above 0.35 (×0.35),
  sun-ray near-sun boost 1.4 → 0.8 (rays reach farther instead).
- Moon: texture 1.25 → 0.80, halo core 0.30 → 0.10 with a wider soft ring.
- Night mist: `NIGHT_FOG` option, fog density up to ~7× at night.
- Light beams: now in **Balanced** (4 samples) instead of screen-space rays (same cost, works in every direction,
  real tree/wall shadows); samples packed near the camera (t²); stronger at low sun and at night.
- FPS: tonemap is now per-channel ACES fit + sqrt sRGB (~half the ALU, no pow); water reflections use per-vertex
  horizon/zenith colours instead of the full sky model per pixel.
- Docs: SETUP explains that resolution scale (55 %) is the biggest FPS lever (GPU 100 % at 2060×972).

### v0.3.0 — 2026-12-04 — "mobile-first" rewrite (after first phone test)
Owner feedback on v0.2.0 (screenshots on the G99): lighting good; shadows only seen in Cinematic; Cinematic
~10 FPS; Balanced not smooth; shadows too dark; wants more realistic light/rays and a dreamy mood;
**performance vs quality is the top priority**.
- **CPU custom uniforms** replace ~20 per-vertex `exp()` (sun/moon transmittance, sky irradiance, fog colour).
- **Display-direct forward:** tonemap moved into every gbuffers program; colortex0 RGB11F → **RGBA8**.
- **Blur chain removed** (composite1/2 deleted): glow and DOF now use hardware mipmaps in final.
- Composite only does sun rays + light beams; disabled completely in Lite.
- **Sun glare** measured in the final vertex shader (all profiles, even Lite).
- **Grass/flowers no longer cast shadows** by default (`PLANT_SHADOWS` option; on in Cinematic).
- Profiles retuned: Balanced = shadows 1024/32 + rays + glow; Cinematic = 1536/64 + beams + DOF; Lite = no passes.
- **Softer shadows:** AMBIENT_GAIN 1.2 → 1.7, AMBIENT_DESAT 0.35 → 0.50, ground bounce 0.10 → 0.25,
  vanilla AO kept at 70 %, display-space film lift (`GRADE_LIFT` 0.025). Pure saturation 1.10 → 1.06.
- Moon halo drawn in the sky shader; scotopic shift folded into vertex light (torches keep colour).
- Fewer varyings (foliage glow is a scalar; fog pre-multiplied). Water waves 4 → 3 octaves.
- `sunPathRotation` option removed (fixed -30).
- New debug view 5 "Shadows only". Build validation covers extra option combinations.
- Unknown: why v0.2 Balanced showed no shadows on the phone (code path identical to Cinematic). Asked owner to
  check with Debug View 5.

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

- v0.3.0 tested on the phone (see v0.4.0 notes). **v0.4.0 is not yet tested.** Owner sends short feedback + a screenshot.
- Custom uniforms are confirmed working in-game (v0.3.0 loaded on Iris 1.7.2 + LTW).
- The device is GPU-bound at full resolution: always remind about launcher resolution scale.
- Known risks: LTW has incomplete GL 3.2 on GLES 3.0; Iris entity-model glitches reported on some phones
  (MojoLauncher issue #72). Shader has no explicit precision qualifiers (MobileGlues may need them).
- Next ideas after testing: tune VL/bloom strength from screenshots; cheap screen-space water reflections;
  cloud layer; lantern/torch flicker; Nether and End lighting; a second edition.
