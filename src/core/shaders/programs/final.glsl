/*
 * OptiShade — final: godray colour, eye-adaptation, filmic tonemap, grade, dither.
 * Exposure and godray colour are computed in the VERTEX shader (4 vertices) instead of
 * a luminance-reduction pass: adaptation comes from eyeBrightnessSmooth + the sky model.
 * (c) 2026 Pottsfield Studio. All rights reserved.
 */
#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/edition.glsl"

/*
const int colortex0Format = R11F_G11F_B10F;
const int colortex1Format = R8;
const bool colortex1Clear = false;
const int shadowcolor0Format = R8;
*/

varying vec2 texcoord;
varying vec3 viewVec;
varying vec3 lightDirView;
varying vec3 godColor;
varying float exposure;

#ifdef VSH
#include "/lib/atmosphere.glsl"
#include "/lib/lighting.glsl"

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
    exposure = min(0.55 / pow(lum, 0.62), 4.0) * EXPOSURE;
    if (isEyeInWater == 1) exposure *= 1.4;

    godColor = direct * (GODRAYS_STRENGTH * 0.9) * (1.0 - rainStrength);
}
#endif

#ifdef FSH
#include "/lib/tonemap.glsl"
uniform sampler2D colortex0;
uniform sampler2D colortex1;

void main() {
    vec3 c = texture2D(colortex0, texcoord).rgb;

#ifdef GODRAYS
    vec2 ruv = min(texcoord * 0.5, vec2(0.5) - 1.0 / vec2(viewWidth, viewHeight));
    float r = texture2D(colortex1, ruv).r;
    float k = sat(dot(normalize(viewVec), lightDirView));
    k *= k; k *= k; k *= k;                                   // forward-scattering lobe (^8)
    c += godColor * (r * (0.12 + 1.5 * k));
  #if DEBUG_VIEW == 1
    c = vec3(r) / max(exposure, 1e-4);
  #endif
#endif

    c *= exposure;
    c = tonemapACES(c * GRADE_TINT);
    float l = luma(c);
    c = max(mix(vec3(l), c, SATURATION), 0.0);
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
