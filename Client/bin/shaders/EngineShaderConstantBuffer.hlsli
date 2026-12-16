#ifndef ENGINE_SHADER_CONSTANT_BUFFER_HLSLI
#define ENGINE_SHADER_CONSTANT_BUFFER_HLSLI

cbuffer MaterialBuffer
{
    float4 g_BaseColorTint;
    float4 g_EmissiveColor;
    float g_EmissiveIntensity;
    float g_NormalStrength;
    float g_OpacityMaskClipValue;
    float g_AoScale;
    float g_RoughnessScale;
    float g_MetalnessScale;
    uint g_TextureMask;
    uint g_MaterialFlags;           // MATERIAL_FLAG_*
    float g_Metallic;               // used when MATERIAL_FLAG_METALLIC_OVERRIDE
    float g_Roughness;              // used when MATERIAL_FLAG_ROUGHNESS_OVERRIDE (= 1 - NieR g_Glossiness)
    float2 g_DetailNormalTile;
    float g_DetailNormalWeight;
    float g_Intensity;
    float2 g_UVTile;                // preset uvTile: texcoord multiplier (NieR g_Tile, PBS10 g_MaterialTile1)
    float2 g_UVTile2;               // preset uvTile2: second-UV multiplier (PBS10 g_MaterialTile2)
    float2 g_MaterialPadding;
};

cbuffer CameraBuffer
{
    row_major float4x4 g_ViewMatrix;
    row_major float4x4 g_ProjMatrix;
    row_major float4x4 g_ViewInverseMatrix;
    row_major float4x4 g_ProjInverseMatrix;
    float4 g_CameraPosition;
    float4 g_Time;          // main timer, time scale applied: x seconds run, y frame delta, z fixed delta (constant; noise seed), w reserved (frame index for temporal)
};

cbuffer ObjectBuffer
{
    row_major float4x4 g_WorldMatrix;
};

cbuffer LightBuffer
{
    float4 g_LightDir;
    float4 g_LightPosition;
    float4 g_LightDiffuse;
    float4 g_LightAmbient;
    float4 g_LightSpecular;
    float g_LightRange;
    float2 g_LightSpot;     // spot: cos outer cone, cos inner cone
    float g_LightPadding;
};

cbuffer ScreenBuffer
{
    row_major float4x4 g_ScreenProjMatrix;
    float4 g_ScreenTexel;   // 1/w, 1/h, w, h
    float4 g_SSAOParams;    // radius, intensity, bias, enabled
};

// Screen post-processing (PostProcessCB, PostProcessShader). The sun comes from LightBuffer.
cbuffer PostProcessBuffer
{
    float4 g_ColorGrade;        // exposure, contrast, saturation, bloom intensity
    float4 g_ColorTint;         // grading tint (multiply)
    float4 g_Volumetric;        // sun scattering intensity, air density (1/m), froxel far end (view depth, m), enabled
    float4 g_VolumetricPhase;   // x Henyey-Greenstein g, y froxel near distance (m), z density noise share, w noise tiles per metre
    float4 g_Fog;               // level fog color (rgb, sRGB: Node_ApplyFog decodes), max opacity (w; 0 = off)
    float4 g_FogParams;         // x fog distance (m): the haze reaches 63% of the max opacity there, yzw sun glow color (sRGB)
    float4 g_Glow;              // x 1 = RT_EMISSIVE was drawn this view, y how strongly the glow blooms, z glitch colour split strength, w glitch band slip strength
};

// Spot lights whose beam scatters in the air (BeamCB, Renderer from LightManager::Collect_Beams), injected into the
// froxel volume with the sun. Array size = VOLUMETRIC_BEAM_MAX (Engine_Rendering_Const.h).
cbuffer BeamBuffer
{
    float4 g_BeamCount;         // x number of beams
    float4 g_BeamPosition[16];  // xyz light position, w range (m)
    float4 g_BeamDirection[16]; // xyz unit spot direction, w cos outer cone
    float4 g_BeamColor[16];     // rgb light colour x beam scattering (1/m), w cos inner cone
};

// Directional light shadow (ShadowCB): baked static map + SHADOW_CASCADE_COUNT = 2 dynamic cascades (Engine_Rendering_Const.h).
cbuffer ShadowBuffer
{
    row_major float4x4 g_ShadowMatrices[2];    // world -> dynamic cascade UV (xy) and light depth (z)
    row_major float4x4 g_BakedShadowMatrix;    // world -> baked static map UV (xy) and light depth (z)
    float4 g_ShadowSplits;                     // view depth where each dynamic cascade ends (x, y)
    float4 g_ShadowParams;                     // x strength, y depth bias, z 1 / map size, w blend share
    float4 g_BakedShadowParams;                // x 1 = baked map valid, y depth bias, z 1 / map size, w texel world size
    float4 g_ShadowDebug;                      // x 1 = tint the lit scene by cascade (F9)
};

// Image-based lighting from the environment probe (EnvironmentCB, Renderer::Bind_Environment).
cbuffer EnvironmentBuffer
{
    float4 g_EnvironmentParams;    // x 1 = light with the probe textures, y 1 = probe face view (no shader reads it: screen and faces are both HDR), z last prefiltered mip, w intensity
    float4 g_EnvironmentFilter;    // EnvironmentShader pass: x roughness (PREFILTER) or source mip (IRRADIANCE), y output face size, z source face size, w sample count
};

// Skinning palette, MODEL_BONE_MAX = 512 (Engine_ModelStruct.h). 32KB of the 64KB cbuffer limit.
cbuffer SkeletalBuffer
{
    row_major float4x4 g_BoneMatrices[512];
};

#endif
