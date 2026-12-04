# Harvex Shaders

**Cinematic light. Phone-class cost.** A family of Minecraft Java shader packs by **Pottsfield Studio**.
Each edition has its own look; all editions share one ultra-light rendering engine.

### ⬇ Download: https://mahmoud70004-debug.github.io/Minecraft-java-shaders-studio/
Direct file: [Harvex-Pure-latest-mc1.20.4.zip](https://github.com/mahmoud70004-debug/Minecraft-java-shaders-studio/raw/arena/656f1b39-minecraft-java-shaders-studio/docs/download/Harvex-Pure-latest-mc1.20.4.zip)

| Edition | Status | Look |
|---|---|---|
| **Harvex Pure** | v0.3.0 — test build | Golden realism: warm sun, glowing leaves, soft shadows, deep blue moonlit nights |

**Target:** Minecraft **1.20.4** · Fabric · **Iris 1.7.2** + **Sodium 0.5.8**
**Reference device:** MediaTek Helio G99 (Mali-G57 MC2), Mojo Launcher on Android, renderer LTW.

## Repository layout

```
src/core/shaders/        shared engine: libs, programs, shaders.properties, block ids, lang
src/editions/<id>/       edition.json + shaders/ overlay (only what differs per edition)
tools/build.py           assembles, validates (glslang, every profile), zips, publishes to docs/download/
tools/preview/           offline NumPy preview of the sky/lighting model (no GPU needed)
docs/                    GitHub Pages site (index.html + download/) and all documentation
docs/references/         the visual target images
PROJECT_CONTEXT.md       full project context + change log (read this first in a new session)
```

## Build

```bash
python3 tools/build.py                       # -> dist/Harvex-Pure-v0.3.0-mc1.20.4.zip
python3 tools/build.py --validate            # + compile-check every program (needs glslang-tools)
python3 tools/build.py --validate --publish  # + copy to docs/download/ and rebuild the download page
```

## Docs

- [docs/SETUP.md](docs/SETUP.md) — exact Mojo Launcher, renderer, mods and video settings
- [docs/TESTING.md](docs/TESTING.md) — fixed test scenes and report template
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — engine design and performance rules
- [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md) — everything needed to continue the project

---
Copyright © 2026 Pottsfield Studio. All rights reserved. See [LICENSE](LICENSE).
Not affiliated with Mojang, Microsoft, OptiFine, Iris or Sodium.
