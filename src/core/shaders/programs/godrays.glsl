/*
 * OptiShade — sun shafts occlusion mask (composite, run at 0.5x0.5 viewport = 1/4 pixels).
 * Reads ONLY the depth buffer and writes one 8-bit channel; colour is applied in final.
 * (c) 2026 Pottsfield Studio. All rights reserved.
 */
#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"

varying vec2 texcoord;
varying vec3 lightScreen; // xy: sun/moon screen position, z: strength

#ifdef VSH
void main() {
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vec4 c = gbufferProjection * vec4(shadowLightPosition, 1.0);
    float elev = normalize(mat3(gbufferModelViewInverse) * shadowLightPosition).y;
    lightScreen = vec3(c.xy / max(c.w, 1e-4) * 0.5 + 0.5, step(0.0, c.w) * smoothstep(-0.02, 0.10, elev));
}
#endif

#ifdef FSH
uniform sampler2D depthtex1;

void main() {
    float rays = 0.0;
    if (lightScreen.z > 0.001) {
        vec2 delta = lightScreen.xy - texcoord;
        float jitter = ign(gl_FragCoord.xy);
        float sum = 0.0;
        for (int i = 0; i < GODRAYS_SAMPLES; i++) {
            vec2 p = texcoord + delta * ((float(i) + jitter) / float(GODRAYS_SAMPLES));
            vec2 inside = step(vec2(0.0), p) * step(p, vec2(1.0));
            sum += step(0.99999, texture2D(depthtex1, p).r) * inside.x * inside.y;
        }
        vec2 d = delta * vec2(viewWidth / viewHeight, 1.0);
        rays = sum / float(GODRAYS_SAMPLES) * exp(-dot(d, d) * 1.5) * lightScreen.z;
    }
    /* RENDERTARGETS: 1 */
    gl_FragData[0] = vec4(rays, 0.0, 0.0, 1.0);
}
#endif
