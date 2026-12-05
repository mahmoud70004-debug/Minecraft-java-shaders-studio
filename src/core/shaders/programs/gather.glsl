/*
 * Harvex Shaders — "gather" pass (composite, 0.25 x 0.25 viewport = 1/16 of the pixels).
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * Light shafts and glow are very low-frequency, so ONE tiny pass does all of them:
 *   colortex1.r  god rays        — radial march towards the sun over the sky mask (14-20 taps)
 *   colortex1.g  light beams     — shadow-map march through the air (5-8 taps)
 *   colortex2    glow seed       — 8-tap blurred copy of the scene (bloom + depth of field)
 * At 1/16 of the pixels, 20 taps cost about as much as 1.25 full-resolution taps.
 * composite1 (programs/compose.glsl) then blurs + colours everything into ONE layer for final.
 */
#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#ifdef VL_ENABLED
#define SHADOW_TAP
#endif
#include "/lib/shadows.glsl"

varying vec2 texcoord;
varying vec3 lightScreen; // xy: sun/moon screen position, z: strength
#ifdef VL_ENABLED
varying vec3 shadowStart; // shadow-clip position of the camera (constant -> vertex stage)
#endif

#ifdef VSH
void main() {
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vec4 c = gbufferProjection * vec4(shadowLightPosition, 1.0);
    float elev = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition).y;
    lightScreen = vec3(c.xy / max(c.w, 1e-4) * 0.5 + 0.5, step(0.0, c.w) * smoothstep(-0.02, 0.10, elev));
#ifdef VL_ENABLED
    shadowStart = (shadowProjection * (shadowModelView * vec4(gbufferModelViewInverse[3].xyz, 1.0))).xyz;
#endif
}
#endif

#ifdef FSH
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
#if defined BLOOM || defined DOF
uniform sampler2D colortex0;
#endif

void main() {
    float jitter = ign(gl_FragCoord.xy);
    float rays = 0.0;
    float vl = 0.0;

#ifdef GODRAYS
    if (lightScreen.z > 0.001) {
        // GPU Gems 3 style: march from the pixel towards the sun, every sky sample adds light,
        // weighted by how close that sample is to the sun (so shafts radiate FROM the sun) and by decay.
        vec2 aspect = vec2(viewWidth / viewHeight, 1.0);
        vec2 delta = (lightScreen.xy - texcoord) * (0.85 / float(GODRAYS_SAMPLES));
        vec2 p = texcoord + delta * jitter;
        float decay = 1.0, sum = 0.0, wsum = 0.0;
        for (int i = 0; i < GODRAYS_SAMPLES; i++) {
            vec2 inside = step(vec2(0.0), p) * step(p, vec2(1.0));
            float sky = step(0.99999, texture2D(depthtex1, p).r) * inside.x * inside.y;
            vec2 d = (p - lightScreen.xy) * aspect;
            sum  += sky * exp2(-dot(d, d) * 12.0) * decay;
            wsum += decay;
            decay *= 0.94;
            p += delta;
        }
        rays = sum / wsum * lightScreen.z;
    }
#endif

#ifdef VL_ENABLED
    {
        float z = texture2D(depthtex0, texcoord).r;
        vec4 vp = gbufferProjectionInverse * vec4(vec3(texcoord, z) * 2.0 - 1.0, 1.0);
        vec3 rel = mat3(gbufferModelViewInverse) * (vp.xyz / vp.w);   // camera -> pixel
        float dist = length(rel);
        float len = min(dist, shadowDistance);
        vec3 endP = gbufferModelViewInverse[3].xyz + rel * (len / max(dist, 1e-4));
        vec3 shadowEnd = (shadowProjection * (shadowModelView * vec4(endP, 1.0))).xyz;
        // shadow space is affine in world space: march linearly between the two endpoints;
        // samples are packed towards the camera (t^2): near beams are what the eye notices
        float lit = 0.0;
        for (int i = 0; i < VL_SAMPLES; i++) {
            float t = (float(i) + jitter) / float(VL_SAMPLES);
            vec3 s = mix(shadowStart, shadowEnd, t * t);
            lit += shadowTap(vec3(distortShadow(s.xy), s.z) * 0.5 + 0.5) * t;
        }
        vl = lit * (2.0 / float(VL_SAMPLES)) * (1.0 - exp(-len * 0.03));
        if (isEyeInWater == 1) vl *= 0.3;
    }
#endif

    vec3 glow = vec3(0.0);
#if defined BLOOM || defined DOF
    // 8 bilinear taps over an 8x8-pixel footprint around this 4x4 block -> soft, alias-free seed
    vec2 t = 1.0 / vec2(viewWidth, viewHeight);
    glow = texture2D(colortex0, texcoord + t * vec2(-1.0, -1.0)).rgb
         + texture2D(colortex0, texcoord + t * vec2( 1.0, -1.0)).rgb
         + texture2D(colortex0, texcoord + t * vec2(-1.0,  1.0)).rgb
         + texture2D(colortex0, texcoord + t * vec2( 1.0,  1.0)).rgb
         + texture2D(colortex0, texcoord + t * vec2(-3.0,  0.0)).rgb
         + texture2D(colortex0, texcoord + t * vec2( 3.0,  0.0)).rgb
         + texture2D(colortex0, texcoord + t * vec2( 0.0, -3.0)).rgb
         + texture2D(colortex0, texcoord + t * vec2( 0.0,  3.0)).rgb;
    glow *= 0.125;
#endif

    /* RENDERTARGETS: 1,2 */
    gl_FragData[0] = vec4(rays, vl, 0.0, 1.0);
    gl_FragData[1] = vec4(glow, 1.0);
}
#endif
