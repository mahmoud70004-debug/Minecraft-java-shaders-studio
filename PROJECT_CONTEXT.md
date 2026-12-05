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
| Downloads | Direct raw link to `docs/download/Harvex-Pure-latest-mc1.20.4.zip` (Pages not important) |
| Resolution | **Never recommend lowering the launcher resolution scale.** The owner rejects it (ruins image quality). Only code optimizations |
| Feedback | Owner sends short summaries only — no full FPS tables, few screenshots |
| Sky | No vanilla clouds: sun + stars by day feel, moon + stars + mist at night |
| Visual target | The 4 images in `docs/references/` (3 day, 1 night) |

## 3. Visual targets (docs/references/)

| Image | Key look |
|---|---|
| `day-cherry-grove.jpg` | Low golden sun, warm haze, back-lit glowing grass/leaves, pink-orange glow |
| `day-bamboo-forest.jpg` | Strong volumetric sun beams between trunks, saturated green, soft bloom |
| `day-greenhouse.jpg` | Dappled sunlight patches through glass roof and leaves, bright warm interior |
| `night-ruins.jpg` | Deep saturated blue night, many bright stars, glowing moon with halo, lantern accents |

How each look is produced cheaply: see `docs/ARCHITECTURE.md` §4.

## 4. Engine summary (v0.6)

- **Display-direct forward:** every gbuffers program lights + fogs + tonemaps once and writes 8-bit colour
  (`colortex0` RGBA8). Exposure, white balance, night shift and (1 - fog) are folded into vertex light colours.
- **CPU sky maths:** custom uniforms in `shaders.properties` (`hxDirect`, `hxAmbSun`, `hxAmbMoon`, `hxSkySun`,
  `hxSkyMoon`, `hxSky`, `hxDay`, and since v0.5 **`hxExposure`, `hxNight`** = eye adaptation) computed from
  `sunAngle`, `rainStrength`, `eyeBrightnessSmooth`. Must stay in sync with
  `lib/atmosphere.glsl`. `sunPathRotation` is fixed at -30 (expressions use cos 30° = 0.8660254).
- Analytic sky (Rayleigh + Mie + ozone); per pixel only in the sky and water reflections, with uniform
  branches that skip the moon by day / the sun by night.
- Shadow pass: depth only, terrain + player, leaves alpha-tested (dappled light); grass/flowers/crops removed
  unless `PLANT_SHADOWS`.
- `composite` (**1/16 px**, `scale.composite=0.25`): god rays (colortex1.r, radial march over the sky mask),
  light beams (colortex1.g, shadow-map march), glow seed (colortex2, 8 taps). No mipmaps.
- `composite1` (**1/16 px**, v0.6): de-noises rays/beams, blurs the glow seed, writes ONE pre-coloured screen layer
  (colortex3) + blurred scene for DOF (colortex4).
- `final`: 2 texture reads (scene + layer), vertex-measured sun glare, vignette, dither.
- Shadows: `SHADOW_COMPAT` (default) = sampler2D + manual compare, `shadowtex0Nearest`, no hardware compare.
- Vanilla clouds off (`clouds=off` + discarding `gbuffers_clouds`). Procedural twinkling stars in `sky.glsl`.
- Three profiles:

| Profile | Shadows | Grass shadows | God rays | Light beams | Glow | DOF | Shadow map / dist |
|---|---|---|---|---|---|---|---|
| LITE | off | off | on (10) | off | off | off | — |
| BALANCED (default) | on | on | on (14) | on (5) | on | off | 1024 / 32 |
| CINEMATIC | on | on | on (20) | on (8) | on | off | 2048 / 64 |

Shadow map sizes must be powers of two (1536 lost all shadows on the phone in v0.4).

- Block ids (`block.properties`): 10001 small plants · 10002 leaves/vines · 10003/10004 tall plant lower/upper ·
  10010 water · 10020 light emitters (masked glow) · 10021 lava.
- Edition look in `src/editions/<id>/shaders/lib/edition.glsl`
  (`GRADE_CONTRAST`, `GRADE_SCURVE`, `GRADE_SATURATION`, `GRADE_LIFT`, `GRADE_TINT`, `SUN_TINT`, `NIGHT_COLOR`).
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

### v0.6.0 — 2026-12-05 — reliable shadows, blue horizon, BSL-style atmosphere, lighter final pass
Owner feedback on v0.5.0 (one Balanced screenshot with F3, 14 FPS in that shot): shadows came back in Cinematic,
but the real bug is that **shadows are sometimes missing right after the pack loads (any profile)** and come back
after changing settings a few times. FPS about the same, game not smooth. Biggest wish: **atmosphere** — compared
with BSL / Bliss / Complementary it looks flat; **the horizon is very white**, not cinematic.
- **Shadows:** new `SHADOW_COMPAT` option (default ON): `shadowHardwareFiltering=false`, `shadowtex0/1Nearest=true`,
  depth read with `sampler2D` + compare in the shader (`shadowTap()` in lib/shadows.glsl, used by terrain and
  light beams). Suspected cause: the comparison-sampler state on Mali + LTW (GLES depth textures are not filterable
  without compare mode). Not confirmed on the device yet.
- **Performance:** new `composite1` at 1/16 resolution packs rays + beams + glow into one layer; `final` went from
  ~12 texture reads per pixel to 2. Fog colour per vertex skips the sun/moon half that is below the horizon.
- **Atmosphere:** sky view airmass capped (`VIEW_AIR` 0.12 → horizon airmass 8 instead of 38) = blue/cyan horizon
  instead of white; `SKY_SATURATION` 1.35 on sky, fog and water-reflection colours; `EXT_HORIZON` matched to the sky
  (0.4302, 0.6595, 0.9078); aureole `MIE_SKY` 0.55 → 0.35, `MIE_G` 0.80 → 0.86 (smaller, less white).
  Shade: `AMBIENT_GAIN` 1.15 → 1.35, `AMBIENT_DESAT` 0.40 → 0.15 (blue shade vs warm sun). hxLumA updated.
  Grade: saturation 1.06 → 1.12, S-curve 0.30 → 0.25, contrast 1.08 → 1.06 (v0.5 crushed the shade to black-green).
  God rays warmer at low sun.
- New `tools/preview/scene_preview.py` (sky + fogged ground + lit/shadowed grass, 4 times of day, 2 view directions).
- Validation: new `HW_SHADOWS` test (hardware path + 4-tap filter). 12 configs × 40 programs pass.

### v0.5.0 — 2026-12-05 — real god rays, starry blue nights, clear sky, more contrast
Owner feedback on v0.4.0: Balanced stable at 19-20 FPS, shadows better, night lighting better.
Problems: Cinematic blurs everything you don't look at (DOF) and **shadows disappeared in Cinematic**;
wants **real god rays** like the references (core of the shader, high artistic quality); cinematic blue night fog;
night too flat — more blue, more fog, **more stars**; **remove vanilla clouds** (clear sky); contrast too low —
wants realistic, comfortable, cinematic contrast (not cartoon); more FPS through code ideas.
Correction: the v0.4 reply said F3 showed "GPU 100 %" — that was **RAM allocated 100 %**; F3 has no GPU line.
The owner **rejects lowering the resolution scale**; that advice was removed from all docs.
- **God rays:** new 1/16-pixel composite. Radial march towards the sun/moon over the depth sky mask,
  distance-to-light weighting + decay, jittered (10/14/20 samples). On in every profile, including Lite.
  Moon rays at night (weaker). Light beams (shadow march) moved to the same 1/16 pass.
- **Glow/DOF:** hardware-mipmap glow and DOF removed (too blurry). 8-tap glow seed at 1/16 + 9-tap tent in final.
  DOF off in all profiles; when switched on it is gentle (focus capped, small blend).
- **Cinematic shadows:** map 1536 → **2048** (power of two), distance 64. Option lists 512/1024/2048, 24/32/64/96.
- **Eye adaptation on the CPU** (`hxExposure`, `hxNight` custom uniforms): no pow/log per vertex any more.
  Exposure key 0.55 → 0.52.
- **Night:** NIGHT_COLOR (0.55,0.75,1.30) → (0.40,0.64,1.50), night shift ×0.75 → ×0.90, moonlight ×1.5
  (`MOON_DIRECT_GAIN`), moon sky fill ×0.7 (`MOON_AMB_GAIN`) = more contrast; ground-hugging blue night mist;
  **procedural star field** (hash per cell on a sphere that turns with the sky, twinkle, warm/cool colours).
- **Clouds:** `clouds=off` + `gbuffers_clouds` discards (safety net).
- **Contrast:** filmic S-curve (`GRADE_SCURVE` 0.30), Pure contrast 1.03 → 1.08 (pivot 0.45), lift 0.012 → 0.005,
  AMBIENT_GAIN 1.25 → 1.15, new user option **Contrast**. Golden-hour haze up to 2.6× at low sun.
- Validation: added the `FULL_DOF` test (all features + max samples). 11 configs pass.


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
- Docs: SETUP recommended a lower resolution scale (removed in v0.5 — the owner rejects it; the "GPU 100 %" was RAM).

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

- v0.5.0 tested (see v0.6.0 notes). **v0.6.0 is not yet tested.** Owner sends short feedback.
- Open question: FPS with shaders OFF on the same spot (tells how much of the frame is Iris + LTW itself).
- Custom uniforms are confirmed working in-game (v0.3.0 loaded on Iris 1.7.2 + LTW).
- Do NOT suggest the launcher resolution scale. FPS gains must come from the code.
- Known risks: LTW has incomplete GL 3.2 on GLES 3.0; Iris entity-model glitches reported on some phones
  (MojoLauncher issue #72). Shader has no explicit precision qualifiers (MobileGlues may need them).
- Next ideas after testing: tune VL/bloom strength from screenshots; cheap screen-space water reflections;
  lantern/torch flicker; Nether and End lighting; a second edition.
