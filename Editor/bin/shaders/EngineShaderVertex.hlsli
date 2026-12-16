#ifndef ENGINE_SHADER_VERTEX_HLSLI
#define ENGINE_SHADER_VERTEX_HLSLI

struct VTXMESH
{
    float3 position : POSITION;
    float3 normal : NORMAL;
    float3 tangent : TANGENT;
    float2 texcoord : TEXCOORD0;
    float2 texcoord1 : TEXCOORD1;
    float4 color : COLOR;
};

// VTXANIMMESH: 76 bytes (offsets 0, 12, 24, 36, 44, 60)
struct VTXANIMMESH
{
    float3 position : POSITION;
    float3 normal : NORMAL;
    float3 tangent : TANGENT;
    float2 texcoord : TEXCOORD0;
    uint4 blendIndex : BLENDINDEX;
    float4 blendWeight : BLENDWEIGHT;
};

#include "EngineShaderConstantBuffer.hlsli"

// Object space -> clip space with the bound world, view and projection matrices.
float4 Node_ObjectToClip(float4 position)
{
    return mul(position, mul(mul(g_WorldMatrix, g_ViewMatrix), g_ProjMatrix));
}

float4 Node_ObjectToClip(float3 position)
{
    return Node_ObjectToClip(float4(position, 1.f));
}

// Object-space direction (normal, tangent) -> unit world-space direction.
float3 Node_ObjectToWorldDirection(float3 direction)
{
    return normalize(mul(float4(direction, 0.f), g_WorldMatrix).xyz);
}

float4x4 Node_SkinMatrix(VTXANIMMESH input)
{
    float4 weights = input.blendWeight;
    weights.w = 1.f - (weights.x + weights.y + weights.z);
    return g_BoneMatrices[input.blendIndex.x] * weights.x
         + g_BoneMatrices[input.blendIndex.y] * weights.y
         + g_BoneMatrices[input.blendIndex.z] * weights.z
         + g_BoneMatrices[input.blendIndex.w] * weights.w;
}

#endif
