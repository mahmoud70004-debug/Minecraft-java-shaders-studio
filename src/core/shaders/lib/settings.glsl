/*
 * OptiShade — user settings (parsed by Iris for the in-game options menu)
 * Copyright (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * Defaults below == the BALANCED profile. Keep shaders.properties profiles in sync.
 */
#ifndef OS_SETTINGS
#define OS_SETTINGS

// ---------------------------------------------------------------- Shadows
#define SHADOWS                    // Realtime sun/moon shadows (disabling removes the whole shadow geometry pass)
const int shadowMapResolution = 1024; // [512 768 1024 1536 2048]
const float shadowDistance = 48.0; // [32.0 48.0 64.0 80.0 96.0 128.0]
const float shadowDistanceRenderMul = 1.0; // only chunks inside shadowDistance are drawn into the shadow map
const bool shadowHardwareFiltering = true;  // free 2x2 PCF from the GPU's comparison sampler
const float sunPathRotation = -30.0; // [-45.0 -40.0 -35.0 -30.0 -25.0 -20.0 -15.0 -10.0 -5.0 0.0 5.0 10.0 15.0 20.0 25.0 30.0 35.0 40.0 45.0]
#define SHADOW_FILTER 1            // [1 2]
#define SHADOW_DISTORT 0.85        // [0.75 0.80 0.85 0.90]

// ---------------------------------------------------------------- Lighting
#define SUN_STRENGTH 1.0           // [0.50 0.75 1.00 1.25 1.50 2.00]
#define AMBIENT_STRENGTH 1.0       // [0.50 0.75 1.00 1.25 1.50 2.00]
#define TORCH_STRENGTH 1.0         // [0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define EMISSIVE_STRENGTH 3.0      // [1.0 2.0 3.0 4.0 6.0 8.0]
#define MIN_LIGHT 0.006            // [0.000 0.003 0.006 0.010 0.020 0.040]

// ---------------------------------------------------------------- Atmosphere
#define GODRAYS                    // Screen-space sun shafts, rendered at quarter resolution
#define GODRAYS_SAMPLES 6          // [4 6 8 12 16]
#define GODRAYS_STRENGTH 1.0       // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define FOG_DENSITY 1.0            // [0.0 0.5 1.0 1.5 2.0 3.0]
#define BORDER_FOG                 // Fades chunks into the sky at the render distance edge
#define SUN_SIZE 1.0               // [0.5 1.0 1.5 2.0 3.0]
#define STAR_BRIGHTNESS 1.0        // [0.0 0.5 1.0 2.0 3.0]

// ---------------------------------------------------------------- Nature
#define WAVING_PLANTS              // Grass, flowers and crops sway in the wind (vertex only, near-free)
#define WAVING_LEAVES

// ---------------------------------------------------------------- Water
#define WATER_WAVES                // Per-pixel wave normals and reflections
#define WATER_OPACITY 0.60         // [0.30 0.40 0.50 0.60 0.70 0.80 0.90]
#define WAVE_STRENGTH 1.0          // [0.25 0.50 0.75 1.00 1.50 2.00]

// ---------------------------------------------------------------- Camera
#define EXPOSURE 1.0               // [0.50 0.70 0.85 1.00 1.15 1.30 1.50 2.00]
#define SATURATION 1.0             // [0.0 0.5 0.8 0.9 1.0 1.1 1.2 1.35 1.5]
#define VIGNETTE                   // Subtle lens vignette
#define VIGNETTE_STRENGTH 0.30     // [0.10 0.20 0.30 0.40 0.50]

// ---------------------------------------------------------------- Debug
#define DEBUG_VIEW 0               // [0 1 2]

#endif
