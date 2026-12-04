# Harvex Shaders — Engine Architecture

> One engine is shared by every edition. An edition (Pure, and later others) only changes the **look**:
> its `edition.glsl`, optionally its `shaders.properties`, and sometimes one special effect.
> Performance rules are the same for every edition.

## 1. Real limits of the reference device

| Part | Value | What it means for the design |
|---|---|---|
| CPU | Helio G99 (2×A76 + 6×A55) | The CPU is the bottleneck: Java + the GL translation layer + draw calls |
| GPU | Mali-G57 MC2 (Valhall, tile-based) | Memory bandwidth costs more than math. Every full-screen pass is expensive |
| API | OpenGL 3.2 translated to GLES 3.x (LTW / Zink) | No compute shaders, SSBOs, image load/store or `textureGather` |
| Mod versions | Iris 1.7.2 + Sodium 0.5.8 on 1.20.4 | Newest Iris available for this game version |

## 2. Performance rules (required for all new code)

1. **Forward only.** No G-buffer and no deferred pass. Each pixel is shaded once and written once into one
   `R11F_G11F_B10F` target (4 bytes).
2. **Vertex-hoisted lighting.** Sun, sky, torch and fog colours are computed per vertex. Block faces are flat
   and one block wide, so the result looks the same as per-pixel. The terrain fragment shader is one texture
   read + one shadow read.
3. **No `discard` in solid terrain.** `gbuffers_terrain_solid` keeps early-Z, which is very important on mobile GPUs.
4. **Shadows.** One distorted shadow map with hardware PCF (one read = free 2×2 filter). Shadow-space transform
   and normal-offset bias are done in the vertex shader. `shadowDistanceRenderMul = 1` draws only chunks inside
   the shadow distance. No entities in the shadow pass (player only). Leaves are alpha-tested in the shadow pass,
   which gives dappled sunlight under trees for free.
5. **One low-resolution "gather" pass** (`scale.composite=0.5`, 1/4 of the pixels) does three jobs at once:
   screen-space sun rays, shadow-mapped volumetric light, and the first bloom downsample.
6. **Blur pyramid at 1/16 and 1/64 pixels.** Two tiny passes give a wide, soft glow. Depth of field reuses
   the same blur levels — no extra pass.
7. **Auto-exposure without a pass.** Computed in the final vertex shader (4 vertices) from `eyeBrightnessSmooth`
   and the analytic sky model. The focus distance for DOF comes from `centerDepthSmooth` the same way.
8. **Analytic sky.** Rayleigh + Mie + ozone in closed form, drawn on the vanilla sky geometry. No ray marching, no LUT.
9. **Every heavy feature has a switch** that removes it completely (`program.X.enabled`), not just a quality slider.

## 3. Pass order (BALANCED profile)

```
shadow      depth only, 1024², 48 blocks, terrain + player          (removed in LITE)
gbuffers_*  forward: sky -> terrain -> entities -> water/glass -> clouds/weather
composite   @ 1/4 pixels: sun rays (R) + volumetric light (G) + bloom seed (colortex2)
composite1  @ 1/16 pixels: blur level 2 (colortex3)
composite2  @ 1/64 pixels: blur level 3 (colortex4)
final       DOF, bloom, light colours, exposure, moonlight shift, ACES, grade, vignette, dither
```

Full-screen equivalent work: about **1.33 passes** (0.25 + 0.0625 + 0.016 + final).

## 4. How the reference looks are made (cheap tricks)

| Look in the references | Trick | Cost |
|---|---|---|
| Glowing back-lit grass and leaves | Foliage translucency: forward-scatter lobe `dot(view, light)^4`, computed per vertex, filtered twice by the leaf colour, masked by the shadow map | ~3 ALU per pixel |
| Sun beams between bamboo / trees | Volumetric light: 5 shadow-map taps per pixel at 1/4 resolution, linear march in shadow space (affine, so only 2 matrix multiplies) | ~1/4 × 5 taps |
| Bright halo around the sun | Screen-space sun rays on depth only | ~1/4 × 6 taps |
| Soft glow on bright areas | 3-level blur pyramid | ~0.08 pass |
| Warm, sunny shadows | Warm ground bounce added to ambient (`direct × sky² × 0.1`) | per vertex |
| Dappled light under trees and glass roofs | Leaves alpha-tested in the shadow pass; glass not in shadow pass | free |
| Deep blue night, glowing moon | Brighter blue moonlight, scotopic colour shift in final (dark pixels only, torches keep colour), moon drawn bright enough to bloom | free |
| Background softness | DOF from the blur pyramid, auto-focus (CINEMATIC only) | ~free |

## 5. Files

| File | Role |
|---|---|
| `lib/settings.glsl` | All user options (Iris reads them to build the settings menu) |
| `lib/atmosphere.glsl` | Sky and natural light model. **Keep in sync** with `tools/preview/atmosphere_preview.py` |
| `lib/lighting.glsl` | Per-frame sun/moon/sky colours, torch curve |
| `lib/shadows.glsl` | Distortion, bias, PCF |
| `lib/fog.glsl` | Air haze, water/lava/snow fog |
| `lib/edition.glsl` | Look parameters (grade, sun tint, night colour). Editions override this file |
| `programs/forward.glsl` | Terrain, entities, hand, water (selected by defines) |
| `programs/sky.glsl` | Sky, sun disc, stars |
| `programs/gather.glsl` | Low-resolution sun rays + volumetric light + bloom seed |
| `programs/blur.glsl` | One blur pyramid level |
| `programs/final.glsl` | Final image |
| `block.properties` | Block ids (plants, leaves, water, light sources) |

## 6. Adding a new edition

```
src/editions/<id>/edition.json
src/editions/<id>/shaders/lib/edition.glsl       <- colour grade and identity
src/editions/<id>/shaders/shaders.properties     <- (optional) different profiles
```

Any overlay file replaces the core file with the same path. `python3 tools/build.py` builds all editions.

## 7. Known and deferred

- Nether and End use the overworld lighting for now.
- No screen-space reflections yet (water reflects the analytic sky only).
- No PBR and no Distant Horizons until a stable version.
