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

/// Molded-plastic grain.
/// - amount: peak luminance deviation (0.02–0.05 reads as texture, not noise).
/// - scale: the display scale, so grain sits on device pixels at every density.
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

/// Pebbled leather: small rounded grains separated by soft creases of uneven depth,
/// lit from above like everything else (`Light`). Meant to be barely there.
/// - amount: depth of the creases as luminance (0.02–0.04).
/// - cellSize: average pebble size in points.
/// - scale: display scale, for the fine pixel grain mixed in.
[[ stitchable ]] half4 leather(float2 position, half4 color, float amount, float cellSize, float scale) {
    float2 p = position / cellSize;
    // A smooth warp keeps the pebbles organic instead of a visible cell lattice.
    // (Scaling `p` by a spatially varying factor instead produces concentric rings.)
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

/// Brushed aluminum: fine streaks running along x, each row its own tone,
/// varying slowly along its length the way a brushing pass does.
/// - amount: streak contrast as luminance (0.03–0.07).
/// - scale: display scale; streaks are one device pixel tall.
[[ stitchable ]] half4 brushedMetal(float2 position, half4 color, float amount, float scale) {
    float2 px = floor(position * scale);
    float row = hash21(float2(3.7, px.y));
    float along = px.x * 0.011 + row * 61.0;
    float a = hash21(float2(floor(along), px.y));
    float b = hash21(float2(floor(along) + 1.0, px.y));
    float t = fract(along);
    float streak = mix(a, b, t * t * (3.0 - 2.0 * t));
    // Neighbouring rows are slightly correlated: brushing marks are a few pixels wide.
    float band = hash21(float2(9.1, floor(px.y / 3.0)));
    float speck = hash21(px + 5.0);
    float n = (streak - 0.5) * 0.55 + (band - 0.5) * 0.3 + (speck - 0.5) * 0.15;
    return half4(color.rgb + half3(half(n * amount)) * color.a, color.a);
}
