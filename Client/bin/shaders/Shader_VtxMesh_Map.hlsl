#include "EngineShaderDefine.hlsli"
#include "EngineShaderMaterial.hlsli"
#include "EngineShaderMaterialTexture.hlsli"
#include "EngineShaderSceneTexture.hlsli"
#include "EngineShaderVertex.hlsli"

Texture2D g_AlbedoMap2;
Texture2D g_AlbedoMap3;
Texture2D g_NormalMap2;
Texture2D g_NormalMap3;
Texture2DArray g_WaterRippleMap;

struct VS_OUT
{
    float4 position : SV_POSITION;
    float3 normal : NORMAL;
    float3 tangent : TANGENT;
    float2 texcoord : TEXCOORD0;
    float2 texcoord1 : TEXCOORD1;
    float4 color : COLOR;
    float4 clipPosition : TEXCOORD2;    // MAP_WaterBlend: screen position and view depth (w)
    float3 worldPosition : TEXCOORD3;   // MAP_WaterBlend: forward lighting
};

VS_OUT VS_Main(VTXMESH input)
{
    BEGIN_OBJECT_WORLD(input);
    VS_OUT output;
    output.position = Node_ObjectToClip(input.position);
    output.clipPosition = output.position;
    output.worldPosition = mul(float4(input.position, 1.f), OBJECT_WORLD).xyz;
    output.normal = Node_ObjectToWorldDirection(input.normal);
    output.tangent = Node_ObjectToWorldDirection(input.tangent);
    output.texcoord = input.texcoord;
    output.texcoord1 = input.texcoord1;
    output.color = input.color;
    return output;
}

SurfaceData Map_PBS00Surface(VS_OUT input, bool isFrontFace)
{
    const float2 baseUV = Node_MaterialUV(input.texcoord, input.texcoord1);
    const float2 uv = baseUV * g_UVTile;
    float4 albedo = Node_MaterialBaseColor(uv);
    Node_OpacityClip(albedo.a);

    const float4 mask = Node_MaterialMaskOrDefault(uv);
    const float3 separated = Node_InvertGreen(mask.rgb);

    const float3 faceNormal = Node_FrontFaceNormal(input.normal, isFrontFace);
    float3 normal = Node_MaterialNormal(uv, faceNormal, input.tangent);
    normal = Node_AddDetailNormal(normal, baseUV, mask.a, faceNormal, input.tangent);

    SurfaceData surface = Node_DefaultSurface(albedo, normal, input.position.z);
    Node_ApplyMetalRoughness(surface, separated);
    Node_ApplyMaterialAO(surface, separated.b);
    Node_ApplyMaterialParameters(surface);
    return surface;
}

PS_GBUFFER_OUT PS_PBS00(VS_OUT input, bool isFrontFace : SV_IsFrontFace)
{
    SurfaceData surface = Map_PBS00Surface(input, isFrontFace);
    surface.albedo.a = 1.f;
    return Node_WriteGBuffer(surface);
}

PS_GBUFFER_OUT PS_Decal(VS_OUT input, bool isFrontFace : SV_IsFrontFace)
{
    return Node_WriteGBufferAlphaBlend(Map_PBS00Surface(input, isFrontFace));
}

SurfaceData Map_Plt00Surface(VS_OUT input, bool isFrontFace, float upNormalBlend)
{
    const float2 uv = input.texcoord * g_UVTile;
    float4 albedo = Node_MaterialBaseColor(uv);
    Node_OpacityClip(albedo.a);
    albedo.a = 1.f;

    const float3 normal = Node_MaterialNormal(uv, Node_FrontFaceNormal(input.normal, isFrontFace), input.tangent);
    SurfaceData surface = Node_DefaultSurface(albedo, lerp(normal, float3(0.f, 1.f, 0.f), upNormalBlend), input.position.z);
    Node_ApplyMetalRoughness(surface, Node_InvertGreen(Node_MaterialMaskOrDefault(uv).rgb));
    Node_ApplyMaterialParameters(surface);
    return surface;
}

PS_GBUFFER_OUT PS_Plant(VS_OUT input, bool isFrontFace : SV_IsFrontFace)
{
    return Node_WriteGBuffer(Map_Plt00Surface(input, isFrontFace, 0.5f));
}

PS_GBUFFER_OUT PS_Glass(VS_OUT input, bool isFrontFace : SV_IsFrontFace)
{
    return Node_WriteGBuffer(Map_Plt00Surface(input, isFrontFace, 0.f));
}

PS_GBUFFER_OUT PS_PBS10(VS_OUT input, bool isFrontFace : SV_IsFrontFace)
{
    const float2 uv1 = input.texcoord * g_UVTile;
    const float2 uv2 = input.texcoord1 * g_UVTile2;
    const float4 weights = Node_VertexColor(input.color);

    float4 albedo = Node_MaterialBaseColor(uv1);
    float3 normalColor = (g_TextureMask & MATERIAL_TEXTURE_NORMAL) ?
        g_NormalMap.Sample(LinearWrapSampler, uv1).rgb : float3(0.5f, 0.5f, 1.f);
    const float fac1 = Node_HeightBlendFactor(weights.r, albedo.a);
    float layer2Height = 1.f;
    if (Node_IsBound(g_AlbedoMap2))
    {
        const float4 albedo2 = g_AlbedoMap2.Sample(LinearWrapSampler, uv2);
        albedo.rgb = lerp(albedo.rgb, albedo2.rgb, fac1);
        layer2Height = albedo2.a;
        if (Node_IsBound(g_NormalMap2))
            normalColor = lerp(normalColor, g_NormalMap2.Sample(LinearWrapSampler, uv2).rgb, fac1);
    }
    if (Node_IsBound(g_AlbedoMap3))
    {
        const float fac2 = Node_HeightBlendFactor(weights.g, layer2Height);
        albedo.rgb = lerp(albedo.rgb, g_AlbedoMap3.Sample(LinearWrapSampler, uv2).rgb, fac2);
        if (Node_IsBound(g_NormalMap3))
            normalColor = lerp(normalColor, g_NormalMap3.Sample(LinearWrapSampler, uv2).rgb, fac2);
    }
    albedo.a = 1.f;

    const float3 separated = Node_InvertGreen(Node_MaterialMaskOrDefault(uv1).rgb);

    const float3 faceNormal = Node_FrontFaceNormal(input.normal, isFrontFace);
    SurfaceData surface = Node_DefaultSurface(albedo, Node_NormalMap(normalColor, faceNormal, input.tangent), input.position.z);
    Node_ApplyMetalRoughness(surface, separated);
    Node_ApplyMaterialAO(surface, separated.b);
    Node_ApplyMaterialParameters(surface);
    return Node_WriteGBuffer(surface);
}

static const float WATER_RIPPLE_FPS = 15.f;
static const float WATER_RIPPLE_STRENGTH = 0.6f;

float2 Map_WaterRippleSlope(float2 worldXZ, float tile, float2 drift, float phase, uint frames)
{
    const float frame = (g_Time.x + phase) * WATER_RIPPLE_FPS;
    const float first = floor(frame);
    const float2 uv = (worldXZ + drift * g_Time.x) / tile;
    const float3 a = g_WaterRippleMap.Sample(LinearWrapSampler, float3(uv, fmod(first, frames))).rgb;
    const float3 b = g_WaterRippleMap.Sample(LinearWrapSampler, float3(uv, fmod(first + 1.f, frames))).rgb;
    const float3 normal = lerp(a, b, frame - first) * 2.f - 1.f;
    return normal.xy / max(normal.z, 0.2f);
}

SurfaceData Map_WaterSurface(VS_OUT input, bool isFrontFace)
{
    const float2 uv = input.texcoord * g_UVTile;
    float4 albedo = g_BaseColorTint;
    if (Node_IsBound(g_AlbedoMap))
    {
        const float4 first = g_AlbedoMap.Sample(LinearWrapSampler, uv);
        float3 color = first.rgb;
        if (Node_IsBound(g_AlbedoMap2))
            color = lerp(g_AlbedoMap2.Sample(LinearWrapSampler, uv).rgb, first.rgb, first.a);
        albedo.rgb *= color;
    }
    albedo.a = 1.f;

    float3 normal = Node_MaterialNormal(uv, Node_FrontFaceNormal(input.normal, isFrontFace), input.tangent);
    uint rippleWidth, rippleHeight, rippleFrames;
    g_WaterRippleMap.GetDimensions(rippleWidth, rippleHeight, rippleFrames);
    if (rippleFrames > 0)
    {
        const float2 slope = Map_WaterRippleSlope(input.worldPosition.xz, 3.f, float2(0.12f, 0.05f), 0.f, rippleFrames) +
            Map_WaterRippleSlope(input.worldPosition.xz, 7.f, float2(-0.05f, 0.09f), 0.97f, rippleFrames);
        normal = normalize(normal - WATER_RIPPLE_STRENGTH * float3(slope.x, 0.f, slope.y));
    }
    SurfaceData surface = Node_DefaultSurface(albedo, normal, input.position.z);
    surface.metalness = 0.f;
    Node_ApplyMaterialParameters(surface);
    return surface;
}

PS_GBUFFER_OUT PS_Water(VS_OUT input, bool isFrontFace : SV_IsFrontFace)
{
    return Node_WriteGBuffer(Map_WaterSurface(input, isFrontFace));
}

static const float WATER_ABSORPTION = 1.2f;

float4 PS_WaterBlend(VS_OUT input, bool isFrontFace : SV_IsFrontFace) : SV_TARGET0
{
    const SurfaceData surface = Map_WaterSurface(input, isFrontFace);
    const float2 screenUV = Node_ClipToScreenUV(input.clipPosition);
    const float sceneDepth = g_DepthTexture.SampleLevel(PointClampSampler, screenUV, 0).r;
    const float sceneViewZ = Node_ViewDepth(sceneDepth, g_ProjMatrix);
    const float thickness = max(sceneViewZ - input.clipPosition.w, 0.f);

    const float3 toEye = normalize(g_CameraPosition.xyz - input.worldPosition);
    const float fresnel = Node_FresnelSchlick(0.02f, saturate(dot(surface.normal, toEye)));
    const float alpha = saturate(max(1.f - exp(-thickness * WATER_ABSORPTION), fresnel));

    float3 shade, specular;
    Node_DirectionalLight(surface.normal, input.worldPosition, surface.albedo.rgb, surface.metalness,
        surface.roughness, surface.ao, shade, specular);    // material AO only: no SSAO in a forward pass
    return float4(surface.albedo.rgb * shade * alpha + specular, alpha);
}

float4 PS_Emissive(VS_OUT input) : SV_TARGET0
{
    float3 color = g_EmissiveColor.rgb * g_EmissiveIntensity;
    if (Node_IsBound(g_AlbedoMap))
        color *= g_AlbedoMap.Sample(LinearWrapSampler, Node_MaterialUV(input.texcoord, input.texcoord1) * g_UVTile).rgb;
    return float4(color, 1.f);
}

void PS_ShadowDepth(VS_OUT input)
{
    Node_ShadowDepthClip(Node_MaterialUV(input.texcoord, input.texcoord1) * g_UVTile);
}

technique11 DefaultTechnique
{
    pass Default_Pass
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_PBS00();
    }
    pass MAP_PBS00
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_PBS00();
    }
    pass MAP_Plant
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Plant();
    }
    pass MAP_PBS10
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_PBS10();
    }
    pass MAP_Water
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Water();
    }
    pass MAP_WaterBlend
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_PremultipliedAlpha, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_WaterBlend();
    }
    pass MAP_Emissive
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Emissive();
    }
    // Render group DECAL: depth test without write, G-buffer alpha blend.
    pass MAP_Decal
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_GBufferAlphaBlend, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Decal();
    }
    pass ShadowCompatible
    {
        SetRasterizerState(RS_ShadowDepth);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_ShadowDepth();
    }
    pass MAP_Glass
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Glass();
    }
}
