#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Stable per-pixel hash. No time input: grain is a property of the plastic,
// so it must never shimmer while things move over it.
static float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

/// Fine molded-plastic grain.
/// - amount: peak luminance deviation (0.02–0.05 reads as texture, not noise).
/// - scale: the display scale, so grain sits on device pixels at every density.
[[ stitchable ]] half4 grain(float2 position, half4 color, float amount, float scale) {
    float2 pixel = floor(position * scale);
    // Two octaves: a per-pixel speckle and a softer 3-pixel mottle,
    // which is what makes matte plastic read as matte instead of dithered.
    float fine = hash21(pixel) - 0.5;
    float coarse = hash21(floor(pixel / 3.0) + 17.0) - 0.5;
    float n = fine * 0.65 + coarse * 0.35;
    half3 rgb = color.rgb + half3(half(n * amount)) * color.a;
    return half4(rgb, color.a);
}
