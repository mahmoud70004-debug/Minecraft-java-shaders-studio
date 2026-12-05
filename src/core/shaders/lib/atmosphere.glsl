/*
 * Harvex Shaders — analytic single-scatter atmosphere ("Pure Sky").
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * v0.3: everything that depends only on the sun height is computed ONCE PER FRAME on the CPU
 * (custom uniforms hx* in shaders.properties). Shaders never evaluate per-frame exp() any more.
 * Rayleigh + Mie + ozone extinction with a Kasten-style airmass approximation.
 * Tuned offline with tools/preview/atmosphere_preview.py — keep constants in sync
 * (and keep the numbers in shaders.properties in sync with TAU_E / AMB_K below).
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
const float MIE_G = 0.86;             // v0.6: tighter, warmer aureole (was 0.80)
const float MULTI_SCATTER = 0.55;
const float SKY_GAIN = 2.0;
const float AMBIENT_GAIN = 1.35;      // keep in sync with hxLumA in shaders.properties
const float AMBIENT_DESAT = 0.15;     // v0.6: blue sky fill in the shade (warm sun / cool shadow)
const float MIE_SKY = 0.35;           // aureole strength in the visible sky (cinematic sun, less white blob)
const float VIEW_AIR = 0.12;          // view-path airmass offset: horizon airmass 8 instead of 38 -> blue, not white
const float SKY_SATURATION = 1.35;    // deep blue sky and horizon (BSL-like), applied to sky + fog colour
const float MOON_DIRECT_GAIN = 1.5;   // night contrast: stronger moonlight ...
const float MOON_AMB_GAIN = 0.7;      // ... and darker moonlit sky fill (keep in sync with hxLumD / hxLumA)
const vec3  RAY_FRAC = TAU_R / TAU_T;
const vec3  MIE_FRAC = TAU_M / TAU_T;
const vec3  MS_TERM  = RAY_FRAC * (MULTI_SCATTER * 0.0795775);
const vec3  EXT_HORIZON = vec3(0.4302, 0.6595, 0.9078);  // 1 - exp(-TAU_T / VIEW_AIR): matches the sky at the horizon

// ---- per-frame values (custom uniforms, see shaders.properties)
uniform vec3  hxDirect;   // visibility * transmittance of the shadow-casting body (sun or moon), rain applied
uniform vec3  hxAmbSun;   // hemispherical sky irradiance factor lit by the sun   (per unit illuminance, no gains)
uniform vec3  hxAmbMoon;  // same, lit by the moon
uniform vec3  hxSkySun;   // visibility * light-path transmittance for horizon scattering (sun)
uniform vec3  hxSkyMoon;  // same (moon)
uniform vec4  hxSky;      // x: sun airmass  y: moon airmass  z: sun visibility  w: moon visibility
uniform float hxDay;      // 1 = sun casts shadows, 0 = moon
uniform float hxExposure; // eye adaptation (CPU)
uniform float hxNight;    // 0 day .. 1 deep night (CPU)

float airmass(float mu) { return 1.0 / (max(mu, 0.0) + 0.026); }
vec3 skySat(vec3 c) { float l = luma(c); return max(vec3(l) + (c - l) * SKY_SATURATION, 0.0); }

float phaseRayleigh(float c) { return 0.0596831 * (1.0 + c * c); }
float phaseMie(float c) {
    const float g2 = MIE_G * MIE_G;
    float d = 1.0 + g2 - 2.0 * MIE_G * c;
    return 0.0795775 * (1.0 - g2) / (d * sqrt(d));
}

// Exact per-pixel sky scattering (sky + water reflections only). airL / vis come from uniforms.
vec3 scatterSky(vec3 d, float c, float airL, float vis) {
    float mu = d.y;
    vec3 ext = 1.0 - exp(-TAU_T / (max(mu, 0.0) + VIEW_AIR));
    // looking up we see light scattered higher in the atmosphere (shorter light path)
    vec3 tl  = exp(-TAU_E * (airL * (0.55 - 0.35 * sat(mu))));
    vec3 sc  = RAY_FRAC * phaseRayleigh(c) + MIE_FRAC * (phaseMie(c) * MIE_SKY);
    return vis * tl * (sc + MS_TERM) * ext * SKY_GAIN;
}

// Full sky radiance in world direction d. Uniform branches skip the body that is below the horizon.
vec3 skyRadiance(vec3 d, vec3 sunDir) {
    float c = dot(d, sunDir);
    vec3 col = NIGHT_FLOOR;
    if (hxSky.z > 0.0) col += scatterSky(d,  c, hxSky.x, hxSky.z) * SUN_ILLUM;
    if (hxSky.w > 0.0) col += scatterSky(d, -c, hxSky.y, hxSky.w) * (MOON_ILLUM * MOON_TINT);
    col *= 1.0 - smoothstep(0.0, -0.25, d.y) * 0.65;                 // below horizon haze
    col  = mix(skySat(col), vec3(luma(col)) * 0.55, rainStrength * 0.75);     // overcast
    return col;
}

// Cheap per-vertex fog colour: horizon scattering with the real phase functions, no exp().
vec3 horizonRadiance(vec3 dir, vec3 sunDir) {
    float c = dot(dir, sunDir);
    vec3 ray = RAY_FRAC * phaseRayleigh(c) + MS_TERM;
    vec3 col = vec3(0.0);
    // uniform branches: the body below the horizon costs nothing (v0.6, ~half the per-vertex fog cost)
    if (hxSky.z > 0.0) col += hxSkySun  * (ray + MIE_FRAC * phaseMie( c)) * SUN_ILLUM;
    if (hxSky.w > 0.0) col += hxSkyMoon * (ray + MIE_FRAC * phaseMie(-c)) * (MOON_ILLUM * MOON_TINT);
    col = col * (EXT_HORIZON * SKY_GAIN) + NIGHT_FLOOR;
    return mix(skySat(col), vec3(luma(col)) * 0.55, rainStrength * 0.75);
}

// Very cheap sky for reflections: per-vertex horizon + zenith colours, mixed per pixel.
vec3 zenithRadiance(vec3 sunDir) {
    vec3 up = vec3(0.0, 1.0, 0.0);
    float c = sunDir.y;
    const vec3 extZ = vec3(0.0637, 0.1184, 0.2433);      // 1 - exp(-TAU_T * airmass(1))
    vec3 tlS = exp(-TAU_E * (hxSky.x * 0.20));
    vec3 tlM = exp(-TAU_E * (hxSky.y * 0.20));
    vec3 col = (tlS * hxSky.z * (RAY_FRAC * phaseRayleigh(c) + MS_TERM) * SUN_ILLUM
             +  tlM * hxSky.w * (RAY_FRAC * phaseRayleigh(c) + MS_TERM) * (MOON_ILLUM * MOON_TINT)) * (extZ * SKY_GAIN)
             + NIGHT_FLOOR;
    return mix(skySat(col), vec3(luma(col)) * 0.55, rainStrength * 0.75);
}

vec3 ambientSky() {
    vec3 a = hxAmbSun * (SUN_ILLUM * SKY_GAIN * AMBIENT_GAIN);
    a += (luma(a) - a) * AMBIENT_DESAT;
    return a + hxAmbMoon * (MOON_ILLUM * SKY_GAIN * AMBIENT_GAIN * MOON_AMB_GAIN) * MOON_TINT + NIGHT_FLOOR;
}

#endif
