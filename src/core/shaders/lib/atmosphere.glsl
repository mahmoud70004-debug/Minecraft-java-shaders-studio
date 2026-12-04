/*
 * Harvex — analytic single-scatter atmosphere ("Pure Sky").
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * Closed-form: no ray marching, no LUT textures, no extra passes.
 * Rayleigh + Mie + ozone extinction with a Kasten-style airmass approximation.
 * Tuned offline with tools/preview/atmosphere_preview.py — keep constants in sync.
 */
#ifndef HX_ATMOSPHERE
#define HX_ATMOSPHERE

const vec3  TAU_R = vec3(0.0465, 0.1083, 0.2650);  // zenith Rayleigh optical depth
const vec3  TAU_M = vec3(0.0210);                   // zenith Mie optical depth
const vec3  TAU_O = vec3(0.0200, 0.0560, 0.0020);   // ozone (Chappuis band) — keeps twilight zenith blue
const vec3  TAU_T = TAU_R + TAU_M;                  // scattering
const vec3  TAU_E = TAU_T + TAU_O;                  // extinction on the light path
const float SUN_ILLUM  = 30.0;
const float MOON_ILLUM = 30.0 * 0.0100 * MOON_BRIGHTNESS;
const vec3  MOON_TINT  = vec3(0.62, 0.80, 1.30);
const vec3  NIGHT_FLOOR = vec3(0.0010, 0.0018, 0.0042);
const float MIE_G = 0.80;
const float MULTI_SCATTER = 0.55;
const float SKY_GAIN = 2.0;
const float AMBIENT_GAIN = 1.2;
const float AMBIENT_DESAT = 0.35;

float airmass(float mu)         { return 1.0 / (max(mu, 0.0) + 0.026); }
float lightVisibility(float ly) { return smoothstep(-0.12, 0.02, ly); }
vec3  transmittance(float ly)   { return exp(-TAU_E * airmass(ly)); }

float phaseRayleigh(float c) { return 0.0596831 * (1.0 + c * c); }
float phaseMie(float c) {
    const float g2 = MIE_G * MIE_G;
    float d = 1.0 + g2 - 2.0 * MIE_G * c;
    return 0.0795775 * (1.0 - g2) / (d * sqrt(d));
}

vec3 scatterSky(vec3 d, vec3 L, float E) {
    float mu = d.y;
    float c  = dot(d, L);
    vec3 ext = 1.0 - exp(-TAU_T * airmass(mu));
    // looking up we see light scattered higher in the atmosphere (shorter light path)
    vec3 tl  = exp(-TAU_E * (airmass(L.y) * (0.55 - 0.35 * sat(mu))));
    vec3 sc  = (TAU_R * phaseRayleigh(c) + TAU_M * phaseMie(c)) / TAU_T;
    vec3 ms  = TAU_R / TAU_T * (MULTI_SCATTER * 0.0795775);
    return E * lightVisibility(L.y) * tl * (sc + ms) * ext * SKY_GAIN;
}

// Full sky radiance in world direction d (sun + moon + night floor + weather)
vec3 skyRadiance(vec3 d, vec3 sunDir) {
    vec3 col = scatterSky(d, sunDir, SUN_ILLUM)
             + scatterSky(d, -sunDir, MOON_ILLUM) * MOON_TINT
             + NIGHT_FLOOR;
    col *= 1.0 - smoothstep(0.0, -0.25, d.y) * 0.65;                 // below horizon haze
    col  = mix(col, vec3(luma(col)) * 0.55, rainStrength * 0.75);     // overcast
    return col;
}

// Cheap hemispherical sky radiance (no Mie peak) — used for ambient light, per vertex
vec3 ambientIrr(vec3 L, float E) {
    const vec3 ext = 1.0 - exp(-TAU_T * 2.5);
    vec3 tl = exp(-TAU_E * (airmass(L.y) * 0.5));
    return E * lightVisibility(L.y) * tl
         * ((TAU_R * (1.0 + MULTI_SCATTER) * 0.0796 + TAU_M * 0.03) / TAU_T)
         * ext * (SKY_GAIN * AMBIENT_GAIN);
}

vec3 ambientSky(vec3 sunDir) {
    vec3 a = ambientIrr(sunDir, SUN_ILLUM);
    a += (luma(a) - a) * AMBIENT_DESAT;
    return a + ambientIrr(-sunDir, MOON_ILLUM) * MOON_TINT + NIGHT_FLOOR;
}

#endif
