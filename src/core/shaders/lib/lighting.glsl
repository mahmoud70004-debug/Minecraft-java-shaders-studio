/*
 * Harvex Shaders — per-frame light colours, exposure and night shift.
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * Vertex shaders only. The heavy part (transmittance, sky irradiance) arrives as CPU-computed
 * uniforms, so this is ~60 multiply-adds + 1 pow per vertex.
 * Exposure and the moonlight colour shift are folded into the light colours here, so fragment
 * shaders never multiply by exposure and never need a separate HDR buffer.
 */
#ifndef HX_LIGHTING
#define HX_LIGHTING
#include "/lib/edition.glsl"

const vec3 TORCH_COLOR = vec3(1.00, 0.55, 0.22) * 2.2; // ~2700K, linear

// Minecraft block light is linear per block; real light falls off ~inverse-square.
float torchCurve(float bl) { return exp2(-(1.0 - bl) * 8.0) * sat(bl * 8.0); }

struct Frame {
    vec3  sunDir;    // world space
    vec3  lightDir;  // shadow-casting body, world space
    vec3  direct;    // sun/moon radiance (exposed, night-shifted)
    vec3  ambient;   // sky irradiance    (exposed, night-shifted)
    vec3  torch;     // torch colour      (exposed)
    float exposure;
    float night;     // 0 day .. ~0.75 deep night
};

vec3 nightShift(vec3 c, float night) { return mix(c, vec3(luma(c)) * NIGHT_COLOR, night); }

Frame frameSetup() {
    Frame f;
    f.sunDir   = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    f.lightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);

    vec3 direct = hxDirect * mix(MOON_ILLUM * MOON_TINT, SUN_ILLUM * SUN_TINT, hxDay) * (SUN_STRENGTH / PI);
    vec3 ambient = ambientSky() * AMBIENT_STRENGTH;
    ambient = mix(ambient, vec3(luma(ambient)) * 0.75, rainStrength * 0.6);

    // ---- eye adaptation (same model as v0.1, now per vertex instead of a pass)
    float eyeSky   = float(eyeBrightnessSmooth.y) / 240.0;
    float eyeBlock = float(eyeBrightnessSmooth.x) / 240.0;
    float lum = (luma(direct) * 0.5 + luma(ambient)) * eyeSky * eyeSky
              + luma(TORCH_COLOR) * TORCH_STRENGTH * torchCurve(eyeBlock) * 0.5
              + 0.0025;
    float exposure = min(0.55 * pow(lum, -0.62), 4.0);
    f.night = sat((log2(exposure) - 0.5) / 1.5) * (NIGHT_TINT * 0.75);
    exposure *= EXPOSURE;
    if (isEyeInWater == 1) exposure *= 1.4;
    f.exposure = exposure;

    vec3 ex = GRADE_TINT * exposure;
    f.direct  = nightShift(direct,  f.night) * ex;
    f.ambient = nightShift(ambient, f.night) * ex;
    f.torch   = TORCH_COLOR * (TORCH_STRENGTH * exposure);
    return f;
}

#endif
