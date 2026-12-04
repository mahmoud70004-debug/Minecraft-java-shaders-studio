# Harvex Shaders — Phone Test Protocol

> Development happens away from the phone; testing happens on your phone. To make every cycle useful we need
> **the same scene and the same settings** every time. First do everything in [SETUP.md](SETUP.md).

## 1. Fixed test scene

1. Create a new world: **Seed = `harvex`**, type Default, **Cheats ON**.
2. Run:
   ```
   /gamerule doDaylightCycle false
   /weather clear
   /tp @s 0 ~ 0
   ```
3. For each case, face the sun and take a screenshot with F3 open (so FPS is visible):

| # | Command | Case | Compare with |
|---|---|---|---|
| A | `/time set 6000` | Noon | — |
| B | `/time set 12000` | Sunset (most important for rays and sky) | `references/day-bamboo-forest.jpg` |
| C | `/time set 18000` | Night | `references/night-ruins.jpg` |
| D | `/time set 6000` + look at water | Water | — |
| E | `/time set 11500` inside a forest, facing the sun | Leaf glow + light beams | `references/day-cherry-grove.jpg` |
| F | Room with a glass roof at `/time set 4000` | Dappled light | `references/day-greenhouse.jpg` |

## 2. Measuring FPS

Read FPS after standing still for **15 seconds**, in case A:

| Setting | FPS |
|---|---|
| Shaders OFF | |
| Harvex — Lite | |
| Harvex — Balanced | |
| Harvex — Cinematic | |

> Phones slow down when hot. Measure with a cool phone, not on the charger.

## 3. If the shader fails or colours look wrong

- Send `logs/latest.log` from the launcher's `.minecraft` folder. Shader compile errors are written there.
- Use **Debug View** in the shader settings:
  - **Sun rays** — the sun ray mask only
  - **Light only** — lighting and shadows without textures
  - **Light beams** — the volumetric light mask only
  - **Glow** — the bloom image only
  - **Shadows only** — white = sun, black = shadow. Use this to check that shadows work in Balanced

## 4. Report template (copy and send)

```
Build: Harvex Pure v0.3.0
Renderer: LTW / Zink
Resolution scale: __%   Render distance: __
FPS — OFF: __ | Lite: __ | Balanced: __ | Cinematic: __
Shadows visible in Balanced? yes/no (Debug View = Shadows only)
Works? yes/no  — if no: (attach latest.log)
Visual problems: (with screenshots A–F)
Look compared to the references:
```
