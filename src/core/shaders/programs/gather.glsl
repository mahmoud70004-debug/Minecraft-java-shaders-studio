/*
 * Harvex Shaders — "gather" pass (composite, 0.5 x 0.5 viewport = 1/4 of the pixels).
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * ONE low-resolution pass does three jobs, so the expensive memory traffic happens once:
 *   R  (colortex1.r)  screen-space sun shafts   — depth-only march towards the sun
 *   G  (colortex1.g)  volumetric light          — shadow-map march through the air
 *   colortex2         2x downsampled HDR colour  — seed of the bloom / depth-of-field chain
 */
#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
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
uniform sampler2D colortex0;
#ifdef VL_ENABLED
uniform sampler2DShadow shadowtex0;
#endif

void main() {
    float jitter = ign(gl_FragCoord.xy);
    float rays = 0.0;
    float vl = 0.0;

#ifdef GODRAYS
    if (lightScreen.z > 0.001) {
        vec2 delta = lightScreen.xy - texcoord;
        float sum = 0.0;
        for (int i = 0; i < GODRAYS_SAMPLES; i++) {
            vec2 p = texcoord + delta * ((float(i) + jitter) / float(GODRAYS_SAMPLES));
            vec2 inside = step(vec2(0.0), p) * step(p, vec2(1.0));
            sum += step(0.99999, texture2D(depthtex1, p).r) * inside.x * inside.y;
        }
        vec2 d = delta * vec2(viewWidth / viewHeight, 1.0);
        rays = sum / float(GODRAYS_SAMPLES) * exp(-dot(d, d) * 1.5) * lightScreen.z;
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
        // shadow space is affine in world space: march linearly between the two endpoints
        float lit = 0.0;
        for (int i = 0; i < VL_SAMPLES; i++) {
            vec3 s = mix(shadowStart, shadowEnd, (float(i) + jitter) / float(VL_SAMPLES));
            lit += shadow2D(shadowtex0, vec3(distortShadow(s.xy), s.z) * 0.5 + 0.5).x;
        }
        vl = lit / float(VL_SAMPLES) * (1.0 - exp(-len * 0.025));
        if (isEyeInWater == 1) vl *= 0.3;
    }
#endif

    vec3 down = vec3(0.0);
#ifdef BLUR_CHAIN
    vec2 t = 1.0 / vec2(viewWidth, viewHeight);
    down = texture2D(colortex0, texcoord + vec2(-t.x, -t.y)).rgb
         + texture2D(colortex0, texcoord + vec2( t.x, -t.y)).rgb
         + texture2D(colortex0, texcoord + vec2(-t.x,  t.y)).rgb
         + texture2D(colortex0, texcoord + vec2( t.x,  t.y)).rgb;
    down = min(down * 0.25, vec3(256.0));     // tame single-pixel fireflies
#endif

    /* RENDERTARGETS: 1,2 */
    gl_FragData[0] = vec4(rays, vl, 0.0, 1.0);
    gl_FragData[1] = vec4(down, 1.0);
}
#endif
