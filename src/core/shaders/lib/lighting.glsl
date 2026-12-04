/*
 * Harvex — per-frame light colours.
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * "Vertex-hoisted lighting": these are evaluated in VERTEX shaders only
 * (terrain quads are 1 block wide and flat, so per-vertex light is visually identical
 * to per-pixel), leaving fragment shaders with ~1 texture fetch + 1 shadow tap.
 */
#ifndef HX_LIGHTING
#define HX_LIGHTING
#include "/lib/edition.glsl"

const vec3 TORCH_COLOR = vec3(1.00, 0.55, 0.22) * 2.2; // ~2700K, linear

// Minecraft block light is linear per block; real light falls off ~inverse-square.
float torchCurve(float bl) { return exp2(-(1.0 - bl) * 8.0) * sat(bl * 8.0); }

void frameLights(out vec3 sunDir, out vec3 lightDir, out vec3 direct, out vec3 ambient) {
    sunDir   = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    lightDir = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
    float isSun = step(0.0, dot(lightDir, sunDir));
    float E   = mix(MOON_ILLUM, SUN_ILLUM, isSun);
    vec3 tint = mix(MOON_TINT, SUN_TINT, isSun);
    direct  = E * lightVisibility(lightDir.y) * transmittance(lightDir.y) * tint * (SUN_STRENGTH / PI);
    ambient = ambientSky(sunDir) * AMBIENT_STRENGTH;
    direct *= 1.0 - 0.92 * rainStrength;
    ambient = mix(ambient, vec3(luma(ambient)) * 0.75, rainStrength * 0.6);
}

#endif
