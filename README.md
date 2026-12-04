# OptiShade

**Cinematic lighting at mobile-class cost.** A family of Minecraft Java shader packs by **Pottsfield Studio** —
each edition has its own visual identity, all of them share one ultra-light rendering engine.

| Edition | Status | Look |
|---|---|---|
| **OptiShade Pure** | v0.1.0 — first test build | Physically-motivated sun, sky and atmosphere |

**Target:** Minecraft **1.20.4** · Fabric · **Iris 1.7.2** + **Sodium 0.5.8**
**Reference device:** MediaTek Helio G99 (Mali-G57 MC2) via Mojo Launcher on Android.

## Repository layout

```
src/core/shaders/        shared engine: libs, programs, shaders.properties, block ids, lang
src/editions/<id>/       edition.json + shaders/ overlay (only what differs per edition)
tools/build.py           assembles, validates (glslang, every profile) and zips packs → dist/
tools/preview/           offline NumPy preview of the sky/lighting model (no GPU needed)
docs/                    architecture, performance rules, mobile testing protocol (Arabic)
```

## Build

```bash
python3 tools/build.py              # → dist/OptiShade-Pure-v0.1.0-mc1.20.4.zip
python3 tools/build.py --validate   # + compile-check every program (needs glslang-tools)
```

Copy the zip into `.minecraft/shaderpacks/` and select it in *Video Settings → Shader Packs*.

## Docs

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — engine design and performance budget
- [docs/TESTING.md](docs/TESTING.md) — phone setup (Mojo Launcher) and test report template

---
Copyright © 2026 Pottsfield Studio. All rights reserved. See [LICENSE](LICENSE).
Not affiliated with Mojang, Microsoft, OptiFine, Iris or Sodium.
