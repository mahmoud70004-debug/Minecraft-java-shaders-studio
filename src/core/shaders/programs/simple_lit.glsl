/*
 * OptiShade — light-map lit geometry without normals/shadows:
 * particles (textured / textured_lit), rain & snow (WEATHER), clouds (CLOUDS).
 * (c) 2026 Pottsfield Studio. All rights reserved.
 */
#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"

varying vec2 texcoord;
varying vec4 vColor;   // linear tint + alpha
varying vec3 light;
varying vec4 fogData;

#ifdef VSH
#include "/lib/atmosphere.glsl"
#include "/lib/lighting.glsl"
#include "/lib/fog.glsl"

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vec2 lm  = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    lm = sat((lm - 0.03125) * 1.06667);
    vec4 viewPos   = gl_ModelViewMatrix * gl_Vertex;
    vec3 playerPos = mat3(gbufferModelViewInverse) * viewPos.xyz + gbufferModelViewInverse[3].xyz;
    gl_Position = gl_ProjectionMatrix * viewPos;

    vec3 sunDir, lightDir, direct, ambient;
    frameLights(sunDir, lightDir, direct, ambient);

#ifdef CLOUDS
    vec3 N = normalize(mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal));
    light = ambient * (0.9 + 0.3 * N.y) + direct * (0.35 + 0.65 * sat(dot(N, lightDir)));
    computeFog(playerPos * 0.35, sunDir, ambient, 0.0, fogData.rgb, fogData.a);
#else
    float sky = lm.y * lm.y;
    light = ambient * sky + direct * (0.5 * smoothstep(0.82, 0.96, lm.y))
          + TORCH_COLOR * (TORCH_STRENGTH * torchCurve(lm.x)) + vec3(MIN_LIGHT) + vec3(0.25) * nightVision;
  #ifdef WEATHER
    light *= 0.7;
  #endif
    computeFog(playerPos, sunDir, ambient, 1.0, fogData.rgb, fogData.a);
#endif
    vColor = vec4(toLinear(gl_Color.rgb), gl_Color.a);
}
#endif

#ifdef FSH
uniform sampler2D gtexture;
uniform float alphaTestRef;
void main() {
    vec4 c = texture2D(gtexture, texcoord);
    if (c.a < alphaTestRef) discard;
    vec3 col = toLinear(c.rgb) * vColor.rgb * light;
    col = mix(col, fogData.rgb, fogData.a);
    /* RENDERTARGETS: 0 */
    gl_FragData[0] = vec4(col, c.a * vColor.a);
}
#endif
