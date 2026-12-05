/*
 * Harvex — shadow mapping (distorted single map + hardware PCF).
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * Shadow-space transform + normal-offset bias happen per VERTEX (linear, so it
 * interpolates exactly); only the non-linear distortion + 1 tap run per pixel.
 *
 * v0.6: SHADOW_COMPAT (default) reads the depth with a plain sampler2D and compares in the
 * shader. On Mali + LTW the hardware comparison sampler sometimes came up without its compare
 * state after a pack reload, so shadows vanished until the settings were changed again.
 */
#ifndef HX_SHADOWS
#define HX_SHADOWS

float shadowDistortFactor(vec2 p) { return length(p) * SHADOW_DISTORT + (1.0 - SHADOW_DISTORT); }
vec2  distortShadow(vec2 p)       { return p / shadowDistortFactor(p); }

#ifdef VSH
// undistorted shadow clip position with a texel-size aware normal offset
vec3 shadowClipPos(vec3 playerPos, vec3 offsetDir) {
    vec3 sc = (shadowProjection * (shadowModelView * vec4(playerPos, 1.0))).xyz;
    float f = shadowDistortFactor(sc.xy);
    float texelWorld = 2.0 * shadowDistance / float(shadowMapResolution);
    vec3 offset = offsetDir * (texelWorld * f * 1.6 + 0.02);
    sc += mat3(shadowProjection) * (mat3(shadowModelView) * offset);
    return sc;
}
#endif

// one shadow-map test at shadow-texture position p (xy: uv, z: depth)
#if defined FSH && (defined RECEIVE_SHADOWS || defined SHADOW_TAP)
  #ifdef SHADOW_COMPAT
uniform sampler2D shadowtex0;
float shadowTap(vec3 p) { return step(p.z, texture2D(shadowtex0, p.xy).r); }
  #else
uniform sampler2DShadow shadowtex0;
float shadowTap(vec3 p) { return shadow2D(shadowtex0, p).x; }
  #endif
#endif

#if defined FSH && defined RECEIVE_SHADOWS
float sampleShadow(vec3 sc) {
    vec3 p = vec3(distortShadow(sc.xy), sc.z) * 0.5 + 0.5;
    p.z -= 0.00008;
#if SHADOW_FILTER == 2
    const float o = 1.0 / float(shadowMapResolution);
    float s = shadowTap(p + vec3(-0.75 * o, -0.25 * o, 0.0))
            + shadowTap(p + vec3( 0.25 * o, -0.75 * o, 0.0))
            + shadowTap(p + vec3( 0.75 * o,  0.25 * o, 0.0))
            + shadowTap(p + vec3(-0.25 * o,  0.75 * o, 0.0));
    return s * 0.25;
#else
    return shadowTap(p);
#endif
}
#endif

#endif
