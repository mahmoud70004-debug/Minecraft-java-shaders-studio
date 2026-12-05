# Harvex Shaders — Exact Setup for Mojo Launcher (Android)

Reference phone: MediaTek **Helio G99** / **Mali-G57 MC2**. Follow the steps in order. Change one thing at a time.

## 1. Download

Download page (GitHub Pages, always the newest build):
**https://mahmoud70004-debug.github.io/Minecraft-java-shaders-studio/**

Direct file link (works right now, no page needed):
https://github.com/mahmoud70004-debug/Minecraft-java-shaders-studio/raw/arena/656f1b39-minecraft-java-shaders-studio/docs/download/Harvex-Pure-latest-mc1.20.4.zip

Do **not** unzip the file. Put the `.zip` as it is into the `shaderpacks` folder.

## 2. Launcher (Mojo Launcher / MJLauncher)

| Setting | Value | Why |
|---|---|---|
| Version | **Fabric 1.20.4** (Fabric Loader 0.15 or newer) | Iris 1.7.2 is the newest Iris for 1.20.4 |
| Renderer | **LTW** first | Made for shader mods. Needs OpenGL 3.2 for Iris |
| Renderer (if LTW fails) | **Zink (legacy)** via the Mali plugin | Second choice for Mali GPUs |
| Renderer — do NOT use | **Holy GL4ES** | Old OpenGL 2-class layer. Iris shader packs fail or show black / white screens |
| Memory (RAM) | **2048 MB** on a 6 GB phone, **3072 MB** on an 8 GB phone | Too much makes Android kill the game |
| Other renderer / driver options | Leave default | Fewer variables while testing |

Use **one** renderer per test. If you switch renderer, restart the launcher.

## 3. Mods folder — exactly these

Required:
- **Fabric API** (for 1.20.4)
- **Sodium 0.5.8**
- **Iris 1.7.2**

Optional (CPU savers, add one at a time and test): FerriteCore, ModernFix, ImmediatelyFast, EntityCulling, Lithium.

Do **NOT** install: OptiFine / OptiFabric, Embeddium, Rubidium, Oculus, any other renderer mod, any other shader
mod, Distant Horizons, Bobby. They conflict with Sodium + Iris.

## 4. In-game video settings

| Setting | Value |
|---|---|
| Render distance | **6–8** (not more with shaders) |
| Simulation distance | **5** |
| Graphics | Fancy (needed for leaves to cast dappled shadows) |
| Smooth lighting | On |
| Clouds | Off (Harvex removes vanilla clouds anyway — clear sky) |
| Particles | Decreased |
| Entity shadows | Off |
| Max framerate | Unlimited |
| VSync | Off |
| Biome blend | 1 or 3 |

Sodium options → Performance: leave defaults.

## 5. Shader settings

Video Settings → Shader Packs → **Harvex Pure** → Shader Pack Settings → **Profile**:

| Profile | Use it when | What is on |
|---|---|---|
| **Lite** | You need max FPS | God rays (10), leaf glow, sun glare, stars, night mist. No shadows |
| **Balanced** | Default for the G99 | Shadows (1024, 32 blocks, grass included), god rays (14), light beams (5), glow |
| **Cinematic** | Strong phones / screenshots | Shadows 2048 / 64 blocks, god rays (20), light beams (8), glow |

Focus Blur (depth of field) is off in every profile. You can turn it on in *Camera*; it is gentle now.

If Balanced is too slow: lower **Light Beam Quality** to 3, then **God Ray Quality** to 10, then **Shadow Distance** to 24,
then turn **Light Beams** off.

## 6. If something goes wrong

| Problem | Fix |
|---|---|
| Pack does not load at all (error message) | Send `logs/latest.log` — v0.3 uses custom uniforms; the log shows the exact line |
| Black / white screen or "shader failed" | Make sure the renderer is **LTW** (not Holy GL4ES). Then try Zink. Send `logs/latest.log` |
| Game crashes at start | Lower RAM by 512 MB. Remove optional mods |
| Shadows missing after loading the pack | Keep **Shadows → Safe Shadows** ON (default since v0.6). If it still happens, tell us which renderer you use |
| Strange entity models | Known Iris issue on some phones. Try the other renderer and report it |
| Very low FPS after some minutes | Phone is hot (thermal throttling). Test with a cool phone, not on charger |
