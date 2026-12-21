#ifndef ENGINE_SHADER_MATERIAL_TEXTURE_HLSLI
#define ENGINE_SHADER_MATERIAL_TEXTURE_HLSLI

#include "EngineShaderDefine.hlsli"     // LinearWrapSampler
#include "EngineShaderMaterial.hlsli"   // g_TextureMask, Node_NormalMap

Texture2D g_AlbedoMap;
Texture2D g_NormalMap;
Texture2D g_MaskMap;
Texture2D g_DetailNormalMap;
Texture2D g_EmissiveMap;

float4 Node_MaterialBaseColor(float2 uv)
{
    float4 color = g_AlbedoMap.Sample(LinearWrapSampler, uv);
    if (g_MaterialFlags & MATERIAL_FLAG_UNPREMULTIPLY_ALPHA)
        color = Node_UnpremultiplyAlpha(color);
    color *= g_BaseColorTint;
    color.rgb += g_EmissiveColor.rgb * g_EmissiveIntensity;
    return color;
}

void Node_ShadowDepthClip(float2 uv)
{
    Node_OpacityClip(Node_MaterialBaseColor(uv).a);
}

float4 Node_MaterialMask(float2 uv)
{
    float4 mask = g_MaskMap.Sample(LinearWrapSampler, uv);
    if (g_MaterialFlags & MATERIAL_FLAG_MASK_SRGB)
        mask.rgb = Node_SrgbToLinear(mask.rgb);
    return mask;
}

// g_MaskMap, or MATERIAL_DEFAULT_MASK when the material binds none.
float4 Node_MaterialMaskOrDefault(float2 uv)
{
    if (g_TextureMask & MATERIAL_TEXTURE_ORM)
        return Node_MaterialMask(uv);
    return MATERIAL_DEFAULT_MASK;
}

float2 Node_MaterialUV(float2 uv1, float2 uv2)
{
    return (g_MaterialFlags & MATERIAL_FLAG_UV2) ? uv2 : uv1;
}

float3 Node_MaterialNormal(float2 uv, float3 worldNormal, float3 worldTangent)
{
    if (0 == (g_TextureMask & MATERIAL_TEXTURE_NORMAL))
        return normalize(worldNormal);
    return Node_NormalMap(g_NormalMap.Sample(LinearWrapSampler, uv).rgb, worldNormal, worldTangent);
}

float3 Node_AddDetailNormal(float3 normal, float2 uv, float weight, float3 worldNormal, float3 worldTangent)
{
    if (!Node_IsBound(g_DetailNormalMap))
        return normal;
    const float3 detail = Node_NormalMap(
        g_DetailNormalMap.Sample(LinearWrapSampler, uv * g_DetailNormalTile).rgb, worldNormal, worldTangent);
    return normalize(detail * weight * g_DetailNormalWeight + normal);
}

#endif
