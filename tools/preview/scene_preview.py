#!/usr/bin/env python3
"""
Harvex — offline "scene" preview: sky + fogged ground plane + lit / shadowed grass,
using the same maths as the GLSL (sky.glsl, atmosphere.glsl, fog.glsl, lighting.glsl,
tonemap.glsl) and the CPU uniforms in shaders.properties.

Usage: python tools/preview/scene_preview.py [out.png]
Rows: camera facing away from the sun / facing the sun. Columns: sun 60, 25, 6 degrees, night.
Keep the constants IN SYNC with the GLSL (they are grouped at the top).
"""
import sys
import numpy as np
from PIL import Image

# ---------------------------------------------------------------- constants (atmosphere.glsl)
TAU_R = np.array([0.0465, 0.1083, 0.2650])
TAU_M = np.array([0.0210, 0.0210, 0.0210])
TAU_O = np.array([0.0200, 0.0560, 0.0020])
TAU_T = TAU_R + TAU_M
TAU_E = TAU_T + TAU_O
SUN_ILLUM = 30.0
MOON_ILLUM = 0.30
MOON_TINT = np.array([0.62, 0.80, 1.30])
NIGHT_FLOOR = np.array([0.0010, 0.0018, 0.0042])
MIE_G = 0.86
MULTI_SCATTER = 0.55
SKY_GAIN = 2.0
AMBIENT_GAIN = 1.35
AMBIENT_DESAT = 0.15
MIE_SKY = 0.35
MOON_DIRECT_GAIN = 1.5
MOON_AMB_GAIN = 0.7
RAY_FRAC = TAU_R / TAU_T
MIE_FRAC = TAU_M / TAU_T
MS_TERM = RAY_FRAC * (MULTI_SCATTER * 0.0795775)
AMB_K = np.array([0.014647, 0.029889, 0.059521])
VIEW_AIR = 0.12           # view-path airmass offset in the visible sky (horizon airmass = 1 / VIEW_AIR)
HORIZON_EXT = None        # override of EXT_HORIZON for the fog colour (None = derived from FOG_AIR)
FOG_AIR = 0.12
SKY_SAT = 1.35            # extra saturation of the sky / fog colour
# ---------------------------------------------------------------- edition (Pure)
GRADE_TINT = np.array([1.04, 1.00, 0.95])
SUN_TINT = np.array([1.00, 0.91, 0.76])
NIGHT_COLOR = np.array([0.40, 0.64, 1.50])
GRADE_SATURATION = 1.12
GRADE_CONTRAST = 1.06
GRADE_SCURVE = 0.25
GRADE_LIFT = 0.005
EXPO_KEY = 0.52
FOG_DENSITY = 1.0
FAR = 144.0
LUMA = np.array([0.2126, 0.7152, 0.0722])


def sat(x):
    return np.clip(x, 0.0, 1.0)


def smoothstep(a, b, x):
    t = sat((x - a) / (b - a))
    return t * t * (3 - 2 * t)


def luma(c):
    return c @ LUMA


def phase_r(c):
    return 0.0596831 * (1 + c * c)


def phase_m(c):
    g2 = MIE_G * MIE_G
    d = 1 + g2 - 2 * MIE_G * c
    return 0.0795775 * (1 - g2) / (d * np.sqrt(d))


def saturate_col(c, s):
    l = luma(c)[..., None]
    return np.maximum(l + (c - l) * s, 0.0)


class Frame:
    def __init__(self, sun_elev):
        e = np.radians(sun_elev)
        self.sun_dir = np.array([np.cos(e) * 0.5, np.sin(e), -np.cos(e) * 0.8660254])
        self.sun_dir /= np.linalg.norm(self.sun_dir)
        sy = self.sun_dir[1]
        sp, mp = max(sy, 0), max(-sy, 0)
        self.airS, self.airM = 1 / (sp + 0.026), 1 / (mp + 0.026)
        ts, tm = sat((sy + 0.12) / 0.14), sat((0.12 - sy) / 0.14)
        self.visS, self.visM = ts * ts * (3 - 2 * ts), tm * tm * (3 - 2 * tm)
        self.day = 1.0 if sy > 0 else 0.0
        airL = self.airS if sy > 0 else self.airM
        visL = self.visS if sy > 0 else self.visM
        self.hxDirect = visL * np.exp(-TAU_E * airL)
        self.hxAmbSun = self.visS * np.exp(-0.5 * TAU_E * self.airS) * AMB_K
        self.hxAmbMoon = self.visM * np.exp(-0.5 * TAU_E * self.airM) * AMB_K
        self.hxSkySun = self.visS * np.exp(-0.55 * TAU_E * self.airS)
        self.hxSkyMoon = self.visM * np.exp(-0.55 * TAU_E * self.airM)
        base = MOON_ILLUM * MOON_DIRECT_GAIN * MOON_TINT if self.day < 0.5 else SUN_ILLUM * SUN_TINT
        direct = self.hxDirect * base / np.pi
        a = self.hxAmbSun * SUN_ILLUM * SKY_GAIN * AMBIENT_GAIN
        a = a + (luma(a) - a) * AMBIENT_DESAT
        amb = a + self.hxAmbMoon * MOON_ILLUM * SKY_GAIN * AMBIENT_GAIN * MOON_AMB_GAIN * MOON_TINT + NIGHT_FLOOR
        lum = 0.5 * luma(direct) + luma(amb) + 0.0025
        self.exposure = min(EXPO_KEY * lum ** -0.62, 4.0)
        self.night = sat((np.log2(self.exposure) - 0.5) / 1.5) * 0.90
        ex = GRADE_TINT * self.exposure
        self.direct = self.shift(direct) * ex
        self.ambient = self.shift(amb) * ex

    def shift(self, c):
        return c + (luma(c)[..., None] * NIGHT_COLOR - c) * self.night if np.ndim(c) > 1 else \
            c + (luma(c) * NIGHT_COLOR - c) * self.night

    def scatter(self, d, c, airL, vis):
        mu = d[..., 1]
        ext = 1 - np.exp(-TAU_T * (1 / (np.maximum(mu, 0) + VIEW_AIR))[..., None])
        tl = np.exp(-TAU_E * (airL * (0.55 - 0.35 * sat(mu)))[..., None])
        sc = RAY_FRAC * phase_r(c)[..., None] + MIE_FRAC * (phase_m(c) * MIE_SKY)[..., None]
        return vis * tl * (sc + MS_TERM) * ext * SKY_GAIN

    def sky(self, d):
        c = d @ self.sun_dir
        col = np.broadcast_to(NIGHT_FLOOR, d.shape).copy()
        if self.visS > 0:
            col += self.scatter(d, c, self.airS, self.visS) * SUN_ILLUM
        if self.visM > 0:
            col += self.scatter(d, -c, self.airM, self.visM) * MOON_ILLUM * MOON_TINT
        col *= (1 - smoothstep(0.0, -0.25, d[..., 1]) * 0.65)[..., None]
        col = saturate_col(col, SKY_SAT)
        disc = smoothstep(0.99985, 0.99992, c)[..., None]
        col += disc * np.exp(-TAU_E * self.airS) * SUN_ILLUM * 5 * self.visS * SUN_TINT
        return self.shift(col) * GRADE_TINT * self.exposure

    def fog_color(self, d):
        c = d @ self.sun_dir
        eh = HORIZON_EXT if HORIZON_EXT is not None else 1 - np.exp(-TAU_T / (FOG_AIR + 0.0))
        scS = RAY_FRAC * phase_r(c)[..., None] + MIE_FRAC * phase_m(c)[..., None] + MS_TERM
        scM = RAY_FRAC * phase_r(c)[..., None] + MIE_FRAC * phase_m(-c)[..., None] + MS_TERM
        col = (self.hxSkySun * scS * SUN_ILLUM + self.hxSkyMoon * scM * MOON_ILLUM * MOON_TINT) * eh * SKY_GAIN + NIGHT_FLOOR
        col = saturate_col(col, SKY_SAT)
        return self.shift(col) * GRADE_TINT * self.exposure


def tonemap(c):
    c = c * 0.5
    c = sat(c * (2.51 * c + 0.03) / (c * (2.43 * c + 0.59) + 0.14))
    c = saturate_col(c, GRADE_SATURATION)
    s = np.sqrt(c)
    c = s + 0.13 * s * (1 - s)
    c = c + (c * c * (3 - 2 * c) - c) * GRADE_SCURVE
    c = 0.45 + (c - 0.45) * GRADE_CONTRAST
    return sat(c * (1 - GRADE_LIFT) + GRADE_LIFT)


def render(sun_elev, face_sun, w=300, h=200):
    f = Frame(sun_elev)
    az_sun = np.arctan2(f.sun_dir[0], -f.sun_dir[2])
    az = az_sun if face_sun else az_sun + np.radians(110)
    xs = np.linspace(-1, 1, w) * np.tan(np.radians(45))
    ys = np.linspace(1, -1, h) * np.tan(np.radians(45)) * h / w
    X, Y = np.meshgrid(xs, ys)
    fwd = np.array([np.sin(az), 0, -np.cos(az)])
    right = np.array([np.cos(az), 0, np.sin(az)])
    up = np.array([0, 1.0, 0])
    pitch = np.radians(8)
    f2, u2 = fwd * np.cos(pitch) + up * np.sin(pitch), up * np.cos(pitch) - fwd * np.sin(pitch)
    d = f2 + X[..., None] * right + Y[..., None] * u2
    d /= np.linalg.norm(d, axis=-1, keepdims=True)
    img = f.sky(d)
    ground = d[..., 1] < -0.005
    t = 1.62 / np.maximum(-d[..., 1], 1e-3)
    pos = d * t[..., None]
    # grass top, with a shadow band (a tree) in the middle third of the image
    alb = np.array([0.105, 0.20, 0.045]) * 1.3
    L = f.sun_dir if f.day > 0.5 else -f.sun_dir
    ndl = max(L[1], 0)
    shadow = np.ones_like(t)
    shadow[(X > -0.25) & (X < 0.15) & (t < 20)] = 0.0
    shadow = np.where(t > 32, 1.0, shadow)
    amb = f.ambient * 1.0 + f.direct * 0.12 * 0.2
    lit = alb * (amb + f.direct * (ndl * shadow)[..., None])
    low_sun = 1 - sat(abs(f.sun_dir[1]) * 2.5)
    dens = FOG_DENSITY * 0.0018 * (1 + 1.6 * low_sun)
    dens *= 1 + 1.0 * (f.night * (4 + 6 * 1.0) + (1 - f.day) * 1.5)
    fog = 1 - np.exp2(-t * dens * 1.442695)
    fog = np.maximum(fog, smoothstep(FAR * 0.7, FAR, t))
    fogc = f.fog_color(d / np.linalg.norm(d, axis=-1, keepdims=True))
    gcol = lit * (1 - fog)[..., None] + fogc * fog[..., None]
    gcol = np.where((t > FAR)[..., None], img, gcol)
    img = np.where(ground[..., None], gcol, img)
    return tonemap(img)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "scene_preview.png"
    rows = []
    for face in (False, True):
        row = []
        for el in (60, 25, 6, -30):
            row += [render(el, face), np.ones((200, 3, 3))]
        rows += [np.concatenate(row, axis=1), np.ones((3, len(row) // 2 * 303, 3))]
    im = np.concatenate(rows, axis=0)
    Image.fromarray((sat(im) * 255).astype(np.uint8)).convert("RGB").save(out)
    print("saved", out)


if __name__ == "__main__":
    main()
