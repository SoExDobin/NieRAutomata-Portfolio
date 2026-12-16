#ifndef ENGINE_SHADER_COMMON_HLSLI
#define ENGINE_SHADER_COMMON_HLSLI

// Engine-wide math, colour and space helpers (the role of Unreal Common.ush, Unity Common/Color/SpaceTransforms), and
// the microfacet visibility the light pass and the BRDF LUT share.
// Pure functions: nothing here declares a constant buffer, texture or sampler, so shaders that declare their own
// g_WorldMatrix/g_ProjMatrix (VtxTex, particles) can include it too. Camera values come in as arguments.

// ---- Math ----

static const float PI = 3.14159265f;
static const float TWO_PI = 6.2831853f;

// v rotated about a unit axis by angle radians (Rodrigues).
float3 Node_RotateAxis(float3 v, float3 axis, float angle)
{
    float s, c;
    sincos(angle, s, c);
    return v * c + cross(axis, v) * s + axis * dot(axis, v) * (1.f - c);
}

// ---- Colour ----

// Rec.709 relative luminance of a linear colour.
float Node_Luminance(float3 color)
{
    return dot(color, float3(0.2126f, 0.7152f, 0.0722f));
}

// sRGB-encoded colour -> linear. Blender Image Texture with color space "sRGB" decodes a texel this way before any
// node uses it.
float3 Node_SrgbToLinear(float3 color)
{
    color = max(color, 0.f);
    const float3 low = color / 12.92f;
    const float3 high = pow((color + 0.055f) / 1.055f, 2.4f);
    return lerp(high, low, step(color, 0.04045f));
}

// An authored effect colour (tuned on screen before the pipeline was linear) -> linear. Up to 1 it is an sRGB colour;
// past 1 the largest channel is a linear strength on that colour, so an HDR constant such as (3.2, 1.1, 0.25) keeps its
// brightness through the tone map and the bloom. Applied once to what an effect emits, never to a scene sample.
float3 Node_SrgbToLinearHdr(float3 color)
{
    color = max(color, 0.f);
    const float strength = max(max(color.r, max(color.g, color.b)), 1.f);
    return Node_SrgbToLinear(color / strength) * strength;
}

float4 Node_EffectToLinear(float4 color)
{
    return float4(Node_SrgbToLinearHdr(color.rgb), color.a);
}

// Linear -> sRGB-encoded colour, the inverse of Node_SrgbToLinear. PostProcessShader PS_Grade encodes the tone-mapped
// scene once for the UNORM view target (the UI drawn after it is already display colour).
float3 Node_LinearToSrgb(float3 color)
{
    color = max(color, 0.f);
    const float3 low = color * 12.92f;
    const float3 high = 1.055f * pow(color, 1.f / 2.4f) - 0.055f;
    return lerp(high, low, step(color, 0.0031308f));
}

// ---- Space ----

// Depth buffer value (clip z/w) -> view-space depth. Perspective projection: depth = _33 + _43 / z.
float Node_ViewDepth(float depth, float4x4 proj)
{
    return proj._43 / (depth - proj._33);
}

// Clip position (the vertex shader's SV_POSITION passed on unchanged) -> screen uv, with no texture bound.
float2 Node_ClipToScreenUV(float4 clipPosition)
{
    return clipPosition.xy / clipPosition.w * float2(0.5f, -0.5f) + 0.5f;
}

// Screen uv + depth buffer value -> world position, through the camera's inverse matrices.
float3 Node_ReconstructWorldPosition(float2 texcoord, float depth,
    float4x4 projInverse, float4x4 viewInverse)
{
    const float4 clipPosition = float4(texcoord.x * 2.f - 1.f, (1.f - texcoord.y) * 2.f - 1.f, depth, 1.f);
    float4 viewPosition = mul(clipPosition, projInverse);
    viewPosition /= viewPosition.w;
    return mul(viewPosition, viewInverse).xyz;
}

// ---- Microfacet ----

// Height-correlated Smith visibility for GGX, V = G2 / (4 n.l n.v) with G2 = 1 / (1 + Lambda(v) + Lambda(l))
// (Heitz 2014), in the exact form (Filament V_SmithGGXCorrelated). alpha = roughness^2, no remap. The light pass
// (EngineShaderMaterial Node_SpecularBRDF) and the split-sum LUT (EnvironmentShader CS_BrdfLut) both use it. The
// denominator reaches 0 only at n.l = n.v = 0; the clamp guards that point (callers multiply by n.l).
float Node_VisibilitySmithGGXCorrelated(float NdotL, float NdotV, float alpha)
{
    const float alpha2 = alpha * alpha;
    const float viewTerm = NdotL * sqrt(NdotV * NdotV * (1.f - alpha2) + alpha2);
    const float lightTerm = NdotV * sqrt(NdotL * NdotL * (1.f - alpha2) + alpha2);
    return 0.5f / max(viewTerm + lightTerm, 1e-6f);
}

#endif
