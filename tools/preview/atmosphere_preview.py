#!/usr/bin/env python3
"""
Harvex — offline preview of the analytic atmosphere / lighting model.

This is a 1:1 NumPy port of src/core/shaders/lib/atmosphere.glsl,
lighting.glsl and tonemap.glsl. It lets us tune colours and exposure
WITHOUT a GPU or the game (development happens off-device, testing on a phone).

Usage:
    python tools/preview/atmosphere_preview.py  [out.png]

Output: a strip of sky panoramas (sun elevations 60, 25, 8, 2, -3, night)
with a lit/shadowed grass swatch under each one, after exposure + tonemap.
Keep the constants here IN SYNC with the GLSL files.
"""
import sys
import numpy as np
from PIL import Image

PI = 3.14159265
# ---- lib/atmosphere.glsl -------------------------------------------------
TAU_R = np.array([0.0465, 0.1083, 0.2650])   # zenith Rayleigh optical depth
TAU_M = np.array([0.0210, 0.0210, 0.0210])   # zenith Mie optical depth
TAU_O = np.array([0.0200, 0.0560, 0.0020])   # ozone absorption (Chappuis band) — keeps twilight zenith blue
TAU_T = TAU_R + TAU_M
TAU_E = TAU_T + TAU_O                          # extinction along the light path
SUN_ILLUM = 30.0                              # sun irradiance (arbitrary HDR units)
MOON_ILLUM = SUN_ILLUM * 0.0100
MOON_TINT = np.array([0.62, 0.80, 1.30])
NIGHT_FLOOR = np.array([0.0010, 0.0018, 0.0042])
MIE_G = 0.86
SKY_GAIN = 2.0                                # compensates single-scatter energy loss
MULTI_SCATTER = 0.55
AMBIENT_GAIN = 1.35
MOON_DIRECT_GAIN = 1.5
MOON_AMB_GAIN = 0.7
AMBIENT_DESAT = 0.15
MIE_SKY = 0.35
VIEW_AIR = 0.12
SKY_SAT = 1.35


def sat(x):
    return np.clip(x, 0.0, 1.0)


def smoothstep(e0, e1, x):
    t = sat((x - e0) / (e1 - e0))
    return t * t * (3.0 - 2.0 * t)


def airmass(mu):
    return 1.0 / (np.maximum(mu, 0.0) + 0.026)


def phase_r(c):
    return 0.0596831 * (1.0 + c * c)


def phase_m(c):
    g = MIE_G
    g2 = g * g
    return 0.0795775 * (1.0 - g2) / np.power(1.0 + g2 - 2.0 * g * c, 1.5)


def light_visibility(ly):
    return smoothstep(-0.12, 0.02, ly)


def sun_transmittance(ly):
    return np.exp(-TAU_E * airmass(ly)[..., None])


def scatter(d, L, E):
    """d: (...,3) view dirs, L: (3,) light dir, E: scalar illuminance."""
    mu = d[..., 1]
    c = d @ L
    tau_v = TAU_T * (1.0 / (np.maximum(mu, 0.0) + VIEW_AIR))[..., None]
    # light reaching the scattering altitude: looking up we see light scattered higher in the
    # atmosphere (shorter light path) -> keeps the twilight zenith blue instead of brown
    tl = np.exp(-TAU_E * (airmass(np.array(L[1])) * (0.55 - 0.35 * sat(mu)))[..., None])
    ext = 1.0 - np.exp(-tau_v)
    sc = (TAU_R * phase_r(c)[..., None] + TAU_M * MIE_SKY * phase_m(c)[..., None]) / TAU_T
    ms = TAU_R / TAU_T * MULTI_SCATTER * 0.0795775                 # isotropic multiple scattering
    vis = light_visibility(np.array(L[1]))
    return E * vis * tl * (sc + ms) * ext * SKY_GAIN


def sky(d, sun_dir):
    moon_dir = -sun_dir
    col = scatter(d, sun_dir, SUN_ILLUM)
    col = col + scatter(d, moon_dir, MOON_ILLUM) * MOON_TINT
    col = col + NIGHT_FLOOR
    # below the horizon: fade to a dim haze
    below = smoothstep(0.0, -0.25, d[..., 1])[..., None]
    col = col * (1.0 - below * 0.65)
    l = luma(col)[..., None]
    return np.maximum(l + (col - l) * SKY_SAT, 0.0)


def ambient_irr(L, E):
    """cheap hemispherical sky radiance (no Mie peak) — evaluated per vertex in GLSL"""
    tl = np.exp(-TAU_E * airmass(np.array(L[1])) * 0.5)
    ext = 1.0 - np.exp(-TAU_T * 2.5)
    return E * light_visibility(np.array(L[1])) * tl * (TAU_R * 0.0796 + TAU_R * MULTI_SCATTER * 0.0796 + TAU_M * 0.03) / TAU_T * ext * SKY_GAIN * AMBIENT_GAIN


def ambient_sky(sun_dir):
    a = ambient_irr(sun_dir, SUN_ILLUM)
    a = a + (luma(a) - a) * AMBIENT_DESAT
    return a + ambient_irr(-sun_dir, MOON_ILLUM * MOON_AMB_GAIN) * MOON_TINT + NIGHT_FLOOR


def light_colors(sun_dir):
    """returns (direct radiance factor, ambient radiance) like lib/lighting.glsl"""
    up = np.array([[0.0, 1.0, 0.0]])
    if sun_dir[1] > -0.05:
        L = sun_dir
        E = SUN_ILLUM
        tint = SUN_TINT
    else:
        L = -sun_dir
        E = MOON_ILLUM * MOON_DIRECT_GAIN
        tint = MOON_TINT
    direct = E * light_visibility(np.array(L[1])) * sun_transmittance(np.array(L[1])) * tint / PI
    amb = ambient_sky(sun_dir)
    return direct, amb


def luma(c):
    return c @ np.array([0.2126, 0.7152, 0.0722])


def exposure(direct, amb, eye_sky=1.0):
    lum = luma(direct) * 0.5 + luma(amb)
    lum = lum * eye_sky * eye_sky + 0.0025
    return np.minimum(0.52 / np.power(lum, 0.62), 4.0)


# ---- lib/tonemap.glsl ----------------------------------------------------
ACES_IN = np.array([[0.59719, 0.35458, 0.04823],
                    [0.07600, 0.90834, 0.01566],
                    [0.02840, 0.13383, 0.83777]])
ACES_OUT = np.array([[1.60475, -0.53108, -0.07367],
                     [-0.10208, 1.10813, -0.00605],
                     [-0.00327, -0.07276, 1.07602]])


# Harvex Pure edition grade (src/editions/pure/shaders/lib/edition.glsl)
GRADE_TINT = np.array([1.04, 1.00, 0.95])
GRADE_SATURATION = 1.12
GRADE_CONTRAST = 1.06
GRADE_SCURVE = 0.25
GRADE_LIFT = 0.005
SUN_TINT = np.array([1.00, 0.91, 0.76])


def tonemap(c):
    """lib/tonemap.glsl display(): per-channel ACES fit -> saturation -> sqrt sRGB -> contrast -> lift"""
    c = c * GRADE_TINT * 0.5
    c = sat(c * (2.51 * c + 0.03) / (c * (2.43 * c + 0.59) + 0.14))
    l = luma(c)[..., None]
    c = np.maximum(l + (c - l) * GRADE_SATURATION, 0.0)
    s_ = np.sqrt(c)
    c = s_ + 0.13 * s_ * (1 - s_)
    c = c + (c * c * (3 - 2 * c) - c) * GRADE_SCURVE
    c = 0.45 + (c - 0.45) * GRADE_CONTRAST
    return sat(c * (1 - GRADE_LIFT) + GRADE_LIFT)


def render_column(sun_elev_deg, w=220, h=260):
    e = np.radians(sun_elev_deg)
    az = np.radians(25.0)
    sun_dir = np.array([np.cos(e) * np.sin(az), np.sin(e), -np.cos(e) * np.cos(az)])
    sun_dir /= np.linalg.norm(sun_dir)
    # camera looks towards the sun azimuth, pitch +10deg, fov 100deg horizontal
    xs = np.linspace(-1, 1, w) * np.tan(np.radians(50))
    ys = np.linspace(1, -1, h) * np.tan(np.radians(50)) * h / w
    X, Y = np.meshgrid(xs, ys)
    fwd = np.array([np.sin(az), 0.0, -np.cos(az)])
    right = np.array([np.cos(az), 0.0, np.sin(az)])
    up = np.array([0.0, 1.0, 0.0])
    pitch = np.radians(12)
    f2 = fwd * np.cos(pitch) + up * np.sin(pitch)
    u2 = up * np.cos(pitch) - fwd * np.sin(pitch)
    d = f2[None, None] + X[..., None] * right + Y[..., None] * u2
    d /= np.linalg.norm(d, axis=-1, keepdims=True)
    col = sky(d, sun_dir)
    # sun disc
    c = d @ sun_dir
    disc = smoothstep(0.99985, 0.99992, c)[..., None]
    col = col + disc * SUN_ILLUM * sun_transmittance(np.array(sun_dir[1])) * 5.0 * light_visibility(np.array(sun_dir[1]))
    direct, amb = light_colors(sun_dir)
    exp_ = exposure(direct, amb)
    # grass swatch: albedo, top face (N=up), lit and in shadow
    alb = np.array([0.11, 0.20, 0.05])
    L = sun_dir if sun_dir[1] > -0.05 else -sun_dir
    ndl = max(L[1], 0.0)
    bounce = direct * 0.12 * 0.2
    lit = alb * (amb + bounce + direct * ndl)
    shd = alb * (amb + bounce)
    stone = np.array([0.30, 0.30, 0.30])
    stone_lit = stone * (amb + bounce)   # stone in shadow
    sw = np.zeros((60, w, 3))
    sw[:, : w // 3] = lit
    sw[:, w // 3: 2 * w // 3] = shd
    sw[:, 2 * w // 3:] = stone_lit
    img = np.concatenate([col, sw], axis=0) * exp_
    return tonemap(img), dict(elev=sun_elev_deg, exposure=float(exp_), direct=direct.round(3), amb=amb.round(4))


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "atmosphere_preview.png"
    cols = []
    for el in [60, 25, 8, 2, -3, -30]:
        img, info = render_column(el)
        print(info)
        cols.append(img)
        cols.append(np.ones((img.shape[0], 4, 3)))
    im = np.concatenate(cols, axis=1)
    Image.fromarray((sat(im) * 255).astype(np.uint8)).save(out)
    print("saved", out)


if __name__ == "__main__":
    main()
