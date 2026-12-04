// Harvex Shaders — display transform. (c) 2026 Pottsfield Studio. All rights reserved.
//
// v0.3 renders straight to display colours (LDR RGBA8) from every gbuffers program:
// the input is already exposed (exposure is folded into the vertex light colours).
// ACES RRT+ODT fit (S. Hill) -> edition grade -> sRGB.  ~35 ALU + 3 pow per pixel.
#ifndef HX_TONEMAP
#define HX_TONEMAP
#include "/lib/edition.glsl"

vec3 tonemapACES(vec3 c) {
    const mat3 ACES_IN  = mat3(0.59719, 0.07600, 0.02840,
                               0.35458, 0.90834, 0.13383,
                               0.04823, 0.01566, 0.83777);
    const mat3 ACES_OUT = mat3( 1.60475, -0.10208, -0.00327,
                               -0.53108,  1.10813, -0.07276,
                               -0.07367, -0.00605,  1.07602);
    c = ACES_IN * c;
    vec3 a = c * (c + 0.0245786) - 0.000090537;
    vec3 b = c * (0.983729 * c + 0.4329510) + 0.238081;
    return sat(ACES_OUT * (a / b));
}

vec3 display(vec3 hdr) {
    vec3 c = tonemapACES(hdr);
    c = max(mix(vec3(luma(c)), c, SATURATION * GRADE_SATURATION), 0.0);
    c = pow(c, vec3(1.0 / 2.4)) * 1.055 - 0.055;                // sRGB (toe segment is invisible after the lift)
    c = mix(vec3(0.5), c, GRADE_CONTRAST);
    return sat(c * (1.0 - GRADE_LIFT) + GRADE_LIFT);             // soft film lift: shadows never go pitch black
}

#endif
