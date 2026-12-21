#include "EngineShaderDefine.hlsli"
#include "EngineShaderMaterial.hlsli"
#include "EngineShaderMaterialTexture.hlsli"
#include "EngineShaderNoise.hlsli"
#include "EngineShaderVertex.hlsli"

Texture2D g_CurvatureMap;
float4 g_GhostColor = float4(1.f, 1.f, 1.f, 1.f);
float g_GhostAlpha = 1.f;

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

PS_GBUFFER_OUT PS_Main(VS_OUT input)
{
    float4 albedo = Node_MaterialBaseColor(input.texcoord);
    Node_OpacityClip(albedo.a);

    SurfaceData surface = Node_DefaultSurface(albedo, input.normal, input.position.z);
    Node_ApplyNierMask(surface, Node_MaterialMask(input.texcoord).rgb);
    Node_ApplyMaterialParameters(surface);
    return Node_WriteGBuffer(surface);
}

PS_GBUFFER_OUT PS_PBS(VS_OUT input)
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

PS_GBUFFER_OUT PS_Cloth(VS_OUT input, bool isFrontFace : SV_IsFrontFace)
{
    const float2 uv = input.texcoord;
    float4 albedo = Node_MaterialBaseColor(uv);
    Node_OpacityClip(albedo.a);
    albedo.a = 1.f;

    // Two-sided (the skirt and sleeves are open meshes); inner faces use the flipped normal.
    const float3 faceNormal = Node_FrontFaceNormal(input.normal, isFrontFace);
    SurfaceData surface = Node_DefaultSurface(albedo, Node_MaterialNormal(uv, faceNormal, input.tangent), input.position.z);
    if (g_TextureMask & MATERIAL_TEXTURE_ORM)
        Node_ApplyMetalRoughness(surface, Node_InvertGreen(Node_MaterialMask(uv).rgb));
    Node_ApplyMaterialParameters(surface);
    return Node_WriteGBuffer(surface);
}

PS_GBUFFER_OUT PS_Skin(VS_OUT input)
{
    const float2 uv = input.texcoord;
    float4 albedo = Node_MaterialBaseColor(uv);
    Node_OpacityClip(albedo.a);
    albedo.a = 1.f;

    float3 normal = normalize(input.normal);
    if (g_TextureMask & MATERIAL_TEXTURE_NORMAL)
    {
        float3 color = g_NormalMap.Sample(LinearWrapSampler, uv).rgb;
        if (Node_IsBound(g_DetailNormalMap))
            color = lerp(g_DetailNormalMap.Sample(LinearWrapSampler, uv * g_DetailNormalTile).rgb, color, g_DetailNormalWeight);
        normal = Node_NormalMap(color, input.normal, input.tangent);
    }

    SurfaceData surface = Node_DefaultSurface(albedo, normal, input.position.z);
    if (g_TextureMask & MATERIAL_TEXTURE_ORM)
        Node_ApplyMetalRoughness(surface, Node_InvertGreen(Node_MaterialMask(uv).rgb));
    Node_ApplyMaterialParameters(surface);

    float subsurface = 0.f;
    if (Node_IsBound(g_CurvatureMap))
    {
        const float3 curvature = g_CurvatureMap.Sample(LinearWrapSampler, uv).rgb;
        subsurface = curvature.r * curvature.g;
    }

    PS_GBUFFER_OUT output = Node_WriteGBuffer(surface);
    output.material.a = subsurface;
    return output;
}

PS_GBUFFER_OUT PS_Hair(VS_OUT input)
{
    const float2 uv = input.texcoord;
    float4 albedo = Node_MaterialBaseColor(uv);
    Node_OpacityClip(albedo.a);
    albedo.a = 1.f;

    const float3 faceNormal = Node_TwoSidedNormal(input.normal);
    SurfaceData surface = Node_DefaultSurface(albedo, Node_MaterialNormal(uv, faceNormal, input.tangent), input.position.z);
    if (g_TextureMask & MATERIAL_TEXTURE_ORM)
        surface.metalness = Node_MaterialMask(uv).r;
    surface.roughness = 0.5f;
    Node_ApplyMaterialParameters(surface);
    return Node_WriteGBuffer(surface);
}

PS_GBUFFER_OUT PS_Eye(VS_OUT input)
{
    const float2 uv = input.texcoord;
    float4 albedo = Node_MaterialBaseColor(uv);
    Node_OpacityClip(albedo.a);
    albedo.a = 1.f;

    SurfaceData surface = Node_DefaultSurface(albedo, Node_MaterialNormal(uv, input.normal, input.tangent), input.position.z);
    if (g_TextureMask & MATERIAL_TEXTURE_ORM)
        Node_ApplyMetalRoughness(surface, Node_InvertGreen(Node_MaterialMask(uv).rgb));
    Node_ApplyMaterialParameters(surface);
    return Node_WriteGBuffer(surface);
}

PS_GBUFFER_OUT PS_Multiply(VS_OUT input)
{
    const float4 albedo = g_AlbedoMap.Sample(LinearWrapSampler, input.texcoord) * g_BaseColorTint;
    return Node_WriteGBufferMultiply(albedo.rgb, albedo.a * g_Intensity);
}

void PS_ShadowDepth(VS_OUT input)
{
    Node_ShadowDepthClip(input.texcoord);
}

float4 PS_Ghost(VS_OUT input) : SV_TARGET0
{
    const float4 albedo = Node_MaterialBaseColor(input.texcoord);
    Node_OpacityClip(albedo.a);
    const float alpha = saturate(albedo.a * g_GhostColor.a * g_GhostAlpha);
    clip(alpha - 0.01f);
    const float detail = Node_Luminance(albedo.rgb);
    const float3 color = g_GhostColor.rgb * lerp(0.85f, 1.f, saturate(detail));
    return Node_EffectToLinear(float4(color, alpha));
}

float g_ShatterTime;
float g_ShatterDuration;
float3 g_ShatterCenter;
uint g_ShatterSeed;
float4 g_PartCenters[256];      // Model::Get_MeshPartCenters, palette order

static const float ShatterDissolveStart = 0.6f;   // share of g_ShatterDuration
static const float ShatterEdgeWidth = 0.05f;    // noise above the line that glows hot
static const float3 ShatterEdgeColor = float3(1.f, 0.6f, 0.25f);
static const float ShatterGroundOffset = 1.f;  // g_ShatterCenter is this far above the feet
static const float ShatterFriction = 6.f;      // m/s^2 slowing a landed part's slide

struct VS_SHATTER_OUT
{
    float3 position : POSITION;     // world, frozen pose
    float3 normal : NORMAL;
    float3 tangent : TANGENT;
    float2 texcoord : TEXCOORD0;
    nointerpolation uint part : TEXCOORD1;
};

struct GS_SHATTER_OUT
{
    float4 position : SV_POSITION;
    float3 normal : NORMAL;
    float3 tangent : TANGENT;
    float2 texcoord : TEXCOORD0;
    float dissolve : TEXCOORD1;     // 0 whole .. 1 gone
};

VS_SHATTER_OUT VS_Shatter(VTXANIMMESH input)
{
    VS_SHATTER_OUT output;

    float4 weights = input.blendWeight;
    weights.w = 1.f - (weights.x + weights.y + weights.z);
    uint part = input.blendIndex.x;
    float heaviest = weights.x;
    if (weights.y > heaviest) { heaviest = weights.y; part = input.blendIndex.y; }
    if (weights.z > heaviest) { heaviest = weights.z; part = input.blendIndex.z; }
    if (weights.w > heaviest) { heaviest = weights.w; part = input.blendIndex.w; }

    const matrix skin = Node_SkinMatrix(input);
    output.position = mul(mul(float4(input.position, 1.f), skin), g_WorldMatrix).xyz;
    output.normal = Node_ObjectToWorldDirection(mul(float4(input.normal, 0.f), skin).xyz);
    output.tangent = Node_ObjectToWorldDirection(mul(float4(input.tangent, 0.f), skin).xyz);
    output.texcoord = input.texcoord;
    output.part = part;
    return output;
}

[maxvertexcount(3)]
void GS_Shatter(triangle VS_SHATTER_OUT input[3], inout TriangleStream<GS_SHATTER_OUT> stream)
{
    const uint part = (input[1].part == input[2].part) ? input[1].part : input[0].part;
    const float3 pivot = mul(mul(float4(g_PartCenters[part].xyz, 1.f), g_BoneMatrices[part]), g_WorldMatrix).xyz;

    const uint seed = (g_ShatterSeed * 512u + part) * 3u;
    const float3 random = float3(Node_HashUint(seed), Node_HashUint(seed + 1u), Node_HashUint(seed + 2u));

    const float t = g_ShatterTime;
    float3 outward = pivot - g_ShatterCenter;
    outward.y = 0.f;
    outward = dot(outward, outward) > 1e-6f ? normalize(outward) : float3(1.f, 0.f, 0.f);
    const float3 velocity = normalize(outward + (random - 0.5f) * 0.9f + float3(0.f, 1.1f, 0.f)) * lerp(3.f, 7.f, random.x);
    const float ground = g_ShatterCenter.y - ShatterGroundOffset + 0.05f;
    const float drop = max(pivot.y - ground, 0.f);
    const float landing = (velocity.y + sqrt(velocity.y * velocity.y + 19.6f * drop)) / 9.8f;
    const float flight = min(t, landing);
    float3 offset = velocity * flight + float3(0.f, -4.9f, 0.f) * flight * flight;
    const float glide = length(velocity.xz);
    const float slide = min(max(t - landing, 0.f), glide / ShatterFriction);
    if (glide > 1e-4f)
        offset.xz += velocity.xz / glide * (glide * slide - 0.5f * ShatterFriction * slide * slide);
    offset.y = max(offset.y, ground - pivot.y);

    const float3 axis = normalize(random * 2.f - 1.f + 0.001f);
    const float angle = lerp(4.f, 12.f, random.y) * flight;
    // Each part starts dissolving up to 0.15 of the lifetime after the first.
    const float dissolveFrom = ShatterDissolveStart + random.z * 0.15f;
    const float dissolve = saturate((t / g_ShatterDuration - dissolveFrom) / (1.f - dissolveFrom - 0.02f));

    const matrix viewProj = mul(g_ViewMatrix, g_ProjMatrix);
    [unroll]
    for (uint i = 0; i < 3; ++i)
    {
        GS_SHATTER_OUT output;
        const float3 world = pivot + offset + Node_RotateAxis(input[i].position - pivot, axis, angle);
        output.position = mul(float4(world, 1.f), viewProj);
        output.normal = normalize(Node_RotateAxis(input[i].normal, axis, angle));
        output.tangent = normalize(Node_RotateAxis(input[i].tangent, axis, angle));
        output.texcoord = input[i].texcoord;
        output.dissolve = dissolve;
        stream.Append(output);
    }
}

float g_CrackProgress;
float g_CrackTime;

static const float CrackCellsPerUV = 10.f;
static const float CrackWidth = 0.03f;
static const float CrackCoverage = 0.35f;   // at most this share of the cells ever lights up
static const float3 CrackCoreColor = float3(2.4f, 1.9f, 1.f);
static const float3 CrackGlowColor = float3(1.4f, 0.5f, 0.12f);

float4 PS_Crack(VS_OUT input) : SV_TARGET0
{
    float2 cellId;
    const float edge = Node_VoronoiEdge(input.texcoord * CrackCellsPerUV, cellId);
    const float2 random = Node_Hash22(cellId + 17.f);

    const float reveal = saturate((g_CrackProgress * CrackCoverage - random.x) * 12.f);
    const float core = 1.f - smoothstep(0.f, CrackWidth, edge);
    const float glow = 1.f - smoothstep(0.f, CrackWidth * 4.f, edge);
    const float flicker = 0.75f + 0.25f * sin(g_CrackTime * 37.f + random.y * TWO_PI);

    const float3 color = (CrackCoreColor * core + CrackGlowColor * glow * 0.3f) * reveal * flicker;
    clip(dot(color, 1.f) - 0.01f);
    return Node_EffectToLinear(float4(color, 0.f));
}

float g_BurnProgress;

static const float BurnNoisePerUV = 9.f;       // base noise cells per texture-space unit
static const float BurnCharWidth = 0.08f;      // noise above the line that is charred
static const float BurnEdgeWidth = 0.035f;     // noise above the line that glows
static const float3 BurnEdgeColor = float3(3.2f, 1.1f, 0.25f);

float Burn_Noise(float2 uv)
{
    return g_NoiseTexture2D.SampleLevel(LinearWrapSampler, uv * (BurnNoisePerUV / 8.f), 0.f).g;
}

// How far the noise is above the burn line: < 0 is burnt away.
float Burn_Remain(float2 uv)
{
    return Burn_Noise(uv) - lerp(-BurnCharWidth, 1.f + BurnEdgeWidth, g_BurnProgress);
}

PS_GBUFFER_OUT PS_Burn(VS_OUT input, bool isFrontFace : SV_IsFrontFace)
{
    const float2 uv = input.texcoord;
    const float remain = Burn_Remain(uv);
    clip(remain);

    float4 albedo = Node_MaterialBaseColor(uv);
    Node_OpacityClip(albedo.a);
    albedo.a = 1.f;

    const float4 mask = Node_MaterialMaskOrDefault(uv);
    const float3 separated = Node_InvertGreen(mask.rgb);
    albedo.rgb *= smoothstep(0.f, BurnCharWidth, remain);

    const float3 faceNormal = Node_FrontFaceNormal(input.normal, isFrontFace);
    float3 normal = Node_MaterialNormal(uv, faceNormal, input.tangent);
    normal = Node_AddDetailNormal(normal, uv, mask.a, faceNormal, input.tangent);

    SurfaceData surface = Node_DefaultSurface(albedo, normal, input.position.z);
    Node_ApplyMetalRoughness(surface, separated);
    Node_ApplyMaterialAO(surface, separated.b);
    Node_ApplyMaterialParameters(surface);
    return Node_WriteGBuffer(surface);
}

float4 PS_BurnEdge(VS_OUT input) : SV_TARGET0
{
    Node_OpacityClip(Node_MaterialBaseColor(input.texcoord).a);     // no edge over the cloth's cut-out holes
    const float remain = Burn_Remain(input.texcoord);
    clip(remain);
    const float glow = 1.f - smoothstep(0.f, BurnEdgeWidth, remain);
    clip(glow - 0.01f);
    return Node_EffectToLinear(float4(BurnEdgeColor * glow, 1.f));
}

PS_GBUFFER_OUT PS_Shatter(GS_SHATTER_OUT input)
{
    // The Burn noise eats the part away; the band about to go glows hot.
    const float remain = Burn_Noise(input.texcoord) - lerp(-ShatterEdgeWidth, 1.f + ShatterEdgeWidth, input.dissolve);
    clip(remain);

    float4 albedo = Node_MaterialBaseColor(input.texcoord);
    Node_OpacityClip(albedo.a);
    if (input.dissolve > 0.f && remain < ShatterEdgeWidth)
        albedo.rgb = ShatterEdgeColor;

    SurfaceData surface = Node_DefaultSurface(albedo, input.normal, input.position.z);
    Node_ApplyNierMask(surface, Node_MaterialMask(input.texcoord).rgb);
    Node_ApplyMaterialParameters(surface);
    return Node_WriteGBuffer(surface);
}

float4 g_EyeColor;

float4 PS_EmEye(VS_OUT input) : SV_TARGET0
{
    if (!(g_TextureMask & MATERIAL_TEXTURE_EMISSIVE))
        discard;
    const float mask = g_EmissiveMap.Sample(LinearClampSampler, input.texcoord).r;
    clip(mask - 0.004f);
    return Node_EffectToLinear(float4(g_EyeColor.rgb * mask, 1.f));
}

technique11 DefaultTechnique
{
    pass Default_Pass
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Main();
    }
    pass AlphaBlend
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_AlphaBlend, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Main();
    }
    pass ShadowCompatible
    {
        SetRasterizerState(RS_ShadowDepth);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_ShadowDepth();
    }
    pass PL_PBS
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_PBS();
    }
    pass PL_Cloth
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Cloth();
    }
    pass PL_Skin
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Skin();
    }
    pass PL_Hair
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Hair();
    }
    pass PL_Eye
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Eye();
    }
    pass PL_Multiply
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_GBufferMultiply, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Multiply();
    }
    pass PL_PBS20
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Eye();
    }
    pass PL_A2_Skin
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Skin();
    }
    pass PL_Ghost
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_AlphaBlend, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Ghost();
    }
    pass Shatter
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Shatter();
        GeometryShader = compile gs_5_0 GS_Shatter();
        PixelShader = compile ps_5_0 PS_Shatter();
    }
    pass Crack
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Crack();
    }
    pass EM_Eye
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_EmEye();
    }
    pass Burn
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Burn();
    }
    pass BurnEdge
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_BurnEdge();
    }
}
