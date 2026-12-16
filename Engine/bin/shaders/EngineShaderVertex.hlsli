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
#ifdef MESH_INSTANCED
    float4 instanceWorld0 : WORLD0;
    float4 instanceWorld1 : WORLD1;
    float4 instanceWorld2 : WORLD2;
    float4 instanceWorld3 : WORLD3;
    float4 instanceParams : INSTPARAM0;
#endif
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

#ifdef MESH_INSTANCED
static float4x4 g_ObjectWorld;
#define OBJECT_WORLD g_ObjectWorld
#define BEGIN_OBJECT_WORLD(input) g_ObjectWorld = mul(float4x4(input.instanceWorld0, input.instanceWorld1, \
    input.instanceWorld2, input.instanceWorld3), g_WorldMatrix)
#else
#define OBJECT_WORLD g_WorldMatrix
#define BEGIN_OBJECT_WORLD(input)
#endif

float4 Node_ObjectToClip(float4 position)
{
    return mul(position, mul(mul(OBJECT_WORLD, g_ViewMatrix), g_ProjMatrix));
}

float4 Node_ObjectToClip(float3 position)
{
    return Node_ObjectToClip(float4(position, 1.f));
}

// Object-space direction (normal, tangent) -> unit world-space direction.
float3 Node_ObjectToWorldDirection(float3 direction)
{
    return normalize(mul(float4(direction, 0.f), OBJECT_WORLD).xyz);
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
