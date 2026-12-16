#include "EngineShaderDefine.hlsli"
#include "EngineShaderMaterial.hlsli"
#include "EngineShaderMaterialTexture.hlsli"
#include "EngineShaderVertex.hlsli"

struct VS_OUT
{
    float4 position : SV_POSITION;
    float3 normal : NORMAL;
    float3 tangent : TANGENT;
    float2 texcoord : TEXCOORD0;
};

VS_OUT VS_Main(VTXANIMMESH input)
{
    VS_OUT output;

    const matrix skin = Node_SkinMatrix(input);
    output.position = Node_ObjectToClip(mul(float4(input.position, 1.f), skin));
    output.normal = Node_ObjectToWorldDirection(mul(float4(input.normal, 0.f), skin).xyz);
    output.tangent = Node_ObjectToWorldDirection(mul(float4(input.tangent, 0.f), skin).xyz);
    output.texcoord = input.texcoord;

    return output;
}

PS_GBUFFER_OUT PS_Weapon(VS_OUT input)
{
    const float2 uv = input.texcoord;
    float4 albedo = Node_MaterialBaseColor(uv);
    Node_OpacityClip(albedo.a);
    albedo.a = 1.f;

    const float4 mask = Node_MaterialMaskOrDefault(uv);
    const float3 separated = Node_InvertGreen(mask.rgb);

    float3 normal = Node_MaterialNormal(uv, input.normal, input.tangent);
    normal = Node_AddDetailNormal(normal, uv, mask.a, input.normal, input.tangent);

    SurfaceData surface = Node_DefaultSurface(albedo, normal, input.position.z);
    Node_ApplyMetalRoughness(surface, separated);
    Node_ApplyMaterialAO(surface, separated.b);
    Node_ApplyMaterialParameters(surface);
    return Node_WriteGBuffer(surface);
}

void PS_ShadowDepth(VS_OUT input)
{
    Node_ShadowDepthClip(input.texcoord);
}

technique11 DefaultTechnique
{
    pass WP_PBS
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Weapon();
    }
    pass ShadowCompatible
    {
        SetRasterizerState(RS_ShadowDepth);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_ShadowDepth();
    }
}
