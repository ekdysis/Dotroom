//
//  DotroomShaders.metal
//  Dotroom
//
//  Created by Alex Lifa on 10/17/20.
//

#include <metal_stdlib>
#include "DotroomShaderUniforms.h"

using namespace metal;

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
    return float4(mix(background, sample.rgb, sample.a), 1.0);
}
