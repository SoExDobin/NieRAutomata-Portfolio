#ifndef ENGINE_SHADER_SCREEN_PASS_HLSLI
#define ENGINE_SHADER_SCREEN_PASS_HLSLI

// Full-screen passes Renderer draws on its screen quad (VIBuffer_Rect, VTXTEX): DeferredShader, PostProcessShader and
// BloomShader. ObjectBuffer g_WorldMatrix scales the unit quad to the viewport, ScreenBuffer projects it.
// Also the level fog, applied by both the bloom prefilter and the grade so that the two always match.

#include "EngineShaderMaterial.hlsli"       // constant buffers, PointClampSampler, Node_ReconstructWorldPosition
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

// The level fog (DirectionalLight Fog*): every pixel fades toward the fog color over its distance up to the max
// opacity, and the sky, infinitely far, takes the max opacity, so far buildings and the clouds sink into one tinted
// haze (the amusement park's dusk). Looking toward the sun the fog warms by the sun glow color (a broad lobe, as in
// the original FogLUT's sun spot), so a low sun makes the glowing horizon behind the castle.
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
    // The fog and sun glow colours are authored sRGB (tuned on screen): their sum is decoded once, so the glow
    // brightens the fog as it did on screen (decoding each and adding would dim it).
    return lerp(color, Node_SrgbToLinearHdr(g_Fog.rgb + g_FogParams.yzw * sunGlow), fog);
}

#endif
