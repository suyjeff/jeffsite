#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// All textures here are functions of position only, never time: they belong to
// the material, so they must not shimmer while things move over them.

static float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float2 hash22(float2 p) {
    float3 p3 = fract(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

/// Molded-plastic grain on device pixels; `amount` is the peak luminance deviation.
[[ stitchable ]] half4 grain(float2 position, half4 color, float amount, float scale) {
    float2 pixel = floor(position * scale);
    // A per-pixel speckle plus a softer 3-pixel mottle: matte, not dithered.
    float fine = hash21(pixel) - 0.5;
    float coarse = hash21(floor(pixel / 3.0) + 17.0) - 0.5;
    float n = fine * 0.65 + coarse * 0.35;
    half3 rgb = color.rgb + half3(half(n * amount)) * color.a;
    return half4(rgb, color.a);
}

/// Distance to the nearest and second-nearest cell point, and the vector from
/// the nearest point to `p` (Worley / cellular noise).
static float4 cells(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float f1 = 8.0;
    float f2 = 8.0;
    float2 toPixel = float2(0.0);
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            float2 g = float2(float(x), float(y));
            float2 o = 0.15 + 0.7 * hash22(i + g);  // jittered, never touching
            float2 r = g + o - f;                   // pixel → point
            float d = dot(r, r);
            if (d < f1) { f2 = f1; f1 = d; toPixel = -r; }
            else if (d < f2) { f2 = d; }
        }
    }
    return float4(sqrt(f1), sqrt(f2), toPixel);
}

/// Smooth value noise in [0, 1].
static float valueNoise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + float2(1.0, 0.0));
    float c = hash21(i + float2(0.0, 1.0));
    float d = hash21(i + float2(1.0, 1.0));
    return a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y;
}

/// Pebbled leather lit from above, like everything else (`Light`).
/// - amount: crease depth as luminance; cellSize: pebble size in points.
[[ stitchable ]] half4 leather(float2 position, half4 color, float amount, float cellSize, float scale) {
    float2 p = position / cellSize;
    // A smooth warp keeps the pebbles organic (scaling `p` instead draws rings).
    float2 warp = float2(valueNoise(p * 0.31), valueNoise(p * 0.31 + float2(19.7, 7.3))) - 0.5;
    float4 c = cells(p + warp * 0.9);

    float ridge = c.y - c.x;                               // 0 on a crease
    float crease = 1.0 - smoothstep(0.0, 0.42, ridge);     // soft creases
    // Creases are deeper in some places than others, as in real hide.
    float depth = 0.4 + 1.2 * valueNoise(p * 0.55 + float2(40.0, 13.0));
    // Dome shading: the top of each pebble faces the light, its bottom turns away.
    // Screen y grows downward, so a pixel above its cell point has toPixel.y < 0.
    float dome = clamp(-c.w * 1.4, -1.0, 1.0) * (1.0 - crease) * (1.0 - smoothstep(0.2, 1.0, c.x));
    // Leather is tanned unevenly: a faint large-scale mottle.
    float mottle = valueNoise(p * 0.13 + float2(3.1, 5.9)) - 0.5;
    float fine = hash21(floor(position * scale)) - 0.5;

    float lum = -crease * depth * amount + dome * amount * 1.4 + mottle * amount * 0.8 + fine * amount * 0.3;
    return half4(color.rgb + half3(half(lum)) * color.a, color.a);
}
