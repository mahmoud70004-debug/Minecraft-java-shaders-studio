// OptiShade — filmic tonemap (ACES RRT+ODT fit, S. Hill). (c) 2026 Pottsfield Studio. All rights reserved.
#ifndef OS_TONEMAP
#define OS_TONEMAP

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

#endif
