#ifndef ENGINE_SHADER_SCENE_TEXTURE_HLSLI
#define ENGINE_SHADER_SCENE_TEXTURE_HLSLI

// Engine screen textures (the role of Unreal SceneTexturesCommon): the render targets a pass can read back, each
// declared once here under the name the engine binds it by (Engine_Rendering_Const.h). A shader includes this instead
// of declaring them itself; a declaration it does not read costs nothing. All are the back-buffer size except the
// froxel volume.
// Pass-local inputs (g_Texture, the G-buffer reads of DeferredShader) stay in their own file. The cascaded and baked
// shadow maps stay in EngineShaderMaterial.hlsli, next to the shadow nodes that read them.

Texture2D g_DepthTexture;       // RT_DEPTH, opaque scene depth (clip z / w). Renderer binds it for the deferred and
                                // post passes; Renderer::Bind_ForwardLighting for forward ones (water)
Texture2D g_SceneTexture;       // RT_SCENE, RT_HDR copied before RENDERGROUP::DISTORTION (refraction effects, HDR)
Texture3D g_VolumetricTexture;  // integrated froxel volume (Renderer, not a render target): rgb in-scattered light, a transmittance
Texture2D g_BloomTexture;       // RT_BLOOM, the bright parts of the screen after blur
Texture2D g_EmissiveTexture;    // RT_EMISSIVE, RENDERGROUP::EMISSIVE glow (HDR)

// Screen size in pixels, read from RT_SCENE: valid only where the caller has bound g_SceneTexture.
float2 Node_ScreenSize()
{
    uint width, height;
    g_SceneTexture.GetDimensions(width, height);
    return float2(width, height);
}

// Pixel position (SV_POSITION.xy, plus any offset in pixels) -> screen uv. Same condition as Node_ScreenSize.
float2 Node_ScreenUV(float2 pixel)
{
    return pixel / Node_ScreenSize();
}

#endif
