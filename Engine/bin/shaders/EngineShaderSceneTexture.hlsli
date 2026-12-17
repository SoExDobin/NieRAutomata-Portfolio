#ifndef ENGINE_SHADER_SCENE_TEXTURE_HLSLI
#define ENGINE_SHADER_SCENE_TEXTURE_HLSLI

Texture2D g_DepthTexture;
                                // post passes; Renderer::Bind_ForwardLighting for forward ones (water)
Texture2D g_SceneTexture;
Texture3D g_VolumetricTexture;
Texture2D g_BloomTexture;       // RT_BLOOM, the bright parts of the screen after blur
Texture2D g_EmissiveTexture;    // RT_EMISSIVE, RENDERGROUP::EMISSIVE glow (HDR)

float2 Node_ScreenSize()
{
    uint width, height;
    g_SceneTexture.GetDimensions(width, height);
    return float2(width, height);
}

float2 Node_ScreenUV(float2 pixel)
{
    return pixel / Node_ScreenSize();
}

#endif
