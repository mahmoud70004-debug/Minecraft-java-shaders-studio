/*
 * Harvex Shaders — per-frame light colours, exposure and night shift.
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * Vertex shaders only. The heavy part (transmittance, sky irradiance) arrives as CPU-computed
 * uniforms (incl. exposure), so this is ~50 multiply-adds per vertex, no exp/pow/log.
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
    float night;     // 0 day .. ~0.9 deep night
};

vec3 nightShift(vec3 c, float night) { return mix(c, vec3(luma(c)) * NIGHT_COLOR, night); }

Frame frameSetup() {
    Frame f;
    f.sunDir   = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    f.lightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);

    vec3 direct = hxDirect * mix(MOON_ILLUM * MOON_DIRECT_GAIN * MOON_TINT, SUN_ILLUM * SUN_TINT, hxDay) * (SUN_STRENGTH / PI);
    vec3 ambient = ambientSky() * AMBIENT_STRENGTH;
    ambient = mix(ambient, vec3(luma(ambient)) * 0.75, rainStrength * 0.6);

    // eye adaptation + night amount come from the CPU (shaders.properties: hxExposure, hxNight)
    float exposure = hxExposure * EXPOSURE;
    if (isEyeInWater == 1) exposure *= 1.4;
    f.exposure = exposure;
    f.night = hxNight * (NIGHT_TINT * 0.90);

    vec3 ex = GRADE_TINT * exposure;
    f.direct  = nightShift(direct,  f.night) * ex;
    f.ambient = nightShift(ambient, f.night) * ex;
    f.torch   = TORCH_COLOR * (TORCH_STRENGTH * exposure);
    return f;
}

#endif
