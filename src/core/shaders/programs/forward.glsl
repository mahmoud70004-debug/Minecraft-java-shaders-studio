/*
 * Harvex Shaders — forward-lit geometry (terrain / entities / hand / translucents).
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * Variant defines (set by the gbuffers_* wrapper):
 *   VSH | FSH
 *   TERRAIN      block geometry (separate AO, block ids, waving)
 *   ENTITY       entities (hurt/flash colour)
 *   HAND         first-person hand (no shadow lookup)
 *   TRANSLUCENT  gbuffers_water: water surfaces + stained glass, ice ... (used together with TERRAIN)
 *   NO_ALPHA_TEST  solid terrain: no discard -> keeps early-Z alive on tile-based mobile GPUs
 *
 * Forward design: no G-buffer, no deferred pass. Each pixel is shaded exactly once
 * and written once (one RGB11F target) — the cheapest possible bandwidth on mobile.
 */
#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/edition.glsl"

#if defined SHADOWS && !defined HAND
    #define RECEIVE_SHADOWS
#endif

varying vec2 texcoord;
varying vec4 tint;        // rgb: linear vertex tint (biome colour), a: vertex alpha
varying vec3 lightAmb;    // ambient sky + torch + min light, AO applied
varying vec3 lightDirect; // sun/moon radiance * N.L, before shadowing
varying vec4 fogData;     // rgb: fog radiance, a: fog amount
varying vec4 misc;        // x: emissive (0 none, 1 masked, 2 full)  y: shadow fade  z: fallback shadow  w: sky light
varying vec3 lightSSS;    // light transmitted through foliage (backlit glow), before shadowing
#ifdef RECEIVE_SHADOWS
varying vec3 shadowClip;
#endif
#ifdef TRANSLUCENT
varying vec3 worldPos;
varying vec3 normalW;
varying vec3 sunDirV;
varying vec3 lightDirV;
varying vec3 directCol;
varying float isWater;
#endif

// =========================================================================== VERTEX
#ifdef VSH
#include "/lib/atmosphere.glsl"
#include "/lib/lighting.glsl"
#include "/lib/fog.glsl"
#include "/lib/shadows.glsl"

#ifdef TERRAIN
attribute vec4 mc_Entity;
attribute vec4 mc_midTexCoord;
#include "/lib/waving.glsl"
#endif

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vec2 lm  = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    lm = sat((lm - 0.03125) * 1.06667);

    vec4 viewPos   = gl_ModelViewMatrix * gl_Vertex;
    vec3 playerPos = mat3(gbufferModelViewInverse) * viewPos.xyz + gbufferModelViewInverse[3].xyz;
    vec3 N = normalize(mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal));

    vec4  col = gl_Color;
    float ao = 1.0;
    float foliage = 0.0;
    float emissive = 0.0;

#ifdef TERRAIN
    ao = col.a;         // separateAo=true puts vanilla AO in vertex alpha
    col.a = 1.0;
    int id = int(mc_Entity.x + 0.5);
    if (id >= 10001 && id <= 10004) foliage = 1.0;
    if (id == 10020) emissive = 1.0;
    if (id == 10021) emissive = 2.0;
  #ifndef TRANSLUCENT
    float isTop = float(gl_MultiTexCoord0.t < mc_midTexCoord.t);
    float amp = waveAmplitude(id, isTop);
    if (amp > 0.0) playerPos += waveOffset(playerPos + cameraPosition, amp) * (0.3 + 0.7 * lm.y);
  #endif
  #ifdef TRANSLUCENT
    isWater = float(id == 10010);
    worldPos = playerPos + cameraPosition;
    normalW  = N;
  #endif
    gl_Position = gl_ProjectionMatrix * (gbufferModelView * vec4(playerPos, 1.0));
#else
    gl_Position = gl_ProjectionMatrix * viewPos;
#endif

    // ---- lighting (per vertex)
    vec3 sunDir, lightDir, direct, ambient;
    frameLights(sunDir, lightDir, direct, ambient);

    float skyLM = lm.y;
    float NdotL = dot(N, lightDir);
    float ndl = foliage > 0.5 ? 0.45 + 0.35 * abs(NdotL) : sat(NdotL);

    float sky2 = skyLM * skyLM;
    vec3 amb = ambient * sky2 * (0.7 + 0.3 * N.y);
    amb += direct * (sky2 * 0.10 * (0.6 - 0.4 * N.y));     // warm bounce light from the sunlit ground
    amb += TORCH_COLOR * (TORCH_STRENGTH * torchCurve(lm.x));
    amb += vec3(MIN_LIGHT) + vec3(0.25) * nightVision;
    lightAmb    = amb * ao;
    float skyGate = smoothstep(0.05, 0.35, skyLM);
    lightDirect = direct * (ndl * skyGate);

    // Foliage translucency: sunlight seen THROUGH leaves and grass when looking towards the sun.
    // Evaluated per vertex (view direction varies slowly across a plant quad).
    lightSSS = vec3(0.0);
    if (foliage > 0.5) {
        float back = sat(dot(normalize(playerPos), lightDir));
        back *= back; back *= back;                              // ^4 forward lobe
        lightSSS = direct * ((back * 2.2 + 0.20) * FOLIAGE_GLOW * skyGate);
    }

    tint = vec4(toLinear(col.rgb), col.a);

    float fade = 1.0;
#ifdef RECEIVE_SHADOWS
    fade = smoothstep(0.75, 0.95, length(playerPos) / shadowDistance);
    shadowClip = shadowClipPos(playerPos, foliage > 0.5 ? lightDir : N);
#endif
    misc = vec4(emissive, fade, smoothstep(0.82, 0.96, skyLM), skyLM);

#ifdef TRANSLUCENT
    sunDirV = sunDir;
    lightDirV = lightDir;
    directCol = direct;
#endif

    computeFog(playerPos, sunDir, ambient, 1.0, fogData.rgb, fogData.a);
}
#endif

// =========================================================================== FRAGMENT
#ifdef FSH
uniform sampler2D gtexture;
uniform float alphaTestRef;
#ifdef ENTITY
uniform vec4 entityColor;
#endif
#include "/lib/shadows.glsl"
#ifdef TRANSLUCENT
#include "/lib/atmosphere.glsl"

vec2 waveGrad(vec2 p, vec2 d, float k, float a, float s, float t) {
    return d * (a * k * cos(dot(d, p) * k + t * s));
}
vec3 waterNormal(vec3 wp) {
    vec2 p = wp.xz;
    float t = frameTimeCounter;
    vec2 g = waveGrad(p, vec2( 0.80,  0.60), 0.90, 0.050, 1.10, t)
           + waveGrad(p, vec2(-0.60,  0.80), 1.70, 0.025, 1.70, t)
           + waveGrad(p, vec2( 0.31, -0.95), 3.10, 0.012, 2.30, t)
           + waveGrad(p, vec2(-0.93, -0.37), 5.30, 0.006, 3.10, t);
    g *= WAVE_STRENGTH;
    return normalize(vec3(-g.x, 1.0, -g.y));
}
#endif

void main() {
    vec4 albedo = texture2D(gtexture, texcoord);
#ifndef NO_ALPHA_TEST
    if (albedo.a < alphaTestRef) discard;
#endif
    albedo.rgb = toLinear(albedo.rgb) * tint.rgb;
    float alpha = albedo.a * tint.a;
#ifdef ENTITY
    albedo.rgb = mix(albedo.rgb, toLinear(entityColor.rgb), entityColor.a);
#endif
#if DEBUG_VIEW == 2
    albedo.rgb = vec3(0.45);
#endif

    float shadow = misc.z;
#ifdef RECEIVE_SHADOWS
    if (misc.y < 0.999 && dot(lightDirect, vec3(1.0)) > 1e-6)
        shadow = mix(sampleShadow(shadowClip), misc.z, misc.y);
#endif

    vec3 color = albedo.rgb * (lightAmb + lightDirect * shadow);
    // transmitted light is filtered twice by the leaf -> deeper, more saturated yellow-green
    color += albedo.rgb * sat(albedo.rgb * 3.5) * lightSSS * shadow;

    if (misc.x > 0.5) {
        float m = misc.x > 1.5 ? 1.0 : smoothstep(0.10, 0.45, max(albedo.r, max(albedo.g, albedo.b)));
        color += albedo.rgb * (m * EMISSIVE_STRENGTH);
    }

#ifdef TRANSLUCENT
    if (isWater > 0.5) {
        vec3 V = normalize(worldPos - cameraPosition);
        vec3 N = normalW;
  #ifdef WATER_WAVES
        if (N.y > 0.5) N = waterNormal(worldPos);
  #endif
        if (isEyeInWater == 1) N = -N;                       // surface seen from below
        float F = 0.02 + 0.98 * pow5(1.0 - sat(dot(N, -V)));
        vec3 R = reflect(V, N);
        R.y = max(R.y, 0.0);
        vec3 refl = skyRadiance(R, sunDirV) * smoothstep(0.40, 0.95, misc.w);
        float sp = sat(dot(R, lightDirV));
        sp *= sp; sp *= sp; sp *= sp; sp *= sp; sp *= sp; sp *= sp; sp *= sp; sp *= sp; // ^256
        vec3 spec = directCol * (sp * 90.0 * shadow);
        vec3 body = albedo.rgb * 0.10 * (lightAmb + lightDirect * shadow);
        color = mix(body, refl, F) + spec;
        alpha = mix(WATER_OPACITY, 1.0, F);
    }
#endif

    color = mix(color, fogData.rgb, fogData.a);

    /* RENDERTARGETS: 0 */
    gl_FragData[0] = vec4(color, alpha);
}
#endif
