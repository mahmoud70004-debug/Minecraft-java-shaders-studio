// OptiShade — math helpers. (c) 2026 Pottsfield Studio. All rights reserved.
#ifndef OS_COMMON
#define OS_COMMON

#define PI 3.14159265
#define sat(x) clamp(x, 0.0, 1.0)

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

float luma(vec3 c) { return dot(c, LUMA); }

// sRGB -> linear, cubic fit (no pow, ~0.3% error) — runs once per texel fetch
vec3 toLinear(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }

// linear -> sRGB (exact), used once per pixel in final
vec3 toSRGB(vec3 c) {
    c = sat(c);
    vec3 lo = c * 12.92;
    vec3 hi = 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055;
    return mix(lo, hi, step(vec3(0.0031308), c));
}

// interleaved gradient noise
float ign(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }

float pow5(float x) { float x2 = x * x; return x2 * x2 * x; }

#endif
