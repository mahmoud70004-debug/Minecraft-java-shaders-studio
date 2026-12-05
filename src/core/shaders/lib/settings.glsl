/*
 * Harvex Shaders — user settings (parsed by Iris for the in-game options menu)
 * Copyright (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * Defaults below == the BALANCED profile. Keep shaders.properties profiles in sync.
 */
#ifndef HX_SETTINGS
#define HX_SETTINGS

// ---------------------------------------------------------------- Shadows
#define SHADOWS                    // Realtime sun/moon shadows (disabling removes the whole shadow geometry pass)
const int shadowMapResolution = 1024; // [512 1024 2048]
const float shadowDistance = 32.0; // [24.0 32.0 64.0 96.0]
const float shadowDistanceRenderMul = 1.0; // only chunks inside shadowDistance are drawn into the shadow map
#define SHADOW_COMPAT              // Safe shadow sampling (fixes shadows missing after loading the pack on some phones)
#ifdef SHADOW_COMPAT
const bool shadowHardwareFiltering = false; // plain depth read + compare in the shader: no sampler state to go wrong
const bool shadowtex0Nearest = true;        // depth textures are only filterable with compare mode on GLES
const bool shadowtex1Nearest = true;
#else
const bool shadowHardwareFiltering = true;  // free 2x2 PCF from the GPU's comparison sampler
#endif
const float sunPathRotation = -30.0; // fixed: the CPU sky uniforms in shaders.properties use cos(30 deg)
#define SHADOW_FILTER 1            // [1 2]
#define SHADOW_DISTORT 0.85        // [0.75 0.80 0.85 0.90]
#define PLANT_SHADOWS              // Grass and flowers cast shadows

// ---------------------------------------------------------------- Lighting
#define SUN_STRENGTH 1.0           // [0.50 0.75 1.00 1.25 1.50 2.00]
#define AMBIENT_STRENGTH 1.0       // [0.50 0.75 1.00 1.25 1.50 2.00]
#define TORCH_STRENGTH 1.0         // [0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define EMISSIVE_STRENGTH 3.0      // [1.0 2.0 3.0 4.0 6.0 8.0]
#define MIN_LIGHT 0.006            // [0.000 0.003 0.006 0.010 0.020 0.040]
#define FOLIAGE_GLOW 1.0           // [0.0 0.5 1.0 1.5 2.0 3.0]

// ---------------------------------------------------------------- Atmosphere
#define GODRAYS                    // God rays: shafts from the sun through trees and terrain (1/16 resolution)
#define GODRAYS_SAMPLES 14         // [8 10 12 14 16 20 24]
#define GODRAYS_STRENGTH 1.0       // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define VOLUMETRIC_LIGHT           // Shadow-mapped light shafts in the air (needs Shadows). Quarter resolution.
#define VL_SAMPLES 5               // [3 4 5 6 8 10 12]
#define VL_STRENGTH 1.0            // [0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define FOG_DENSITY 1.0            // [0.0 0.5 1.0 1.5 2.0 3.0]
#define NIGHT_FOG 1.0              // [0.0 0.5 1.0 1.5 2.0]
#define BORDER_FOG                 // Fades chunks into the sky at the render distance edge
#define SUN_SIZE 1.0               // [0.5 1.0 1.5 2.0 3.0]
#define STAR_BRIGHTNESS 1.0        // [0.0 0.5 1.0 1.5 2.0 3.0]
#define MOON_BRIGHTNESS 1.0        // [0.5 0.75 1.0 1.5 2.0]

// ---------------------------------------------------------------- Nature
#define WAVING_PLANTS              // Grass, flowers and crops sway in the wind (vertex only, near-free)
#define WAVING_LEAVES

// ---------------------------------------------------------------- Water
#define WATER_WAVES                // Per-pixel wave normals and reflections
#define WATER_OPACITY 0.60         // [0.30 0.40 0.50 0.60 0.70 0.80 0.90]
#define WAVE_STRENGTH 1.0          // [0.25 0.50 0.75 1.00 1.50 2.00]

// ---------------------------------------------------------------- Camera
#define BLOOM                      // Soft glow (seeded in the 1/16 composite pass)
#define BLOOM_STRENGTH 1.0         // [0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
//#define DOF                      // Gentle depth of field with auto-focus
#define DOF_STRENGTH 1.0           // [0.5 0.75 1.0 1.5 2.0 3.0]
#define EXPOSURE 1.0               // [0.50 0.70 0.85 1.00 1.15 1.30 1.50 2.00]
#define SATURATION 1.0             // [0.0 0.5 0.8 0.9 1.0 1.1 1.2 1.35 1.5]
#define CONTRAST 1.00              // [0.90 0.95 1.00 1.05 1.10 1.15]
#define NIGHT_TINT 1.0             // [0.0 0.5 1.0 1.5 2.0]
#define VIGNETTE                   // Subtle lens vignette
#define VIGNETTE_STRENGTH 0.30     // [0.10 0.20 0.30 0.40 0.50]

// ---------------------------------------------------------------- Debug
#define DEBUG_VIEW 0               // [0 1 2 3 4 5]

// derived
#if defined VOLUMETRIC_LIGHT && defined SHADOWS
    #define VL_ENABLED
#endif
#if defined GODRAYS || defined VL_ENABLED || defined BLOOM || defined DOF
    #define POST_LAYER     // composite + composite1 run (1/16 resolution) and final reads their layer
#endif

#endif
