//
//  DotroomShaders.metal
//  Dotroom
//
//  Created by Alex Lifa on 10/17/20.
//

#include <metal_stdlib>
#include "DotroomShaderUniforms.h"

using namespace metal;

constant float BayerMatrix[16] = {
    0.0,  8.0,  2.0, 10.0,
   12.0,  4.0, 14.0,  6.0,
    3.0, 11.0,  1.0,  9.0,
   15.0,  7.0, 13.0,  5.0
};

vertex float4 dotroomVertex(uint index [[vertex_id]]) {
    const float2 corners[3] = {float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0)};
    return float4(corners[index], 0.0, 1.0);
}

fragment float4 dotroomFragment(float4 position [[position]],
                                texture2d<float> image [[texture(0)]],
                                constant DotroomShaderUniforms &uniforms [[buffer(0)]]) {
    constexpr sampler imageSampler(coord::normalized, address::clamp_to_edge, filter::linear);
    const float2 imageSize = float2(uniforms.imageWidth, uniforms.imageHeight);
    const float2 relative = position.xy - float2(uniforms.imageX, uniforms.imageY);
    if (any(relative < 0.0) || any(relative >= imageSize)) {
        discard_fragment();
    }

    const float2 uv = relative / imageSize;
    const float4 sample = image.sample(imageSampler, uv);
    const float3 background = float3(0.022, 0.025, 0.032);
    float3 color = mix(background, sample.rgb, sample.a);
    const float split = uniforms.divider * imageSize.x;
    if (relative.x >= split) {
        const float cellSize = uniforms.patternScale * uniforms.backingScale;
        const uint2 cell = uint2(relative / cellSize) % 4u;
        const float threshold = (BayerMatrix[cell.y * 4u + cell.x] + 0.5) / 16.0;
        const float steps = uniforms.levels - 1.0;
        const float3 displayColor = select(12.92 * color, 1.055 * pow(color, float3(1.0 / 2.4)) - 0.055,
                                           color > 0.0031308);
        const float3 quantized = floor(saturate(displayColor) * steps + threshold) / steps;
        color = select(quantized / 12.92, pow((quantized + 0.055) / 1.055, float3(2.4)),
                       quantized > 0.04045);
    }

    if (uniforms.divider <= 0.0 || uniforms.divider >= 1.0) {
        return float4(color, 1.0);
    }

    const float2 handle = float2(relative.x - split, relative.y - imageSize.y / 2.0) / uniforms.backingScale;
    const float distanceToHandle = length(handle);
    const float border = min(abs(handle.x) - 1.5, distanceToHandle - 9.0);
    const float fill = min(abs(handle.x) - 0.5, distanceToHandle - 7.5);
    color = mix(color, float3(0.025), 1.0 - smoothstep(-0.5, 0.5, border));
    color = mix(color, float3(0.92), 1.0 - smoothstep(-0.5, 0.5, fill));
    return float4(color, 1.0);
}
