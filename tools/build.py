#!/usr/bin/env python3
"""
OptiShade build tool — (c) 2026 Pottsfield Studio. All rights reserved.

Assembles shader packs from the shared core + an edition overlay, validates every
program with glslang under every profile, and writes installable zips to dist/.

    python tools/build.py                    # build all editions
    python tools/build.py pure               # build one edition
    python tools/build.py --validate         # build + compile-check (needs glslangValidator / glslang)
    python tools/build.py --validate --glslang /path/to/glslang

Layout:
    src/core/shaders/        shared engine (libs, programs, properties, lang)
    src/editions/<id>/       edition.json + shaders/ overlay (files here replace core files)
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CORE = ROOT / "src" / "core" / "shaders"
EDITIONS = ROOT / "src" / "editions"
DIST = ROOT / "dist"
LICENSE = ROOT / "LICENSE"

# Macros Iris injects (values for 1.20.4 / Iris 1.7.x) — only needed for offline validation.
IRIS_MACROS = {
    "MC_VERSION": "12004",
    "MC_GL_VERSION": "320",
    "MC_GLSL_VERSION": "150",
    "IS_IRIS": "",
    "MC_RENDER_STAGE_NONE": "0",
    "MC_RENDER_STAGE_SKY": "1",
    "MC_RENDER_STAGE_SUNSET": "2",
    "MC_RENDER_STAGE_CUSTOM_SKY": "3",
    "MC_RENDER_STAGE_SUN": "4",
    "MC_RENDER_STAGE_MOON": "5",
    "MC_RENDER_STAGE_STARS": "6",
    "MC_RENDER_STAGE_VOID": "7",
}

INCLUDE_RE = re.compile(r'^\s*#include\s+"([^"]+)"', re.M)


def log(msg):
    print(msg, flush=True)


# --------------------------------------------------------------------------- assembly
def assemble(edition: str, out_dir: Path) -> dict:
    meta = json.loads((EDITIONS / edition / "edition.json").read_text(encoding="utf-8"))
    shaders = out_dir / "shaders"
    shutil.copytree(CORE, shaders)
    overlay = EDITIONS / edition / "shaders"
    if overlay.is_dir():
        shutil.copytree(overlay, shaders, dirs_exist_ok=True)
    if LICENSE.exists():
        shutil.copy(LICENSE, out_dir / "LICENSE.txt")
    (out_dir / "README.txt").write_text(
        f"{meta['name']} v{meta['version']}\n"
        f"Minecraft {meta['minecraft']} — {meta['loader']}\n"
        f"{meta['description']}\n\n"
        "Copyright (c) 2026 Pottsfield Studio. All rights reserved.\n"
        "Redistribution, modification or re-upload of this pack is not permitted.\n",
        encoding="utf-8",
    )
    return meta


def zip_dir(src: Path, zip_path: Path):
    zip_path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for f in sorted(src.rglob("*")):
            if f.is_file():
                info = zipfile.ZipInfo(str(f.relative_to(src)).replace(os.sep, "/"), date_time=(2026, 1, 1, 0, 0, 0))
                info.compress_type = zipfile.ZIP_DEFLATED
                z.writestr(info, f.read_bytes())


# --------------------------------------------------------------------------- profiles
def parse_profiles(props: str) -> dict:
    profiles = {}
    for line in props.splitlines():
        m = re.match(r"^\s*profile\.(\w+)\s*=\s*(.*)$", line)
        if m:
            profiles[m.group(1)] = m.group(2).split()
    return profiles


def apply_profile(settings: str, tokens) -> str:
    """Mimic Iris: toggle #define switches and change option values in settings.glsl."""
    for tok in tokens:
        if tok.startswith("!"):
            name = tok[1:]
            settings = re.sub(rf"^(\s*)#define\s+{name}\b(?!\s+[\d.\-])", rf"\1//#define {name}", settings, flags=re.M)
        elif "=" in tok:
            name, val = tok.split("=", 1)
            settings = re.sub(rf"^(\s*#define\s+{name}\s+)\S+", rf"\g<1>{val}", settings, flags=re.M)
            settings = re.sub(rf"^(\s*const\s+\w+\s+{name}\s*=\s*)[^;]+;", rf"\g<1>{val};", settings, flags=re.M)
        else:
            settings = re.sub(rf"^(\s*)//\s*#define\s+{tok}\b", rf"\1#define {tok}", settings, flags=re.M)
    return settings


# --------------------------------------------------------------------------- validation
def expand_includes(path: Path, shaders_root: Path, seen=None) -> str:
    text = path.read_text(encoding="utf-8")

    def repl(m):
        inc = m.group(1)
        target = shaders_root / inc.lstrip("/") if inc.startswith("/") else path.parent / inc
        if not target.exists():
            raise FileNotFoundError(f"{path.name}: include not found: {inc}")
        return expand_includes(target, shaders_root)

    return INCLUDE_RE.sub(repl, text)


def inject_macros(src: str) -> str:
    lines = src.split("\n")
    defs = [f"#define {k} {v}".rstrip() for k, v in IRIS_MACROS.items()]
    for i, l in enumerate(lines):
        if l.strip().startswith("#version"):
            return "\n".join(lines[: i + 1] + defs + lines[i + 1:])
    return "\n".join(defs + lines)


def find_glslang(explicit):
    cands = [explicit] if explicit else []
    cands += [os.environ.get("GLSLANG"), shutil.which("glslangValidator"), shutil.which("glslang")]
    for c in cands:
        if c and Path(c).exists():
            return c
    return None


def validate(stage_dir: Path, glslang: str) -> int:
    shaders = stage_dir / "shaders"
    props = (shaders / "shaders.properties").read_text(encoding="utf-8")
    profiles = parse_profiles(props) or {"DEFAULT": []}
    base_settings = (shaders / "lib" / "settings.glsl").read_text(encoding="utf-8")
    programs = sorted([p for p in shaders.glob("*.vsh")] + [p for p in shaders.glob("*.fsh")])
    errors = 0
    for pname, tokens in profiles.items():
        (shaders / "lib" / "settings.glsl").write_text(apply_profile(base_settings, tokens), encoding="utf-8")
        for prog in programs:
            src = inject_macros(expand_includes(prog, shaders))
            stage = "vert" if prog.suffix == ".vsh" else "frag"
            with tempfile.NamedTemporaryFile("w", suffix=f".{stage}", delete=False) as tf:
                tf.write(src)
                tmp = tf.name
            r = subprocess.run([glslang, tmp], capture_output=True, text=True)
            os.unlink(tmp)
            if r.returncode != 0:
                errors += 1
                log(f"  ✗ [{pname}] {prog.name}\n" + "\n".join("      " + l for l in (r.stdout + r.stderr).strip().splitlines()))
        log(f"  {'✓' if errors == 0 else '…'} profile {pname}: {len(programs)} programs checked")
    (shaders / "lib" / "settings.glsl").write_text(base_settings, encoding="utf-8")
    return errors


# --------------------------------------------------------------------------- main
def main():
    ap = argparse.ArgumentParser(description="Build OptiShade shader packs")
    ap.add_argument("editions", nargs="*", help="edition ids (default: all)")
    ap.add_argument("--validate", action="store_true", help="compile-check all programs with glslang")
    ap.add_argument("--glslang", help="path to glslangValidator")
    ap.add_argument("--no-zip", action="store_true")
    args = ap.parse_args()

    editions = args.editions or sorted(p.name for p in EDITIONS.iterdir() if (p / "edition.json").exists())
    glslang = find_glslang(args.glslang) if args.validate else None
    if args.validate and not glslang:
        log("error: glslangValidator not found (install glslang-tools or pass --glslang)")
        return 2

    total_err = 0
    for ed in editions:
        with tempfile.TemporaryDirectory() as tmp:
            stage = Path(tmp) / ed
            stage.mkdir()
            meta = assemble(ed, stage)
            log(f"▶ {meta['name']} v{meta['version']} (MC {meta['minecraft']})")
            if glslang:
                total_err += validate(stage, glslang)
            if not args.no_zip:
                name = meta["name"].replace(" ", "-")
                zp = DIST / f"{name}-v{meta['version']}-mc{meta['minecraft']}.zip"
                zip_dir(stage, zp)
                log(f"  → {zp.relative_to(ROOT)} ({zp.stat().st_size // 1024} KB)")
    if total_err:
        log(f"\n{total_err} program(s) failed to compile")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
