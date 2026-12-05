/*
 * Harvex Shaders — final: post layer, gentle depth of field, sun glare, vignette, dither.
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * The scene arrives already tonemapped (8-bit). v0.6: god rays, light beams and glow arrive as
 * ONE pre-coloured layer from composite1 (1/16 resolution) -> 2 texture reads per pixel
 * (v0.5: ~12). Sun visibility for the glare is measured in the VERTEX shader (4 vertices x 9 taps).
 */
#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/edition.glsl"

/*
const int colortex0Format = RGBA8;
const int colortex1Format = RG8;
const int colortex2Format = RGBA8;
const bool colortex1Clear = false;
const bool colortex2Clear = false;
const int shadowcolor0Format = R8;
const float centerDepthHalflife = 1.5;
*/

varying vec2 texcoord;
varying vec3 glareColor;  // sun/moon glare colour * visibility
varying vec3 frameData;   // x: sun screen x  y: sun screen y  z: focus distance (blocks)

#ifdef VSH
#include "/lib/atmosphere.glsl"
#include "/lib/lighting.glsl"
uniform float centerDepthSmooth;
uniform sampler2D depthtex1;

float linearDepth(float z) {
    vec4 p = gbufferProjectionInverse * vec4(0.0, 0.0, z * 2.0 - 1.0, 1.0);
    return -p.z / p.w;
}

void main() {
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;

    Frame f = frameSetup();
    float clearSky = 1.0 - rainStrength;
    vec3 soft = vec3(1.0) - exp(-f.direct * 0.45);          // display-space light colour

    // ---- sun glare: how much of the sun disc area is not covered by terrain (9 taps, once per vertex)
    vec4 c = gbufferProjection * vec4(shadowLightPosition, 1.0);
    vec2 sp = c.xy / max(c.w, 1e-4) * 0.5 + 0.5;
    float onScreen = step(0.0, c.w) * step(-0.1, sp.x) * step(sp.x, 1.1) * step(-0.1, sp.y) * step(sp.y, 1.1);
    float vis = 0.0;
    vec2 r = vec2(0.012 * viewHeight / viewWidth, 0.012);
    for (int i = 0; i < 9; i++) {
        float a = float(i) * 0.6981317;                      // 2 pi / 9
        vec2 p = sp + (i == 0 ? vec2(0.0) : vec2(cos(a), sin(a)) * r);
        float inside = step(0.0, p.x) * step(p.x, 1.0) * step(0.0, p.y) * step(p.y, 1.0);
        vis += step(0.99999, texture2D(depthtex1, p).r) * inside;
    }
    float elev = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition).y;
    vis *= onScreen * smoothstep(-0.02, 0.10, elev) * clearSky / 9.0;
    glareColor = soft * (vis * mix(0.35, 1.0, hxDay));
    frameData = vec3(sp, linearDepth(centerDepthSmooth));
}
#endif

#ifdef FSH
uniform sampler2D colortex0;
#ifdef POST_LAYER
uniform sampler2D colortex3;
#endif
#ifdef DOF
uniform sampler2D colortex4;
uniform sampler2D depthtex0;

float linearDepthF(float z) {
    vec4 p = gbufferProjectionInverse * vec4(0.0, 0.0, z * 2.0 - 1.0, 1.0);
    return -p.z / p.w;
}
#endif

void main() {
    vec3 c = texture2D(colortex0, texcoord).rgb;
#ifdef POST_LAYER
    vec2 tx = 1.0 / vec2(viewWidth, viewHeight);
    vec2 uv = min(texcoord * 0.25, vec2(0.25) - tx * 0.5);  // composite1 wrote the lower-left quarter
#endif

#ifdef DOF
    {
        // gentle: only things clearly nearer/farther than the focus soften; sky focus is capped
        float z = texture2D(depthtex0, texcoord).r;
        float focus = clamp(frameData.z, 2.0, 40.0);
        float coc = z < 0.56 ? 0.0 : sat(abs(1.0 - focus / min(linearDepthF(z), 400.0)) * DOF_STRENGTH * 0.30 - 0.08);
        c = mix(c, texture2D(colortex4, uv).rgb, coc);
    }
#endif

#ifdef POST_LAYER
    vec3 layer = texture2D(colortex3, uv).rgb;
  #if DEBUG_VIEW == 1 || DEBUG_VIEW == 3 || DEBUG_VIEW == 4
    c = layer;
  #else
    c = 1.0 - (1.0 - c) * (1.0 - layer);                     // screen blend: rays + beams + glow
  #endif
#endif

    // sun glare (all profiles): soft halo + wide haze, only where the sun is really visible
    vec2 d = (texcoord - frameData.xy) * vec2(viewWidth / viewHeight, 1.0);
    float d2 = dot(d, d);
    c = 1.0 - (1.0 - c) * (1.0 - sat(glareColor * (exp2(-d2 * 90.0) * 0.22 + exp2(-d2 * 8.0) * 0.07)));

#ifdef VIGNETTE
    vec2 vd = texcoord - 0.5;
    c *= 1.0 - VIGNETTE_STRENGTH * dot(vd, vd) * 2.0;
#endif
    c += (ign(gl_FragCoord.xy) - 0.5) / 255.0;                // de-banding dither
    gl_FragColor = vec4(c, 1.0);
}
#endif
