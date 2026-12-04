# Harvex Shaders — Engine Architecture (v0.3 "mobile-first")

> One engine is shared by every edition. An edition (Pure, and later others) only changes the **look**:
> its `edition.glsl`, optionally its `shaders.properties`, and sometimes one special effect.
> Performance rules are the same for every edition.

## 1. Real limits of the reference device

| Part | Value | What it means for the design |
|---|---|---|
| CPU | Helio G99 (2×A76 + 6×A55) | Java + GL translation (LTW) + draw calls. The shadow pass doubles terrain draw calls |
| GPU | Mali-G57 **MC2** (2 cores, tile-based) | Very little ALU and bandwidth. Every full-screen pass and every render-target switch costs |
| Memory model | Mali stores vertex varyings in main memory | Fewer/smaller varyings and less vertex math matter a lot (terrain has hundreds of thousands of vertices) |
| API | OpenGL 3.2 translated to GLES 3.x (LTW / Zink) | No compute, SSBO, image load/store, `textureGather`. `#version 120` only |
| Mod versions | Iris 1.7.2 + Sodium 0.5.8 on 1.20.4 | Newest Iris for this game version |

## 2. Performance rules (required for all new code)

1. **Per-frame maths on the CPU.** Anything that depends only on time of day / weather (sun & moon
   transmittance, sky irradiance, horizon light) is a **custom uniform** in `shaders.properties`
   (`hxDirect`, `hxAmbSun`, `hxAmbMoon`, `hxSkySun`, `hxSkyMoon`, `hxSky`, `hxDay`). Shaders never evaluate
   per-frame `exp()`. (v0.2 evaluated ~20 `exp()` per vertex for every terrain vertex.)
2. **Display-direct forward rendering.** Every gbuffers program lights, fogs and **tonemaps** its pixels and
   writes final 8-bit colour into `colortex0` (RGBA8). No HDR buffer, no tonemap pass.
3. **Fold everything linear into the vertex.** Exposure, white balance, moonlight colour shift and the
   `(1 - fog)` factor are multiplied into the vertex light colours. The fragment shader is:
   1 texture fetch + 1 shadow tap + lighting (~10 ALU) + tonemap (~18 ALU + 3 sqrt).
4. **No `discard` in solid terrain** (`gbuffers_terrain_solid`) — keeps early-Z.
5. **Shadows:** one distorted shadow map with hardware PCF. Transform + normal-offset bias in the vertex
   shader. `shadowDistanceRenderMul = 1`. No entities (player only). **Grass, flowers and crops are removed
   from the shadow pass** (degenerate vertices) when *Grass Shadows* is off (on by default since v0.4).
6. **One tiny pass for everything soft (v0.5).** `composite` runs at **1/16 of the pixels** (`scale.composite=0.25`)
   and writes god rays (radial march over the sky mask) + light beams (shadow-map march) to `colortex1` and an
   8-tap blurred glow seed to `colortex2`. 20 god-ray taps at 1/16 cost about 1.25 full-resolution taps.
7. **No blur passes, no mipmaps.** `final` blurs the 1/16 seed with a 9-tap tent (glow + gentle DOF).
   The v0.4 mipmap glow/DOF was too blurry and is gone.
7b. **Eye adaptation on the CPU (v0.5).** Exposure and night amount are custom uniforms
   (`hxExposure`, `hxNight`), so no vertex runs `pow`/`log` any more. No vanilla clouds (`clouds=off`).
8. **Sun glare without a pass.** The final *vertex* shader (4 vertices) samples depth 9 times around the sun
   to measure how visible it is; the fragment shader only adds a radial glow.
9. **Every heavy feature has a switch** that removes it completely (`program.X.enabled`).

## 3. Pass order

```
LITE        gbuffers (lit+tonemapped) -> composite @1/16 (god rays 10) -> final (rays, glare, vignette)
BALANCED    shadow 1024², 32 blocks -> gbuffers -> composite @1/16 (god rays 14, beams 5, glow seed) -> final
CINEMATIC   shadow 2048², 64 blocks -> gbuffers -> composite @1/16 (god rays 20, beams 8, glow seed) -> final
```

## 4. How the reference looks are made (cheap tricks)

| Look in the references | Trick | Cost |
|---|---|---|
| Glowing back-lit grass and leaves | Foliage translucency: forward lobe `dot(view, light)^4` per vertex, stored as one scalar relative to the direct light, filtered twice by the leaf colour, shadow-masked | ~4 ALU / pixel |
| Clear shadows with controlled darkness | Sky ambient AMBIENT_GAIN 1.15, warm ground bounce 12 % of sun, 85 % of vanilla AO, filmic S-curve + contrast 1.08, black lift 0.5 %, hardware PCF only (sharp) | free |
| God rays from the sun / moon | Radial march towards the light over the sky mask, weighted by distance to the light and decay (GPU Gems 3 style), jittered | 1/16 × 10–20 taps |
| Sun beams between trees | Light beams: shadow-map march at 1/16 resolution, samples packed near the camera (t²), stronger at low sun and at night | 1/16 × 3–8 taps |
| Halo around the sun | Vertex-measured sun glare (all profiles) | free |
| Soft glow | 8-tap seed at 1/16 + 9-tap tent in final, highlights only | ~free |
| Starry night | Procedural star field on a rotating sphere (hash per cell, twinkle, colour), night only | ~10 ALU on sky pixels |
| Dappled light under trees and glass roofs | Leaves alpha-tested in the shadow pass; glass not in the shadow pass | free |
| Deep blue night, glowing moon | Blue moonlight, scotopic shift folded into vertex lights (torches keep colour), soft procedural moon halo, blue ground-hugging night mist, bluer NIGHT_COLOR | free |
| Cinematic sun (not a white blob) | Sky aureole at 55 % (MIE_SKY), sun disc ×5, small glare, bloom only above a threshold | free |

## 5. Files

| File | Role |
|---|---|
| `shaders.properties` | Pipeline switches, profiles, menu, **CPU custom uniforms (sky maths)** |
| `lib/settings.glsl` | All user options |
| `lib/atmosphere.glsl` | Sky model + uniform declarations. **Keep in sync** with `shaders.properties` and `tools/preview/atmosphere_preview.py` |
| `lib/lighting.glsl` | `frameSetup()`: light colours, exposure, night shift (vertex only) |
| `lib/fog.glsl` | Air haze and water/lava/snow fog, returns pre-multiplied fog |
| `lib/tonemap.glsl` | `display()`: ACES fit → saturation → sRGB → S-curve → contrast → lift |
| `lib/shadows.glsl` | Distortion, bias, PCF |
| `lib/edition.glsl` | Look parameters. Editions override this file |
| `programs/forward.glsl` | Terrain, entities, hand, water |
| `programs/sky.glsl` | Sky, sun disc, moon halo, vanilla + procedural stars |
| `programs/gather.glsl` | 1/16-resolution god rays + light beams + glow seed |
| `programs/final.glsl` | Glow, gentle DOF, god rays, beams, glare, vignette, dither |
| `programs/shadow.glsl` | Shadow pass (grass removal, waving) |
| `block.properties` | Block ids |

## 6. Adding a new edition

```
src/editions/<id>/edition.json
src/editions/<id>/shaders/lib/edition.glsl       <- colour grade and identity
src/editions/<id>/shaders/shaders.properties     <- (optional) different profiles
```

## 7. Known and deferred

- `sunPathRotation` is fixed at -30° (the CPU uniforms use cos 30°).
- Nether and End use the overworld lighting for now.
- No screen-space reflections (water reflects the analytic sky only).
- No PBR and no Distant Horizons until a stable version.
