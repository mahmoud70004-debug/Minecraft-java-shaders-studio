// OptiShade — wind animation (vertex only). (c) 2026 Pottsfield Studio. All rights reserved.
#ifndef OS_WAVING
#define OS_WAVING

vec3 waveOffset(vec3 worldPos, float amp) {
    float t  = frameTimeCounter * 1.6;
    float ph = dot(worldPos, vec3(0.45, 0.20, 0.35));
    vec2 w = vec2(sin(t + ph), sin(t * 1.27 + ph * 1.31 + 1.7))
           + 0.35 * vec2(sin(t * 2.7 + ph * 2.1), cos(t * 3.1 + ph * 1.7));
    return vec3(w.x, 0.0, w.y) * (amp * 0.055 * (1.0 + rainStrength * 1.5));
}

// Block ids from block.properties:
// 10001 small plants (top sways) | 10002 leaves | 10003 tall plant lower | 10004 tall plant upper
float waveAmplitude(int id, float isTopVertex) {
    float amp = 0.0;
#ifdef WAVING_PLANTS
    if (id == 10001) amp = isTopVertex;
    if (id == 10003) amp = isTopVertex * 0.5;
    if (id == 10004) amp = 0.5 + 0.5 * isTopVertex;
#endif
#ifdef WAVING_LEAVES
    if (id == 10002) amp = 0.30;
#endif
    return amp;
}

#endif
