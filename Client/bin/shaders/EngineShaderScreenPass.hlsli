#ifndef ENGINE_SHADER_SCREEN_PASS_HLSLI
#define ENGINE_SHADER_SCREEN_PASS_HLSLI

#include "EngineShaderMaterial.hlsli"
#include "EngineShaderSceneTexture.hlsli"   // g_DepthTexture

struct VS_IN
{
    float3 position : POSITION;
    float2 texcoord : TEXCOORD0;
};

struct VS_OUT
{
    float4 position : SV_POSITION;
    float2 texcoord : TEXCOORD0;
};

VS_OUT VS_Main(VS_IN input)
{
    VS_OUT output;
    output.position = mul(float4(input.position, 1.f), mul(g_WorldMatrix, g_ScreenProjMatrix));
    output.texcoord = input.texcoord;
    return output;
}

float3 Node_ApplyFog(float3 color, float2 uv)
{
    if (g_Fog.w <= 0.f)
        return color;
    const float depth = g_DepthTexture.Sample(PointClampSampler, uv).r;
    const float3 worldPosition = Node_ReconstructWorldPosition(uv, min(depth, 0.999999f), g_ProjInverseMatrix, g_ViewInverseMatrix);
    const float3 toPixel = worldPosition - g_CameraPosition.xyz;
    const float distance = length(toPixel);
    const float fog = depth < 1.f ? g_Fog.w * (1.f - exp(-distance / g_FogParams.x)) : g_Fog.w;
    const float sunGlow = pow(saturate(dot(toPixel / max(distance, 1e-4f), -normalize(g_LightDir.xyz))), 6.f);
    return lerp(color, Node_SrgbToLinearHdr(g_Fog.rgb + g_FogParams.yzw * sunGlow), fog);
}

#endif
