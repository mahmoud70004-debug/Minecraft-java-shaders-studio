/*
 * Harvex Shaders — final: depth of field, bloom, light shafts, eye adaptation,
 * moonlit colour shift, filmic tonemap, grade, vignette, dither.
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * Exposure, shaft colours, night amount and focus distance are computed in the VERTEX
 * shader (4 vertices) instead of extra reduction passes.
 */
#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/edition.glsl"

/*
const int colortex0Format = R11F_G11F_B10F;
const int colortex1Format = RG8;
const int colortex2Format = R11F_G11F_B10F;
const int colortex3Format = R11F_G11F_B10F;
const int colortex4Format = R11F_G11F_B10F;
const bool colortex1Clear = false;
const bool colortex2Clear = false;
const bool colortex3Clear = false;
const bool colortex4Clear = false;
const int shadowcolor0Format = R8;
const float centerDepthHalflife = 1.5;
*/

varying vec2 texcoord;
varying vec3 viewVec;
varying vec3 lightDirView;
varying vec3 godColor;
varying vec3 vlColor;
varying vec3 frameData;   // x: exposure, y: night amount, z: focus distance (blocks)

#ifdef VSH
#include "/lib/atmosphere.glsl"
#include "/lib/lighting.glsl"
uniform float centerDepthSmooth;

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

    vec3 sunDir, lightDir, direct, ambient;
    frameLights(sunDir, lightDir, direct, ambient);

    float eyeSky   = float(eyeBrightnessSmooth.y) / 240.0;
    float eyeBlock = float(eyeBrightnessSmooth.x) / 240.0;
    float lum = (luma(direct) * 0.5 + luma(ambient)) * eyeSky * eyeSky
              + luma(TORCH_COLOR) * TORCH_STRENGTH * torchCurve(eyeBlock) * 0.5
              + 0.0025;
    float exposure = min(0.55 / pow(lum, 0.62), 4.0);
    float night = sat((log2(exposure) - 0.5) / 1.5) * NIGHT_TINT * 0.75;
    exposure *= EXPOSURE;
    if (isEyeInWater == 1) exposure *= 1.4;

    float clearSky = 1.0 - rainStrength;
    godColor = direct * (GODRAYS_STRENGTH * 0.9 * clearSky);
    vlColor  = direct * (VL_STRENGTH * 0.55 * clearSky) * eyeSky;
    frameData = vec3(exposure, night, linearDepth(centerDepthSmooth));
}
#endif

#ifdef FSH
#include "/lib/tonemap.glsl"
uniform sampler2D colortex0;
#if defined GODRAYS || defined VL_ENABLED
uniform sampler2D colortex1;
#endif
#ifdef BLUR_CHAIN
uniform sampler2D colortex2;
uniform sampler2D colortex3;
#endif
#ifdef BLOOM
uniform sampler2D colortex4;
#endif
#ifdef DOF
uniform sampler2D depthtex0;
#endif

float linearDepthF(float z) {
    vec4 p = gbufferProjectionInverse * vec4(0.0, 0.0, z * 2.0 - 1.0, 1.0);
    return -p.z / p.w;
}

void main() {
    vec3 c = texture2D(colortex0, texcoord).rgb;
    vec2 t = 1.0 / vec2(viewWidth, viewHeight);

#ifdef BLUR_CHAIN
    vec3 b1 = texture2D(colortex2, min(texcoord * 0.5,  vec2(0.5)  - t)).rgb;   // 1/4  pixels
    vec3 b2 = texture2D(colortex3, min(texcoord * 0.25, vec2(0.25) - t)).rgb;   // 1/16 pixels
#endif

#ifdef DOF
    {
        float z = texture2D(depthtex0, texcoord).r;
        float coc = z < 0.56 ? 0.0 : sat(abs(1.0 - frameData.z / linearDepthF(z)) * DOF_STRENGTH * 0.8);
        vec3 dofCol = mix(b1, b2, sat(coc * 2.0 - 1.0));
        c = mix(c, dofCol, sat(coc * 2.0));
    }
#endif

#ifdef BLOOM
    vec3 b3 = texture2D(colortex4, min(texcoord * 0.125, vec2(0.125) - t)).rgb; // 1/64 pixels
    vec3 bloom = b1 * 0.20 + b2 * 0.35 + b3 * 0.45;
    c = mix(c, bloom, 0.07 * BLOOM_STRENGTH);
#endif

#if defined GODRAYS || defined VL_ENABLED
    vec2 rv = texture2D(colortex1, min(texcoord * 0.5, vec2(0.5) - t)).rg;
    float k = sat(dot(normalize(viewVec), lightDirView));
    float k2 = k * k; float k4 = k2 * k2; float k8 = k4 * k4;
  #ifdef GODRAYS
    c += godColor * (rv.r * (0.12 + 1.5 * k8));
  #endif
  #ifdef VL_ENABLED
    c += vlColor * (rv.g * (0.08 + 0.5 * k4 + 2.5 * k8 * k8));
  #endif
#endif

    float exposure = frameData.x;

    // moonlit (scotopic) colour shift — only for dim pixels, torches keep their colour
    float lumE = luma(c) * exposure;
    c = mix(c, vec3(luma(c)) * NIGHT_COLOR, frameData.y * (1.0 - smoothstep(0.25, 1.5, lumE)));

#if DEBUG_VIEW == 1 && defined GODRAYS
    c = vec3(rv.r) / max(exposure, 1e-4);
#elif DEBUG_VIEW == 3 && defined VL_ENABLED
    c = vec3(rv.g) / max(exposure, 1e-4);
#elif DEBUG_VIEW == 4 && defined BLOOM
    c = bloom;
#endif

    c = tonemapACES(c * (exposure * GRADE_TINT));
    float l = luma(c);
    c = max(mix(vec3(l), c, SATURATION * GRADE_SATURATION), 0.0);
    c = sat(mix(vec3(0.5), c, GRADE_CONTRAST));
#ifdef VIGNETTE
    vec2 d = texcoord - 0.5;
    c *= 1.0 - VIGNETTE_STRENGTH * dot(d, d) * 2.0;
#endif
    c = toSRGB(c);
    c += (ign(gl_FragCoord.xy) - 0.5) / 255.0;                // de-banding dither
    gl_FragColor = vec4(c, 1.0);
}
#endif
