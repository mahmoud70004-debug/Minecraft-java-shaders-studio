/*
 * Harvex Shaders — final: depth of field, glow, light shafts, sun glare, vignette, dither.
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * The scene arrives already tonemapped (8-bit). God rays, light beams and the glow seed come
 * from the 1/16-resolution composite pass. Sun visibility for the glare is measured in the
 * VERTEX shader (4 vertices x 9 depth taps) instead of a pass.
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
varying vec3 viewVec;
varying vec3 lightDirView;
varying vec3 godColor;
varying vec3 vlColor;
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
    vec4 v = gbufferProjectionInverse * vec4(texcoord * 2.0 - 1.0, 1.0, 1.0);
    viewVec = v.xyz / v.w;
    lightDirView = normalize(shadowLightPosition);

    Frame f = frameSetup();
    float eyeSky = float(eyeBrightnessSmooth.y) / 240.0;
    float clearSky = 1.0 - rainStrength;
    vec3 soft = vec3(1.0) - exp(-f.direct * 0.45);          // display-space light colour
    float lowSun = 1.0 - sat(abs(normalize(mat3(gbufferModelViewInverse) * shadowLightPosition).y) * 1.6);
    godColor = soft * (GODRAYS_STRENGTH * 0.80 * clearSky) * mix(0.45, 1.0, hxDay);
    // beams are denser when the light is low (longer path through hazy air) and at night (moon beams)
    vlColor  = soft * (VL_STRENGTH * (0.45 + 0.55 * lowSun) * mix(1.6, 1.0, hxDay) * clearSky * (0.35 + 0.65 * eyeSky));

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
#if defined GODRAYS || defined VL_ENABLED
uniform sampler2D colortex1;
#endif
#if defined BLOOM || defined DOF
uniform sampler2D colortex2;
#endif
#ifdef DOF
uniform sampler2D depthtex0;
#endif

float linearDepthF(float z) {
    vec4 p = gbufferProjectionInverse * vec4(0.0, 0.0, z * 2.0 - 1.0, 1.0);
    return -p.z / p.w;
}

vec3 screen(vec3 a, vec3 b) { return 1.0 - (1.0 - a) * (1.0 - sat(b)); }

void main() {
    vec3 c = texture2D(colortex0, texcoord).rgb;
    vec2 px = 1.0 / vec2(viewWidth, viewHeight);

    vec2 q = 0.25 - px;                                      // composite wrote the lower-left quarter
#if defined BLOOM || defined DOF
    // 9-tap tent over the 1/16-resolution seed: ~40 px soft blur for almost nothing
    vec2 o = px * 6.0;
    vec3 blur = texture2D(colortex2, min(texcoord * 0.25, q)).rgb * 0.25
              + (texture2D(colortex2, min((texcoord + vec2(o.x, 0.0)) * 0.25, q)).rgb
              +  texture2D(colortex2, min((texcoord - vec2(o.x, 0.0)) * 0.25, q)).rgb
              +  texture2D(colortex2, min((texcoord + vec2(0.0, o.y)) * 0.25, q)).rgb
              +  texture2D(colortex2, min((texcoord - vec2(0.0, o.y)) * 0.25, q)).rgb) * 0.125
              + (texture2D(colortex2, min((texcoord + o * 1.6) * 0.25, q)).rgb
              +  texture2D(colortex2, min((texcoord - o * 1.6) * 0.25, q)).rgb
              +  texture2D(colortex2, min((texcoord + vec2(o.x, -o.y) * 1.6) * 0.25, q)).rgb
              +  texture2D(colortex2, min((texcoord + vec2(-o.x, o.y) * 1.6) * 0.25, q)).rgb) * 0.0625;
#endif

#ifdef DOF
    {
        // gentle: only things clearly nearer/farther than the focus soften; sky focus is capped
        float z = texture2D(depthtex0, texcoord).r;
        float focus = clamp(frameData.z, 2.0, 40.0);
        float coc = z < 0.56 ? 0.0 : sat(abs(1.0 - focus / min(linearDepthF(z), 400.0)) * DOF_STRENGTH * 0.30 - 0.08);
        c = mix(c, blur, coc);
    }
#endif

#ifdef BLOOM
    vec3 g = sat((blur - 0.35) * 1.54); g *= g;              // only real highlights glow
    c = screen(c, g * (0.40 * BLOOM_STRENGTH));
#endif

    vec3 V = normalize(viewVec);
    float k = sat(dot(V, lightDirView));
    float k2 = k * k; float k4 = k2 * k2; float k8 = k4 * k4;

#if defined GODRAYS || defined VL_ENABLED
    vec2 rv = texture2D(colortex1, min(texcoord * 0.25, q)).rg;
  #ifdef GODRAYS
    c = screen(c, godColor * (rv.r * (0.55 + 0.45 * k4)));
  #endif
  #ifdef VL_ENABLED
    c = screen(c, vlColor * (rv.g * (0.06 + 0.45 * k4 + 1.1 * k8)));
  #endif
#endif

    // sun glare (all profiles): soft halo + wide haze, only where the sun is really visible
    vec2 d = (texcoord - frameData.xy) * vec2(viewWidth / viewHeight, 1.0);
    float d2 = dot(d, d);
    c = screen(c, glareColor * (exp2(-d2 * 90.0) * 0.22 + exp2(-d2 * 8.0) * 0.07));

#if DEBUG_VIEW == 1 && defined GODRAYS
    c = vec3(rv.r);
#elif DEBUG_VIEW == 3 && defined VL_ENABLED
    c = vec3(rv.g);
#elif DEBUG_VIEW == 4 && defined BLOOM
    c = blur;
#endif

#ifdef VIGNETTE
    vec2 vd = texcoord - 0.5;
    c *= 1.0 - VIGNETTE_STRENGTH * dot(vd, vd) * 2.0;
#endif
    c += (ign(gl_FragCoord.xy) - 0.5) / 255.0;                // de-banding dither
    gl_FragColor = vec4(c, 1.0);
}
#endif
