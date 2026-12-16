#ifndef ENGINE_SHADER_MATERIAL_HLSLI
#define ENGINE_SHADER_MATERIAL_HLSLI

// Shading nodes shared by the Client G-buffer shaders and DeferredShader.
// Each node mirrors one step of the NieR2Blender material graph, so a shader reads like
// the Blender node chain it reproduces. Material values come from MaterialBuffer.

#include "EngineShaderConstantBuffer.hlsli"
#include "EngineShaderDefine.hlsli"     // ShadowSampler
#include "EngineShaderCommon.hlsli"     // PI, Node_SrgbToLinear, Node_ReconstructWorldPosition

// Same bits as MATERIAL_TEXTURE_MASK in Shader_CBuffer_Define.h; Material sets them for the slots it binds.
#define MATERIAL_TEXTURE_NORMAL (1u << 1)
#define MATERIAL_TEXTURE_ORM (1u << 2)
#define MATERIAL_TEXTURE_EMISSIVE (1u << 3)

// Same bits as MATERIAL_FLAG in Shader_CBuffer_Define.h; set from the material settings "parameters".
#define MATERIAL_FLAG_METALLIC_OVERRIDE (1u << 0)
#define MATERIAL_FLAG_ROUGHNESS_OVERRIDE (1u << 1)
#define MATERIAL_FLAG_MASK_SRGB (1u << 2)
#define MATERIAL_FLAG_UV2 (1u << 3)
#define MATERIAL_FLAG_UNPREMULTIPLY_ALPHA (1u << 4)

// NieR mask when a material has none bound (the game's white default texture is not extracted):
// R metal 0, G gloss 0 (roughness 1 after Invert Green), B occlusion 1, A detail weight 0.
#define MATERIAL_DEFAULT_MASK float4(0.f, 0.f, 1.f, 0.f)

// Inverse alpha for DDS cutouts. BC1 (DXT1) stores every transparent texel as RGB 0 + alpha 0, and NieR's
// DXT5 cutouts also fill their empty space with black, where a PNG would keep the color and let only the
// alpha mark the hole. Filtering then mixes that black into the edge texels (dark fringes), so the color is
// divided by the filtered alpha to restore it; the pass's alpha test removes the empty texels.
// Only for albedos whose alpha is coverage - PBS10 stores a height in it (preset unpremultiplyAlpha).
float4 Node_UnpremultiplyAlpha(float4 color)
{
    if (color.a > 0.0001f)
        color.rgb = saturate(color.rgb / color.a);
    return color;
}

// Blender Color Attribute node: byte vertex colors are stored sRGB (FBX export default) and read linear.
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

// G-buffer layout of MRT_GameObject: RT_DIFFUSE, RT_NORMAL, RT_MATERIAL, RT_DEPTH.
// Every shader that draws into NONBLEND must write all four, or the previous object's
// material and depth stay behind in the targets it skipped.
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

// Normal map convention of the assets. NieR normal maps are DirectX style (G points down); Blender
// flips G with Invert Green because it expects OpenGL, D3D reads them as they are.
// Define it as -1.f before including this file if the bumps look inverted.
#ifndef NORMAL_MAP_GREEN_SIGN
#define NORMAL_MAP_GREEN_SIGN 1.f
#endif

// Whether a texture slot is bound. D3D11 reports 0 x 0 for a null SRV.
// Use it for slots without a MATERIAL_TEXTURE_* bit (detail normal, curvature, ...).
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

// Normal map texel (0..1) -> tangent-space vector. g_NormalStrength is the Blender Normal Map "Strength".
float3 Node_DecodeNormal(float3 color)
{
    float3 tangentNormal = color * 2.f - 1.f;
    tangentNormal.y *= NORMAL_MAP_GREEN_SIGN;
    tangentNormal.xy *= g_NormalStrength;
    return tangentNormal;
}

// NieR height blend as the .blend builds it: Math(MULTIPLY_ADD: height x -1 + weight) -> Math(DIVIDE 0.001)
// -> Mix Fac (clamped). The next layer shows where the painted vertex weight exceeds the layer's height (alpha).
float Node_HeightBlendFactor(float vertexWeight, float layerHeight)
{
    return saturate((vertexWeight - layerHeight) / 0.001f);
}

// Alpha test with the preset clip value. 0 keeps every pixel; NieR g_1BitMask materials use 0.5.
void Node_OpacityClip(float alpha)
{
    clip(alpha - g_OpacityMaskClipValue);
}

// Tangent space -> world space. The tangent is re-orthogonalised against the normal (Gram-Schmidt).
float3 Node_TangentToWorld(float3 tangentNormal, float3 worldNormal, float3 worldTangent)
{
    const float3 N = normalize(worldNormal);
    const float3 T = normalize(worldTangent - N * dot(worldTangent, N));
    const float3 B = cross(N, T);
    return normalize(tangentNormal.x * T + tangentNormal.y * B + tangentNormal.z * N);
}

// Two-sided cards (hair): turn the vertex normal toward the camera, as Blender shows backfacing
// surfaces. NieR hair's camera-facing triangles rasterize as back faces, so an SV_IsFrontFace flip
// points them away from the camera (verified 2026-09-27); the view direction does not depend on winding.
float3 Node_TwoSidedNormal(float3 worldNormal)
{
    const float3 cameraForward = float3(g_ViewMatrix._13, g_ViewMatrix._23, g_ViewMatrix._33);
    return dot(worldNormal, cameraForward) > 0.f ? -worldNormal : worldNormal;
}

// Two-sided surfaces with consistent winding (backface culling off in the .blend): back faces use the
// flipped vertex normal. Hair cards need Node_TwoSidedNormal instead (their winding faces away).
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

// NieR packs occlusion in mask B (g_MaskMap R metal, G gloss, B occlusion, A detail-normal mask), the same layout
// as UE's packed ORM, so B is the material AO in RT_MATERIAL.b. The light pass combines it with SSAO (section 5);
// it never multiplies the base color (the Blender importer's multiply is only its approximation). Preset aoScale is
// its strength, so 0 turns it off.
void Node_ApplyMaterialAO(inout SurfaceData surface, float occlusion)
{
    surface.ao = saturate(lerp(1.f, occlusion, g_AoScale));
}

// Blender: g_MaskMap -> Invert Green -> Separate Color.
// R -> Metallic, G -> Roughness, B -> material AO (Node_ApplyMaterialAO).
// Without a bound mask the surface keeps its defaults.
// Metalness/roughness scales and preset overrides are applied afterwards by Node_ApplyMaterialParameters.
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

// Blender: Invert Green -> Separate Color R -> Metallic, G -> Roughness (separated = Node_InvertGreen(mask)).
void Node_ApplyMetalRoughness(inout SurfaceData surface, float3 separated)
{
    surface.metalness = separated.r;
    surface.roughness = separated.g;
}

// Material preset values on top of whatever the pass derived from its textures:
// metalness/roughness scales, then the overrides (NieR g_bMetalicOverWrite / g_bGlossinessOverWrite),
// which win as they do in the game shader. Every G-buffer pass calls it right before Node_WriteGBuffer.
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

// Decal passes (BS_GBufferAlphaBlend): albedo, normal and material blend over the surface below by the
// albedo alpha. The blend state keeps the destination alpha (RT_DIFFUSE alpha marks written geometry)
// and write-masks RT_DEPTH, so lighting still reads the depth of the surface below.
PS_GBUFFER_OUT Node_WriteGBufferAlphaBlend(SurfaceData surface)
{
    PS_GBUFFER_OUT output = Node_WriteGBuffer(surface);
    const float alpha = saturate(surface.albedo.a);
    output.diffuse.a = alpha;
    output.normal.a = alpha;
    output.material.a = alpha;
    return output;
}

// Multiply passes (BS_GBufferMultiply): RT_DIFFUSE is multiplied by lerp(1, color, weight); targets 1-3
// are write-masked by the blend state, so the surface below keeps its normal, material and depth.
PS_GBUFFER_OUT Node_WriteGBufferMultiply(float3 color, float weight)
{
    PS_GBUFFER_OUT output = (PS_GBUFFER_OUT)0;
    output.diffuse = float4(lerp(float3(1.f, 1.f, 1.f), color, saturate(weight)), 1.f);
    return output;
}

// ==== Lighting (deferred pass and the forward BLEND passes) ====
// Reflected radiance at a surface point (Kajiya 1986), split the way every lighting pass evaluates it:
//
//   L_o = sum over lights [ f(l, v) * E_light * (n.l) * shadow ]                       direct    (sections 1-3)
//       + diffuse * E_ambient * AO  +  prefiltered L_env * (f0 A + B) * specularAO        indirect  (section 4)
//
//   1 Light      what arrives: direction, radiance, visibility (shadow) of one light.
//   2 BRDF       how one light direction reflects: Lambert + Cook-Torrance GGX microfacet lobe.
//   3 Surface    the Blender 4.x Principled metal/dielectric mix on top of the BRDF (energy between the lobes).
//   4 IBL        the same surface under the environment: irradiance + split-sum specular.
//   5 Composite  where shadow, SSAO and the material AO apply, the deferred MRT split and the tone map (applied once,
//                in PostProcessShader PS_Grade).
//
// Units: a light color is the radiance a white Lambert surface facing the light reflects (irradiance / pi).
// The diffuse lobe albedo / pi x irradiance therefore reads albedo x color x n.l, and the specular lobe takes the
// matching pi (section 3). The irradiance probe stores irradiance / pi for the same reason.
//
// Occlusion contract, so later passes plug in at one place each:
//   shadow     visibility of ONE light: multiplies that light's direct diffuse and specular only.
//   SSAO       screen-space ambient occlusion: the indirect diffuse, the indirect specular through specular
//              occlusion (Lagarde 2014), and SSAO_DIRECT_SHARE of the direct diffuse (artistic, see section 5).
//   material AO  mask B in RT_MATERIAL.b (Node_ApplyMaterialAO): the light pass takes min(SSAO, material AO) as the
//              pixel's ambient occlusion, so it plays SSAO's three roles above. The composite applies no occlusion.
//   volumetric light reaching the air, not a surface: light colour x shadow taps or falloff x a phase function
//              (PostProcessShader froxels: the sun and the spot beams); it never goes through the surface BRDF.
//
// References: Cook and Torrance 1982; Schlick 1994; Walter et al. 2007 (GGX); Burley 2012 (alpha = roughness^2);
// Heitz 2014 (height-correlated Smith V); Karis 2013 (split sum); Karis 2014 (analytic environment BRDF); Lagarde and de Rousiers 2014
// (specular occlusion); Blender 4.x Principled BSDF (dielectric layer albedo scaling of the diffuse base).

static const float DIELECTRIC_F0 = 0.04f;   // IOR 1.5: Blender Principled default (Specular IOR Level 0.5)
static const float MIN_ROUGHNESS = 0.045f;  // alpha >= 0.002, keeps the GGX peak 1 / (pi alpha^2) finite

// ---- 1. Light: direction, radiance and visibility at the surface ----

struct LightSample
{
    float3 toLight;     // unit, surface -> light
    float3 diffuse;     // radiance of the diffuse lobe (light diffuse color x attenuation)
    float3 specular;    // radiance of the specular lobe (light specular color x attenuation; every light sets it
                        // to its diffuse color, it stays separate only because LightDesc has it)
    float visibility;   // shadow: 1 lit, 0 shadowed
};

// Local light falloff, shared by the point and spot passes (DeferredShader) and the spot beams in the froxel volume
// (PostProcessShader): inverse-square in units of the range (POINT_FALLOFF: half the colour at 0.58 of the range),
// windowed to reach 0 at the range (Karis 2013's window), so the colour is the brightness at the light and a wider
// range lights a wider pool, as the original area lights (GAD m_distance) do.
static const float POINT_FALLOFF = 3.f;

float Node_PointAttenuation(float distance, float range)
{
    const float ratio = distance / range;
    const float window = saturate(1.f - ratio * ratio * ratio * ratio);
    return window * window / (1.f + POINT_FALLOFF * ratio * ratio);
}

// A spot light's cone: 1 inside the inner cone, easing to 0 at the outer one. fromLight and spotDirection are unit.
float Node_SpotCone(float3 fromLight, float3 spotDirection, float cosOuter, float cosInner)
{
    return smoothstep(cosOuter, cosInner, dot(fromLight, spotDirection));
}

// Henyey-Greenstein phase (1/sr), normalized: it integrates to 1 over the sphere (1/(4 pi) on average). cosTheta is
// the angle between the light's travel and the scattered direction; g > 0 scatters forward.
float Node_HenyeyGreenstein(float cosTheta, float g)
{
    return (1.f - g * g) / (4.f * PI * pow(max(1.f + g * g - 2.f * g * cosTheta, 1e-4f), 1.5f));
}

// Dynamic cascades, one slice per cascade (R32F light depth): only moving casters (characters, weapons).
Texture2DArray g_ShadowTexture;
// Static casters (world tiles) baked once per level over its static collision (D16 light depth).
Texture2D g_BakedShadowTexture;

// 3x3 PCF of one cascade. The position is pushed along the normal by 1.5 texels of that cascade first,
// so a surface does not shadow itself where the light grazes it. The depth bias is in metres along the light;
// each cascade's depth range differs, so it is turned into that cascade's depth units here.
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

// 3x3 PCF of the baked static map, with the same 1.5-texel normal offset. Outside the baked area: lit.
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

// One comparison tap of the baked static map (no PCF, no normal offset): the volumetric froxels take several each.
float Node_BakedShadowTap(float3 worldPosition)
{
    const float3 shadowPosition = mul(float4(worldPosition, 1.f), g_BakedShadowMatrix).xyz;
    if (any(shadowPosition.xy < 0.f) || any(shadowPosition.xy > 1.f))
        return 1.f;
    return g_BakedShadowTexture.SampleCmpLevelZero(ShadowSampler, shadowPosition.xy, shadowPosition.z - g_BakedShadowParams.y);
}

// One comparison tap of a dynamic cascade (no PCF, no normal offset), with Node_CascadeShadow's depth bias:
// the volumetric froxels take several per froxel.
float Node_CascadeShadowTap(uint cascade, float3 worldPosition)
{
    const float4x4 toShadow = g_ShadowMatrices[cascade];
    const float3 shadowPosition = mul(float4(worldPosition, 1.f), toShadow).xyz;
    const float compareDepth = shadowPosition.z - g_ShadowParams.y * length(float3(toShadow._13, toShadow._23, toShadow._33));
    return g_ShadowTexture.SampleCmpLevelZero(ShadowSampler, float3(shadowPosition.xy, cascade), compareDepth);
}

// Directional shadow: 1 lit, 0 shadowed. The baked static shadow everywhere in the level, darkened further by
// moving casters near the camera: the dynamic cascade is picked by view depth, the last blend share of each
// cascade fades into the next one, and the last cascade fades back to lit before the dynamic distance ends.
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

// The angles every lobe needs. The half vector is guarded so a light straight behind the surface (l = -v) stays
// finite; n.l is 0 there anyway.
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

// Schlick Fresnel: reflectance at cosTheta (v.h for a light, n.v for an environment) of a surface whose
// normal-incidence reflectance is f0.
float3 Node_FresnelSchlick(float3 f0, float cosTheta)
{
    return f0 + (1.f - f0) * pow(1.f - cosTheta, 5.f);
}

float Node_FresnelSchlick(float f0, float cosTheta)
{
    return f0 + (1.f - f0) * pow(1.f - cosTheta, 5.f);
}

// GGX / Trowbridge-Reitz normal distribution (Walter 2007), alpha = roughness^2 (Burley 2012).
float Node_DistributionGGX(float NdotH, float roughness)
{
    const float alpha = max(roughness, MIN_ROUGHNESS) * max(roughness, MIN_ROUGHNESS);
    const float alpha2 = alpha * alpha;
    const float denominator = NdotH * NdotH * (alpha2 - 1.f) + 1.f;
    return alpha2 / (PI * denominator * denominator);
}

// Visibility V = G / (4 n.l n.v): the height-correlated Smith V (EngineShaderCommon), alpha with the same floor as D.
// The BRDF LUT integrates the same V, so direct light and the environment agree.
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

// Directional albedo of the specular lobe integrated over the hemisphere (split sum, Karis 2013): the reflectance
// toward v is f0 * A + B. Taken from the BRDF LUT when the environment probe made one, else Karis' analytic fit
// (Karis 2014, after Lazarov 2013). The fit was made for a separable Schlick-Smith LUT, so it is a few percent off
// this LUT (height-correlated V); it is used only before the probe exists.
// g_EnvironmentParams.x > 0 once the probe has its first filtered cube (Ctrl+F9, section 4).
Texture2D<float2> g_BRDFTexture;    // split-sum scale (x) and bias (y) of f0 by (NdotV, roughness)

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

// ---- 3. Surface: Blender 4.x Principled metal / dielectric mix ----
// Principled = mix(dielectric, metal, metalness):
//   metal       specular lobe only, f0 = base color.
//   dielectric  specular layer f0 = DIELECTRIC_F0 over a Lambert base; the base keeps what the layer does not
//               reflect, 1 - (DIELECTRIC_F0 A + B) at this n.v and roughness, for every light alike.
// The two specular lobes mix linearly into one lobe with f0 = lerp(DIELECTRIC_F0, base color, metalness).
// The diffuse base color x (1 - metalness) is applied by Node_CombineLighting, so shade carries only the energy
// factor: the metal share is removed once, and the dielectric reflectance never sees the base color.

struct ShadingSurface
{
    float3 normal;
    float3 toEye;
    float3 albedo;
    float metalness;
    float roughness;
    float NdotV;
    float3 f0;              // specular reflectance at normal incidence of the mixed lobe
    float2 environmentBRDF; // split-sum (A, B) at (n.v, roughness)
    float diffuseEnergy;    // share of the light the dielectric layer passes to the diffuse base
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

// One light on the surface: adds its diffuse irradiance factor to shade and its specular radiance to specular.
// Diffuse: (albedo / pi) x pi color x n.l -> color x n.l here, albedo in the composite.
// Specular: f_s x pi color x n.l (the pi of the light-color unit, see the section header).
// directOcclusion is the SSAO share Node_DirectionalLight lets into the direct diffuse; 1 for no SSAO.
void Node_DirectLight(ShadingSurface surface, LightSample light, float directOcclusion,
    inout float3 shade, inout float3 specular)
{
    const BRDFContext context = Node_BRDFContext(surface.normal, light.toLight, surface.toEye);
    const float lit = context.NdotL * light.visibility;
    // A normal turned away from the eye (normal maps at silhouettes) shows no highlight; V would be finite there.
    const float facing = context.NdotV > 0.f ? 1.f : 0.f;
    shade += light.diffuse * (lit * directOcclusion * surface.diffuseEnergy);
    specular += light.specular * (PI * lit * facing) * Node_SpecularBRDF(context, surface.f0, surface.roughness);
}

// ---- 4. IBL: the surface under the environment ----
// Renderer captures a cube at the camera one face per frame (Begin_EnvironmentFace) and filters it with
// EnvironmentShader (Filter_Environment). Until the first cube is ready, or with Ctrl+F9 off, the environment is the
// constant g_LightAmbient for the diffuse and a sky/ground gradient built from the light for the specular.
TextureCube g_EnvironmentTexture;   // prefiltered specular radiance: mip m holds roughness m / g_EnvironmentParams.z
TextureCube g_IrradianceTexture;    // cosine-weighted irradiance / pi: albedo * this is the reflected ambient

// Ambient irradiance / pi around the normal.
float3 Node_EnvironmentIrradiance(float3 normal, float3 ambient)
{
    float3 irradiance = ambient;
    if (Node_EnvironmentReady())
        irradiance = g_IrradianceTexture.SampleLevel(LinearClampSampler, normal, 0.f).rgb * g_EnvironmentParams.w;
    return irradiance;
}

// Analytic environment radiance in the reflected direction: sky = ambient + the light color (a sunlit sky),
// ground = ambient + 0.35 light (lit ground bounce); rough surfaces lean toward the normal's hemisphere.
// Blender lights metals with its world HDRI; without an environment a metal (hair mask 0.7-1, dress mask R 0.82)
// keeps only the GGX highlight and reads black.
float3 Node_SkyGradientRadiance(ShadingSurface surface, float3 ambient, float3 lightColor)
{
    const float3 reflected = reflect(-surface.toEye, surface.normal);
    const float up = saturate(lerp(reflected.y, surface.normal.y, surface.roughness) * 0.5f + 0.5f);
    return lerp(ambient + lightColor * 0.35f, ambient + lightColor, up);
}

// Prefiltered environment radiance in the reflected direction (probe), else the sky gradient.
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

// Specular occlusion from an ambient occlusion (Lagarde and de Rousiers 2014): a crease blocks less of a grazing,
// glossy reflection than of the diffuse hemisphere. 1 when ambientOcclusion is 1.
float Node_SpecularOcclusion(float NdotV, float ambientOcclusion, float roughness)
{
    const float alpha = roughness * roughness;
    return saturate(pow(abs(NdotV + ambientOcclusion), exp2(-16.f * alpha - 1.f)) - 1.f + ambientOcclusion);
}

// The environment on the surface: irradiance into shade (same dielectric energy as the direct light), split-sum
// specular into specular. ambient / lightColor feed the fallback environment without the probe.
void Node_IndirectLight(ShadingSurface surface, float ambientOcclusion, float3 ambient, float3 lightColor,
    inout float3 shade, inout float3 specular)
{
    shade += Node_EnvironmentIrradiance(surface.normal, ambient) * (ambientOcclusion * surface.diffuseEnergy);
    specular += Node_EnvironmentSpecular(surface, Node_EnvironmentRadiance(surface, ambient, lightColor))
        * Node_SpecularOcclusion(surface.NdotV, ambientOcclusion, surface.roughness);
}

// ---- 5. Composite ----

// The directional light with the environment on one surface: shade (diffuse irradiance factor, no albedo) and
// specular (radiance) for Node_CombineLighting. Deferred PS_Directional and the forward passes (water) light a
// surface the same way. ambientOcclusion is min(SSAO, material AO) (1 without either): indirect light fully
// (section 4), and SSAO_DIRECT_SHARE of the direct diffuse so creases still read in full sun. That share is an artistic choice, not
// physics (the sun's own occlusion is the shadow map); set it to 0 for the textbook split.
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

// Deferred composite of the MRT_LIGHT sums: the diffuse base color x (1 - metalness) x shade plus the specular.
// No occlusion here: SSAO and the material AO were applied once, in the light pass (section 0 occlusion contract).
float3 Node_CombineLighting(float3 albedo, float metalness, float3 shade, float3 specular)
{
    return albedo * (1.f - metalness) * shade + specular;
}

// HDR scene -> the 8-bit screen, applied once in PostProcessShader PS_Grade after exposure. Identity up to the knee,
// then a smooth shoulder toward 1, so a sun brighter than 1 burns highlights softly instead of clipping flat.
float3 Node_ToneMap(float3 color)
{
    const float knee = 0.8f;
    const float3 over = max(color - knee, 0.f);
    return min(color, knee) + (1.f - knee) * (1.f - exp(-over / (1.f - knee)));
}

#endif
