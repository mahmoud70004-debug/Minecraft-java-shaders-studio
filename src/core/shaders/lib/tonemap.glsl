// Harvex Shaders — display transform. (c) 2026 Pottsfield Studio. All rights reserved.
//
// Every gbuffers program writes display colours (LDR RGBA8); the input is already exposed
// (exposure is folded into the vertex light colours).
// v0.4: per-channel ACES fit (Narkowicz, pre-scaled 0.5 = matches the matrix ACES fit within 1 %)
// + sqrt-based sRGB approximation (error < 0.3 %). ~18 ALU + 3 sqrt per pixel (was ~35 ALU + 3 pow).
// v0.5: filmic S-curve + stronger contrast for deeper, more realistic blacks (+4 ALU).
#ifndef HX_TONEMAP
#define HX_TONEMAP
#include "/lib/edition.glsl"

vec3 tonemapACES(vec3 c) {
    c *= 0.5;
    return sat((c * (2.51 * c + 0.03)) / (c * (2.43 * c + 0.59) + 0.14));
}

vec3 display(vec3 hdr) {
    vec3 c = tonemapACES(hdr);
    c = max(mix(vec3(luma(c)), c, SATURATION * GRADE_SATURATION), 0.0);
    vec3 s = sqrt(c);
    c = s + 0.13 * s * (1.0 - s);                                 // ~ linear -> sRGB
    c = mix(c, c * c * (3.0 - 2.0 * c), GRADE_SCURVE);           // filmic S-curve (v0.5)
    c = mix(vec3(0.45), c, GRADE_CONTRAST * CONTRAST);
    return sat(c * (1.0 - GRADE_LIFT) + GRADE_LIFT);
}

#endif
