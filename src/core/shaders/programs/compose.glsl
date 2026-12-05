/*
 * Harvex Shaders — "compose" pass (composite1, 0.25 x 0.25 viewport = 1/16 of the pixels).
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * v0.6: everything soft is finished HERE, at 1/16 resolution, and packed into ONE colour layer:
 *   colortex3.rgb = 1 - (1 - godRays) * (1 - lightBeams) * (1 - glow)      ("screen" layer)
 *   colortex4.rgb = blurred scene (only with Focus Blur on)
 * final then needs 1 texture read for all of it (v0.5 read ~12 per full-resolution pixel).
 * Ray noise from the jittered march is also smoothed here (5-tap cross), so no 4x4 noise blocks.
 */
#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"

/*
const int colortex3Format = RGBA8;
const int colortex4Format = RGBA8;
const bool colortex3Clear = false;
const bool colortex4Clear = false;
*/

varying vec2 texcoord;
varying vec3 viewVec;
varying vec3 lightDirView;
varying vec3 godColor;
varying vec3 vlColor;

#ifdef VSH
#include "/lib/atmosphere.glsl"
#include "/lib/lighting.glsl"

void main() {
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vec4 v = gbufferProjectionInverse * vec4(texcoord * 2.0 - 1.0, 1.0, 1.0);
    viewVec = v.xyz / v.w;
    lightDirView = normalize(shadowLightPosition);

    Frame f = frameSetup();
    float eyeSky = float(eyeBrightnessSmooth.y) / 240.0;
    float clearSky = 1.0 - rainStrength;
    vec3 soft = vec3(1.0) - exp(-f.direct * 0.45);          // display-space light colour
    float lowSun = 1.0 - sat(abs(normalize(mat3(gbufferModelViewInverse) * shadowLightPosition).y) * 1.6);
    // god rays: warmer and stronger when the sun is low (golden hour), softer for the moon
    vec3 warm = mix(vec3(1.0), vec3(1.0, 0.86, 0.62), lowSun * hxDay);
    godColor = soft * warm * (GODRAYS_STRENGTH * 0.80 * clearSky) * mix(0.45, 1.0, hxDay);
    // beams are denser when the light is low (longer path through hazy air) and at night (moon beams)
    vlColor  = soft * (VL_STRENGTH * (0.45 + 0.55 * lowSun) * mix(1.6, 1.0, hxDay) * clearSky * (0.35 + 0.65 * eyeSky));
}
#endif

#ifdef FSH
#if defined GODRAYS || defined VL_ENABLED
uniform sampler2D colortex1;
#endif
#if defined BLOOM || defined DOF
uniform sampler2D colortex2;
#endif

void main() {
    vec2 tx = 1.0 / vec2(viewWidth, viewHeight);           // one full-resolution texel in uv
    vec2 lo = tx * 0.5, hi = vec2(0.25) - tx * 0.5;         // composite wrote the lower-left quarter
    vec2 uv = texcoord * 0.25;
    vec3 layer = vec3(0.0);

    vec3 V = normalize(viewVec);
    float k = sat(dot(V, lightDirView));
    float k2 = k * k; float k4 = k2 * k2; float k8 = k4 * k4;

#if defined GODRAYS || defined VL_ENABLED
    // 5-tap cross (1 low-res texel = 4 full-res texels) removes the march jitter
    vec2 o = tx * 4.0;
    vec2 rv = texture2D(colortex1, uv).rg * 0.4
            + (texture2D(colortex1, clamp(uv + vec2(o.x, 0.0), lo, hi)).rg
            +  texture2D(colortex1, clamp(uv - vec2(o.x, 0.0), lo, hi)).rg
            +  texture2D(colortex1, clamp(uv + vec2(0.0, o.y), lo, hi)).rg
            +  texture2D(colortex1, clamp(uv - vec2(0.0, o.y), lo, hi)).rg) * 0.15;
  #ifdef GODRAYS
    vec3 a = sat(godColor * (rv.r * (0.55 + 0.45 * k4)));
    layer = a;
  #endif
  #ifdef VL_ENABLED
    vec3 b = sat(vlColor * (rv.g * (0.06 + 0.45 * k4 + 1.1 * k8)));
    layer = 1.0 - (1.0 - layer) * (1.0 - b);
  #endif
#endif

#if defined BLOOM || defined DOF
    // 9-tap tent over the 1/16 seed: ~12 / ~24 full-resolution pixels
    vec2 g1 = tx * 12.0, g2 = tx * 20.0;
    vec3 blur = texture2D(colortex2, uv).rgb * 0.25
              + (texture2D(colortex2, clamp(uv + vec2(g1.x, 0.0), lo, hi)).rgb
              +  texture2D(colortex2, clamp(uv - vec2(g1.x, 0.0), lo, hi)).rgb
              +  texture2D(colortex2, clamp(uv + vec2(0.0, g1.y), lo, hi)).rgb
              +  texture2D(colortex2, clamp(uv - vec2(0.0, g1.y), lo, hi)).rgb) * 0.125
              + (texture2D(colortex2, clamp(uv + g2, lo, hi)).rgb
              +  texture2D(colortex2, clamp(uv - g2, lo, hi)).rgb
              +  texture2D(colortex2, clamp(uv + vec2(g2.x, -g2.y), lo, hi)).rgb
              +  texture2D(colortex2, clamp(uv + vec2(-g2.x, g2.y), lo, hi)).rgb) * 0.0625;
#endif
#ifdef BLOOM
    vec3 g = sat((blur - 0.35) * 1.54); g *= g;              // only real highlights glow
    layer = 1.0 - (1.0 - layer) * (1.0 - sat(g * (0.40 * BLOOM_STRENGTH)));
#endif

#if DEBUG_VIEW == 1 && defined GODRAYS
    layer = vec3(rv.r);
#elif DEBUG_VIEW == 3 && defined VL_ENABLED
    layer = vec3(rv.g);
#elif DEBUG_VIEW == 4 && defined BLOOM
    layer = blur;
#endif

    // always both targets (one fixed directive is safest across Iris versions); 1/16 res = negligible
    /* RENDERTARGETS: 3,4 */
    gl_FragData[0] = vec4(layer, 1.0);
#ifdef DOF
    gl_FragData[1] = vec4(blur, 1.0);
#else
    gl_FragData[1] = vec4(0.0, 0.0, 0.0, 1.0);
#endif
}
#endif
