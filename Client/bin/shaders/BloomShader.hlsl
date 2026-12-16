#include "EngineShaderDefine.hlsli"
#include "EngineShaderMaterial.hlsli"
#include "EngineShaderSceneTexture.hlsli"
#include "EngineShaderScreenPass.hlsli"

texture2D g_Texture;

static const float BLOOM_THRESHOLD = 0.263f; // linear luminance (sRGB 0.55, the value tuned before L7b)
static const float BLOOM_STEP = 4.f;
static const float BLOOM_WEIGHTS[7] = { 0.1585f, 0.1465f, 0.1157f, 0.0781f, 0.0450f, 0.0222f, 0.0093f };

float3 Node_BloomTap(float2 uv, bool prefilter)
{
    const float3 color = g_Texture.Sample(LinearClampSampler, uv).rgb;
    if (!prefilter)
        return color;
    const float3 fogged = Node_ApplyFog(color, uv);
    const float luma = Node_Luminance(fogged);
    float3 bright = fogged * smoothstep(BLOOM_THRESHOLD, 1.f, luma) * g_ColorGrade.w;
    if (g_Glow.x > 0.f)
        bright += g_EmissiveTexture.Sample(LinearClampSampler, uv).rgb * g_Glow.y;
    return bright;
}

float4 PS_Bloom_H(VS_OUT input) : SV_TARGET0
{
    float3 sum = Node_BloomTap(input.texcoord, true) * BLOOM_WEIGHTS[0];
    [unroll] for (int i = 1; i < 7; ++i)
    {
        const float2 offset = float2(i * BLOOM_STEP * g_ScreenTexel.x, 0.f);
        sum += (Node_BloomTap(input.texcoord + offset, true) + Node_BloomTap(input.texcoord - offset, true)) * BLOOM_WEIGHTS[i];
    }
    return float4(sum, 1.f);
}

float4 PS_Bloom_V(VS_OUT input) : SV_TARGET0
{
    float3 sum = Node_BloomTap(input.texcoord, false) * BLOOM_WEIGHTS[0];
    [unroll] for (int i = 1; i < 7; ++i)
    {
        const float2 offset = float2(0.f, i * BLOOM_STEP * g_ScreenTexel.y);
        sum += (Node_BloomTap(input.texcoord + offset, false) + Node_BloomTap(input.texcoord - offset, false)) * BLOOM_WEIGHTS[i];
    }
    return float4(sum, 1.f);
}

// Pass order is BLOOM in Engine_Enum.h.
technique11 DefaultTechnique
{
    pass Horizontal
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_None, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_Bloom_H();
    }

    pass Vertical
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_None, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_Bloom_V();
    }
}
