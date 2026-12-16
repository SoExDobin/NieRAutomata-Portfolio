#ifndef ENGINE_SHADER_MATERIAL_HLSLI
#define ENGINE_SHADER_MATERIAL_HLSLI

#include "EngineShaderConstantBuffer.hlsli"
#include "EngineShaderDefine.hlsli"     // ShadowSampler
#include "EngineShaderCommon.hlsli"     // PI, Node_SrgbToLinear, Node_ReconstructWorldPosition

#define MATERIAL_TEXTURE_NORMAL (1u << 1)
#define MATERIAL_TEXTURE_ORM (1u << 2)
#define MATERIAL_TEXTURE_EMISSIVE (1u << 3)

#define MATERIAL_FLAG_METALLIC_OVERRIDE (1u << 0)
#define MATERIAL_FLAG_ROUGHNESS_OVERRIDE (1u << 1)
#define MATERIAL_FLAG_MASK_SRGB (1u << 2)
#define MATERIAL_FLAG_UV2 (1u << 3)
#define MATERIAL_FLAG_UNPREMULTIPLY_ALPHA (1u << 4)

#define MATERIAL_DEFAULT_MASK float4(0.f, 0.f, 1.f, 0.f)

float4 Node_UnpremultiplyAlpha(float4 color)
{
    if (color.a > 0.0001f)
        color.rgb = saturate(color.rgb / color.a);
    return color;
}

float4 Node_VertexColor(float4 color)
{
    return float4(Node_SrgbToLinear(color.rgb), color.a);
}

struct SurfaceData
{
    float4 albedo;
    float3 normal;      // world space, unit length
    float metalness;
    float roughness;
    float ao;
    float depth;        // SV_POSITION.z of the pixel (clip z / w)
};

struct PS_GBUFFER_OUT
{
    float4 diffuse : SV_TARGET0;
    float4 normal : SV_TARGET1;
    float4 material : SV_TARGET2;
    float depth : SV_TARGET3;
};

// ---- Surface nodes (G-buffer write) ----

// Blender "Invert Green" group: NieR stores gloss in G, the BSDF wants roughness.
float3 Node_InvertGreen(float3 color)
{
    return float3(color.r, 1.f - color.g, color.b);
}

#ifndef NORMAL_MAP_GREEN_SIGN
#define NORMAL_MAP_GREEN_SIGN 1.f
#endif

bool Node_IsBound(Texture2D map)
{
    uint width, height;
    map.GetDimensions(width, height);
    return width > 0;
}

// Blender "Binarize (Float)" group: 1 when value > 0.5. NieR g_1BitMask alpha test.
float Node_Binarize(float value)
{
    return value > 0.5f ? 1.f : 0.f;
}

float3 Node_DecodeNormal(float3 color)
{
    float3 tangentNormal = color * 2.f - 1.f;
    tangentNormal.y *= NORMAL_MAP_GREEN_SIGN;
    tangentNormal.xy *= g_NormalStrength;
    return tangentNormal;
}

float Node_HeightBlendFactor(float vertexWeight, float layerHeight)
{
    return saturate((vertexWeight - layerHeight) / 0.001f);
}

void Node_OpacityClip(float alpha)
{
    clip(alpha - g_OpacityMaskClipValue);
}

float3 Node_TangentToWorld(float3 tangentNormal, float3 worldNormal, float3 worldTangent)
{
    const float3 N = normalize(worldNormal);
    const float3 T = normalize(worldTangent - N * dot(worldTangent, N));
    const float3 B = cross(N, T);
    return normalize(tangentNormal.x * T + tangentNormal.y * B + tangentNormal.z * N);
}

float3 Node_TwoSidedNormal(float3 worldNormal)
{
    const float3 cameraForward = float3(g_ViewMatrix._13, g_ViewMatrix._23, g_ViewMatrix._33);
    return dot(worldNormal, cameraForward) > 0.f ? -worldNormal : worldNormal;
}

float3 Node_FrontFaceNormal(float3 worldNormal, bool isFrontFace)
{
    return isFrontFace ? worldNormal : -worldNormal;
}

// Blender "Normal Map" node (Tangent Space): normal map texel -> world normal.
float3 Node_NormalMap(float3 color, float3 worldNormal, float3 worldTangent)
{
    return Node_TangentToWorld(Node_DecodeNormal(color), worldNormal, worldTangent);
}

// A surface with no mask texture: non-metal, fully rough, no occlusion.
SurfaceData Node_DefaultSurface(float4 albedo, float3 worldNormal, float depth)
{
    SurfaceData surface;
    surface.albedo = albedo;
    surface.normal = normalize(worldNormal);
    surface.metalness = 0.f;
    surface.roughness = 1.f;
    surface.ao = 1.f;
    surface.depth = depth;
    return surface;
}

void Node_ApplyMaterialAO(inout SurfaceData surface, float occlusion)
{
    surface.ao = saturate(lerp(1.f, occlusion, g_AoScale));
}

void Node_ApplyNierMask(inout SurfaceData surface, float3 mask)
{
    if (g_TextureMask & MATERIAL_TEXTURE_ORM)
    {
        const float3 separated = Node_InvertGreen(mask);
        surface.metalness = separated.r;
        surface.roughness = separated.g;
        Node_ApplyMaterialAO(surface, separated.b);
    }
}

void Node_ApplyMetalRoughness(inout SurfaceData surface, float3 separated)
{
    surface.metalness = separated.r;
    surface.roughness = separated.g;
}

void Node_ApplyMaterialParameters(inout SurfaceData surface)
{
    surface.metalness = saturate(surface.metalness * g_MetalnessScale);
    surface.roughness = saturate(surface.roughness * g_RoughnessScale);
    if (g_MaterialFlags & MATERIAL_FLAG_METALLIC_OVERRIDE)
        surface.metalness = saturate(g_Metallic);
    if (g_MaterialFlags & MATERIAL_FLAG_ROUGHNESS_OVERRIDE)
        surface.roughness = saturate(g_Roughness);
}

PS_GBUFFER_OUT Node_WriteGBuffer(SurfaceData surface)
{
    PS_GBUFFER_OUT output;
    output.diffuse = surface.albedo;
    output.normal = float4(surface.normal * 0.5f + 0.5f, 1.f);
    output.material = float4(surface.metalness, surface.roughness, surface.ao, 1.f);
    output.depth = surface.depth;
    return output;
}

PS_GBUFFER_OUT Node_WriteGBufferAlphaBlend(SurfaceData surface)
{
    PS_GBUFFER_OUT output = Node_WriteGBuffer(surface);
    const float alpha = saturate(surface.albedo.a);
    output.diffuse.a = alpha;
    output.normal.a = alpha;
    output.material.a = alpha;
    return output;
}

PS_GBUFFER_OUT Node_WriteGBufferMultiply(float3 color, float weight)
{
    PS_GBUFFER_OUT output = (PS_GBUFFER_OUT)0;
    output.diffuse = float4(lerp(float3(1.f, 1.f, 1.f), color, saturate(weight)), 1.f);
    return output;
}

static const float DIELECTRIC_F0 = 0.04f;
static const float MIN_ROUGHNESS = 0.045f;

// ---- 1. Light: direction, radiance and visibility at the surface ----

struct LightSample
{
    float3 toLight;     // unit, surface -> light
    float3 diffuse;
    float3 specular;
                        // to its diffuse color, it stays separate only because LightDesc has it)
    float visibility;   // shadow: 1 lit, 0 shadowed
};

static const float POINT_FALLOFF = 3.f;

float Node_PointAttenuation(float distance, float range)
{
    const float ratio = distance / range;
    const float window = saturate(1.f - ratio * ratio * ratio * ratio);
    return window * window / (1.f + POINT_FALLOFF * ratio * ratio);
}

float Node_SpotCone(float3 fromLight, float3 spotDirection, float cosOuter, float cosInner)
{
    return smoothstep(cosOuter, cosInner, dot(fromLight, spotDirection));
}

float Node_HenyeyGreenstein(float cosTheta, float g)
{
    return (1.f - g * g) / (4.f * PI * pow(max(1.f + g * g - 2.f * g * cosTheta, 1e-4f), 1.5f));
}

Texture2DArray g_ShadowTexture;
Texture2D g_BakedShadowTexture;

float Node_CascadeShadow(uint cascade, float3 worldPosition, float3 normal)
{
    const float4x4 toShadow = g_ShadowMatrices[cascade];
    const float texelWorld = g_ShadowParams.z / length(float3(toShadow._11, toShadow._21, toShadow._31));
    const float3 shadowPosition = mul(float4(worldPosition + normal * texelWorld * 1.5f, 1.f), toShadow).xyz;
    const float compareDepth = shadowPosition.z - g_ShadowParams.y * length(float3(toShadow._13, toShadow._23, toShadow._33));
    float lit = 0.f;
    [unroll] for (int y = -1; y <= 1; ++y)
        [unroll] for (int x = -1; x <= 1; ++x)
            lit += g_ShadowTexture.SampleCmpLevelZero(ShadowSampler,
                float3(shadowPosition.xy + float2(x, y) * g_ShadowParams.z, cascade), compareDepth);
    return lit / 9.f;
}

// Dynamic cascade covering this view depth: 0..1, or 2 past the dynamic shadow distance.
uint Node_ShadowCascade(float viewDepth)
{
    uint cascade = 0;
    if (viewDepth >= g_ShadowSplits.x) cascade = 1;
    if (viewDepth >= g_ShadowSplits.y) cascade = 2;
    return cascade;
}

float Node_BakedShadow(float3 worldPosition, float3 normal)
{
    if (g_BakedShadowParams.x <= 0.f)
        return 1.f;
    const float3 shadowPosition = mul(float4(worldPosition + normal * g_BakedShadowParams.w * 1.5f, 1.f), g_BakedShadowMatrix).xyz;
    if (any(shadowPosition.xy < 0.f) || any(shadowPosition.xy > 1.f))
        return 1.f;
    const float compareDepth = shadowPosition.z - g_BakedShadowParams.y;
    float lit = 0.f;
    [unroll] for (int y = -1; y <= 1; ++y)
        [unroll] for (int x = -1; x <= 1; ++x)
            lit += g_BakedShadowTexture.SampleCmpLevelZero(ShadowSampler,
                shadowPosition.xy + float2(x, y) * g_BakedShadowParams.z, compareDepth);
    return lit / 9.f;
}

float Node_BakedShadowTap(float3 worldPosition)
{
    const float3 shadowPosition = mul(float4(worldPosition, 1.f), g_BakedShadowMatrix).xyz;
    if (any(shadowPosition.xy < 0.f) || any(shadowPosition.xy > 1.f))
        return 1.f;
    return g_BakedShadowTexture.SampleCmpLevelZero(ShadowSampler, shadowPosition.xy, shadowPosition.z - g_BakedShadowParams.y);
}

float Node_CascadeShadowTap(uint cascade, float3 worldPosition)
{
    const float4x4 toShadow = g_ShadowMatrices[cascade];
    const float3 shadowPosition = mul(float4(worldPosition, 1.f), toShadow).xyz;
    const float compareDepth = shadowPosition.z - g_ShadowParams.y * length(float3(toShadow._13, toShadow._23, toShadow._33));
    return g_ShadowTexture.SampleCmpLevelZero(ShadowSampler, float3(shadowPosition.xy, cascade), compareDepth);
}

float Node_DirectionalShadow(float3 worldPosition, float3 normal)
{
    if (g_ShadowParams.x <= 0.f)
        return 1.f;
    float shadow = Node_BakedShadow(worldPosition, normal);
    const float viewDepth = mul(float4(worldPosition, 1.f), g_ViewMatrix).z;
    const uint cascade = Node_ShadowCascade(viewDepth);
    if (cascade < 2)
    {
        const float splits[2] = { g_ShadowSplits.x, g_ShadowSplits.y };
        const float cascadeStart = cascade == 0 ? 0.f : splits[0];
        const float blendLength = g_ShadowParams.w * (splits[cascade] - cascadeStart);
        const float blend = saturate((viewDepth - (splits[cascade] - blendLength)) / max(blendLength, 1e-4f));
        float dynamicShadow = Node_CascadeShadow(cascade, worldPosition, normal);
        if (blend > 0.f)
            dynamicShadow = lerp(dynamicShadow, cascade == 0 ? Node_CascadeShadow(1, worldPosition, normal) : 1.f, blend);
        shadow = min(shadow, dynamicShadow);
    }
    return lerp(1.f, shadow, g_ShadowParams.x);
}

// The directional light (sun / moon) of LightBuffer on a surface point.
LightSample Node_DirectionalLightSample(float3 worldPosition, float3 normal)
{
    LightSample light;
    light.toLight = -normalize(g_LightDir.xyz);
    light.diffuse = g_LightDiffuse.rgb;
    light.specular = g_LightSpecular.rgb;
    light.visibility = Node_DirectionalShadow(worldPosition, normal);
    return light;
}

// ---- 2. BRDF: reflection of one light direction ----

struct BRDFContext
{
    float NdotL;
    float NdotV;
    float NdotH;
    float VdotH;
};

BRDFContext Node_BRDFContext(float3 normal, float3 toLight, float3 toEye)
{
    const float3 sum = toLight + toEye;
    const float3 halfVector = sum * rsqrt(max(dot(sum, sum), 1e-8f));
    BRDFContext context;
    context.NdotL = saturate(dot(normal, toLight));
    context.NdotV = saturate(dot(normal, toEye));
    context.NdotH = saturate(dot(normal, halfVector));
    context.VdotH = saturate(dot(toEye, halfVector));
    return context;
}

float3 Node_FresnelSchlick(float3 f0, float cosTheta)
{
    return f0 + (1.f - f0) * pow(1.f - cosTheta, 5.f);
}

float Node_FresnelSchlick(float f0, float cosTheta)
{
    return f0 + (1.f - f0) * pow(1.f - cosTheta, 5.f);
}

float Node_DistributionGGX(float NdotH, float roughness)
{
    const float alpha = max(roughness, MIN_ROUGHNESS) * max(roughness, MIN_ROUGHNESS);
    const float alpha2 = alpha * alpha;
    const float denominator = NdotH * NdotH * (alpha2 - 1.f) + 1.f;
    return alpha2 / (PI * denominator * denominator);
}

float Node_VisibilitySmithGGX(float NdotL, float NdotV, float roughness)
{
    const float alpha = max(roughness, MIN_ROUGHNESS) * max(roughness, MIN_ROUGHNESS);
    return Node_VisibilitySmithGGXCorrelated(NdotL, NdotV, alpha);
}

// Cook-Torrance microfacet specular BRDF f_s = D V F (1/sr).
float3 Node_SpecularBRDF(BRDFContext context, float3 f0, float roughness)
{
    return Node_DistributionGGX(context.NdotH, roughness)
        * Node_VisibilitySmithGGX(context.NdotL, context.NdotV, roughness)
        * Node_FresnelSchlick(f0, context.VdotH);
}

Texture2D<float2> g_BRDFTexture;

bool Node_EnvironmentReady()
{
    return g_EnvironmentParams.x > 0.f;
}

float2 Node_EnvironmentBRDF(float NdotV, float roughness)
{
    float2 scaleBias;
    if (Node_EnvironmentReady())
        scaleBias = g_BRDFTexture.SampleLevel(LinearClampSampler, float2(NdotV, roughness), 0.f);
    else
    {
        const float4 c0 = float4(-1.f, -0.0275f, -0.572f, 0.022f);
        const float4 c1 = float4(1.f, 0.0425f, 1.04f, -0.04f);
        const float4 r = roughness * c0 + c1;
        const float a004 = min(r.x * r.x, exp2(-9.28f * NdotV)) * r.x + r.y;
        scaleBias = float2(-1.04f, 1.04f) * a004 + r.zw;
    }
    return scaleBias;
}

struct ShadingSurface
{
    float3 normal;
    float3 toEye;
    float3 albedo;
    float metalness;
    float roughness;
    float NdotV;
    float3 f0;
    float2 environmentBRDF; // split-sum (A, B) at (n.v, roughness)
    float diffuseEnergy;
};

ShadingSurface Node_ShadingSurface(float3 normal, float3 worldPosition, float3 albedo, float metalness, float roughness)
{
    ShadingSurface surface;
    surface.normal = normal;
    surface.toEye = normalize(g_CameraPosition.xyz - worldPosition);
    surface.albedo = albedo;
    surface.metalness = metalness;
    surface.roughness = roughness;
    surface.NdotV = saturate(dot(normal, surface.toEye));
    surface.f0 = lerp(DIELECTRIC_F0.xxx, albedo, metalness);
    surface.environmentBRDF = Node_EnvironmentBRDF(surface.NdotV, roughness);
    surface.diffuseEnergy = 1.f - (DIELECTRIC_F0 * surface.environmentBRDF.x + surface.environmentBRDF.y);
    return surface;
}

void Node_DirectLight(ShadingSurface surface, LightSample light, float directOcclusion,
    inout float3 shade, inout float3 specular)
{
    const BRDFContext context = Node_BRDFContext(surface.normal, light.toLight, surface.toEye);
    const float lit = context.NdotL * light.visibility;
    const float facing = context.NdotV > 0.f ? 1.f : 0.f;
    shade += light.diffuse * (lit * directOcclusion * surface.diffuseEnergy);
    specular += light.specular * (PI * lit * facing) * Node_SpecularBRDF(context, surface.f0, surface.roughness);
}

TextureCube g_EnvironmentTexture;
TextureCube g_IrradianceTexture;

// Ambient irradiance / pi around the normal.
float3 Node_EnvironmentIrradiance(float3 normal, float3 ambient)
{
    float3 irradiance = ambient;
    if (Node_EnvironmentReady())
        irradiance = g_IrradianceTexture.SampleLevel(LinearClampSampler, normal, 0.f).rgb * g_EnvironmentParams.w;
    return irradiance;
}

float3 Node_SkyGradientRadiance(ShadingSurface surface, float3 ambient, float3 lightColor)
{
    const float3 reflected = reflect(-surface.toEye, surface.normal);
    const float up = saturate(lerp(reflected.y, surface.normal.y, surface.roughness) * 0.5f + 0.5f);
    return lerp(ambient + lightColor * 0.35f, ambient + lightColor, up);
}

float3 Node_EnvironmentRadiance(ShadingSurface surface, float3 ambient, float3 lightColor)
{
    float3 radiance;
    if (Node_EnvironmentReady())
        radiance = g_EnvironmentTexture.SampleLevel(LinearClampSampler, reflect(-surface.toEye, surface.normal),
            surface.roughness * g_EnvironmentParams.z).rgb * g_EnvironmentParams.w;
    else
        radiance = Node_SkyGradientRadiance(surface, ambient, lightColor);
    return radiance;
}

// Split-sum specular of a prefiltered radiance: L_env x (f0 A + B).
float3 Node_EnvironmentSpecular(ShadingSurface surface, float3 radiance)
{
    return radiance * (surface.f0 * surface.environmentBRDF.x + surface.environmentBRDF.y);
}

float Node_SpecularOcclusion(float NdotV, float ambientOcclusion, float roughness)
{
    const float alpha = roughness * roughness;
    return saturate(pow(abs(NdotV + ambientOcclusion), exp2(-16.f * alpha - 1.f)) - 1.f + ambientOcclusion);
}

void Node_IndirectLight(ShadingSurface surface, float ambientOcclusion, float3 ambient, float3 lightColor,
    inout float3 shade, inout float3 specular)
{
    shade += Node_EnvironmentIrradiance(surface.normal, ambient) * (ambientOcclusion * surface.diffuseEnergy);
    specular += Node_EnvironmentSpecular(surface, Node_EnvironmentRadiance(surface, ambient, lightColor))
        * Node_SpecularOcclusion(surface.NdotV, ambientOcclusion, surface.roughness);
}

// ---- 5. Composite ----

static const float SSAO_DIRECT_SHARE = 0.5f;
void Node_DirectionalLight(float3 normal, float3 worldPosition, float3 albedo, float metalness, float roughness,
    float ambientOcclusion, out float3 shade, out float3 specular)
{
    const ShadingSurface surface = Node_ShadingSurface(normal, worldPosition, albedo, metalness, roughness);
    shade = 0.f;
    specular = 0.f;
    Node_IndirectLight(surface, ambientOcclusion, g_LightAmbient.rgb, g_LightDiffuse.rgb, shade, specular);
    Node_DirectLight(surface, Node_DirectionalLightSample(worldPosition, normal),
        lerp(1.f, ambientOcclusion, SSAO_DIRECT_SHARE), shade, specular);
}

float3 Node_CombineLighting(float3 albedo, float metalness, float3 shade, float3 specular)
{
    return albedo * (1.f - metalness) * shade + specular;
}

float3 Node_ToneMap(float3 color)
{
    const float knee = 0.8f;
    const float3 over = max(color - knee, 0.f);
    return min(color, knee) + (1.f - knee) * (1.f - exp(-over / (1.f - knee)));
}

#endif
