#ifndef ENGINE_SHADER_COMMON_HLSLI
#define ENGINE_SHADER_COMMON_HLSLI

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

float3 Node_SrgbToLinear(float3 color)
{
    color = max(color, 0.f);
    const float3 low = color / 12.92f;
    const float3 high = pow((color + 0.055f) / 1.055f, 2.4f);
    return lerp(high, low, step(color, 0.04045f));
}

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

float3 Node_LinearToSrgb(float3 color)
{
    color = max(color, 0.f);
    const float3 low = color * 12.92f;
    const float3 high = 1.055f * pow(color, 1.f / 2.4f) - 0.055f;
    return lerp(high, low, step(color, 0.0031308f));
}

// ---- Space ----

float Node_ViewDepth(float depth, float4x4 proj)
{
    return proj._43 / (depth - proj._33);
}

float2 Node_ClipToScreenUV(float4 clipPosition)
{
    return clipPosition.xy / clipPosition.w * float2(0.5f, -0.5f) + 0.5f;
}

float3 Node_ReconstructWorldPosition(float2 texcoord, float depth,
    float4x4 projInverse, float4x4 viewInverse)
{
    const float4 clipPosition = float4(texcoord.x * 2.f - 1.f, (1.f - texcoord.y) * 2.f - 1.f, depth, 1.f);
    float4 viewPosition = mul(clipPosition, projInverse);
    viewPosition /= viewPosition.w;
    return mul(viewPosition, viewInverse).xyz;
}

// ---- Microfacet ----

float Node_VisibilitySmithGGXCorrelated(float NdotL, float NdotV, float alpha)
{
    const float alpha2 = alpha * alpha;
    const float viewTerm = NdotL * sqrt(NdotV * NdotV * (1.f - alpha2) + alpha2);
    const float lightTerm = NdotV * sqrt(NdotL * NdotL * (1.f - alpha2) + alpha2);
    return 0.5f / max(viewTerm + lightTerm, 1e-6f);
}

#endif
