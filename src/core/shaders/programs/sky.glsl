/*
 * OptiShade — procedural sky (gbuffers_skybasic).
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * The vanilla sky disc only covers the sky down to ~2 degrees above the horizon.
 * Instead of a full-screen sky pass we bend the disc rim below the horizon in the
 * vertex shader ("sky cone"): the sky is still drawn once, by the cheap sky geometry,
 * and the direction is reconstructed exactly per pixel (positions are affine per triangle).
 * The geometry is also scaled down so it never crosses the far plane at short render distances.
 */
#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"

uniform int renderStage;

varying vec3 playerPosV;
varying vec4 vColor;
varying vec3 sunDirV;
varying float stageType; // 0 sky, 1 stars, 2 sunset fan (discarded)

#ifdef VSH
void main() {
    vec4 v = gl_Vertex;
    vColor = gl_Color;
    stageType = 0.0;
#ifdef MC_RENDER_STAGE_STARS
    if (renderStage == MC_RENDER_STAGE_STARS) stageType = 1.0;
    if (renderStage == MC_RENDER_STAGE_SUNSET) stageType = 2.0;
#else
    if (gl_Color.r == gl_Color.g && gl_Color.g == gl_Color.b && gl_Color.r > 0.0) stageType = 1.0;
#endif
    if (stageType < 0.5) {
        if (length(v.xz) > 1.0) v.y = v.y > 0.0 ? -96.0 : 96.0; // sky cone: rim pushed past the horizon
        v.xyz *= 0.1;  // shrink inside the far plane (phones use 6-8 chunk render distance); directions are unchanged
    }

    vec4 viewPos = gl_ModelViewMatrix * v;
    gl_Position  = gl_ProjectionMatrix * viewPos;
    playerPosV   = mat3(gbufferModelViewInverse) * viewPos.xyz;
    sunDirV      = normalize(mat3(gbufferModelViewInverse) * sunPosition);
}
#endif

#ifdef FSH
#include "/lib/atmosphere.glsl"

void main() {
    if (stageType > 1.5) discard;
    vec4 outCol;
    if (stageType > 0.5) {
        outCol = vec4(toLinear(vColor.rgb) * (0.04 * STAR_BRIGHTNESS), vColor.a);
    } else {
        vec3 dir = normalize(playerPosV);
        vec3 col = skyRadiance(dir, sunDirV);
        // sun disc with limb darkening
        float c = dot(dir, sunDirV);
        float r = 0.0175 * SUN_SIZE;                           // angular radius (radians)
        float x = sat((1.0 - c) / (r * r * 0.5));              // 0 centre .. 1 rim
        float disc = (1.0 - x) * step(x, 0.999);
        float limb = 1.0 - 0.6 * (1.0 - sqrt(1.0 - x));
        col += transmittance(sunDirV.y) * (SUN_ILLUM * 12.0 * disc * limb * lightVisibility(sunDirV.y) * (1.0 - rainStrength));
        outCol = vec4(col, 1.0);
    }
    /* RENDERTARGETS: 0 */
    gl_FragData[0] = outCol;
}
#endif
