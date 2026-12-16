#include "EngineShaderDefine.hlsli"
#include "EngineShaderMaterial.hlsli"
#include "EngineShaderSceneTexture.hlsli"
#include "EngineShaderScreenPass.hlsli"

// Screen bloom (Renderer::Render_Bloom, BLOOM passes) into RT_BLOOM_H, then RT_BLOOM, which PostProcessShader
// PS_Grade adds. PostProcessBuffer g_ColorGrade.w is the level's bloom, g_Glow.xy the glow; the fog (Node_ApplyFog)
// needs CameraBuffer, LightBuffer and RT_DEPTH (Renderer::Bind_ForwardLighting). RT_EMISSIVE comes from
// EngineShaderSceneTexture.

texture2D g_Texture;                // pass input: RT_HDR, the HDR scene (Horizontal) or RT_BLOOM_H (Vertical)

// Bloom: the bright parts of the fogged HDR scene (luminance above BLOOM_THRESHOLD, a soft ramp) blurred by a
// 13-tap Gaussian across 4 px steps, horizontally then vertically (about 50 px each way), so lamps, lit windows and
// the glowing sky bleed softly over their edges. The source is fogged like PostProcessShader PS_Grade, so cloud
// highlights the fog hides do not glow through it. The prefilter scales it by g_ColorGrade.w (the level's bloom) and adds the glow
// (RT_EMISSIVE x g_Glow.y) with no threshold; PS_Grade adds the result.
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
    // Glow (machine eyes) blooms whatever its colour: a red eye is too dark in luma to pass the threshold.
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
