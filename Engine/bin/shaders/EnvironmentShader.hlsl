#include "EngineShaderDefine.hlsli"
#include "EngineShaderCommon.hlsli"
#include "EngineShaderConstantBuffer.hlsli"

// Image-based lighting textures from the environment probe (Renderer::Filter_Environment, ENVIRONMENT passes).
// The probe is an HDR cube captured at the camera (Renderer::Begin_EnvironmentFace); EnvironmentBuffer
// g_EnvironmentFilter carries the values of the pass being dispatched. All passes are compute passes.
// 1) BrdfLut, once at Initialize: the split-sum environment BRDF, scale and bias of f0 by (NdotV, roughness)
//    (Karis 2013), GGX with the height-correlated Smith V of direct light (EngineShaderCommon).
// 2) Prefilter, per mip of the specular cube: the capture convolved with the GGX lobe of that mip's roughness
//    (N = V = R), importance sampled; each sample reads the capture mip whose texel matches the sample's solid
//    angle (filtered importance sampling, GPU Gems 3 ch. 20), so a few samples do not alias. Mip 0 is the capture.
// 3) Irradiance: the cosine-weighted sum of every texel of a small capture mip, weighted by its solid angle, / pi.
//    Diffuse = albedo * this, the same use as the constant g_LightAmbient it replaces.

TextureCube g_EnvironmentCaptureTexture;    // the probe capture, full mip chain
RWTexture2DArray<float4> g_EnvironmentOutput; // one mip of a cube: six slices
RWTexture2D<float2> g_BRDFOutput;           // the BRDF LUT

static const uint ENVIRONMENT_THREADS = 8;  // ENVIRONMENT_THREAD_GROUP in C++
static const uint BRDF_SAMPLE_COUNT = 1024;

// Direction through texel uv (0..1, v down) of cube face 0..5 (+X -X +Y -Y +Z -Z), the D3D cube layout.
float3 Cube_Direction(uint face, float2 uv)
{
    const float2 st = uv * 2.f - 1.f;
    float3 direction;
    switch (face)
    {
    case 0: direction = float3(1.f, -st.y, -st.x); break;
    case 1: direction = float3(-1.f, -st.y, st.x); break;
    case 2: direction = float3(st.x, 1.f, st.y); break;
    case 3: direction = float3(st.x, -1.f, -st.y); break;
    case 4: direction = float3(st.x, -st.y, 1.f); break;
    default: direction = float3(-st.x, -st.y, -1.f); break;
    }
    return normalize(direction);
}

float2 Hammersley(uint i, uint count)
{
    return float2((i + 0.5f) / count, reversebits(i) * 2.3283064365386963e-10f);
}

// GGX half vector around normal for the uniform pair xi.
float3 ImportanceSample_GGX(float2 xi, float3 normal, float alpha)
{
    const float phi = TWO_PI * xi.x;
    const float cosTheta = sqrt((1.f - xi.y) / (1.f + (alpha * alpha - 1.f) * xi.y));
    const float sinTheta = sqrt(1.f - cosTheta * cosTheta);
    const float3 local = float3(sinTheta * cos(phi), sinTheta * sin(phi), cosTheta);
    const float3 up = abs(normal.z) < 0.999f ? float3(0.f, 0.f, 1.f) : float3(1.f, 0.f, 0.f);
    const float3 tangentX = normalize(cross(up, normal));
    const float3 tangentY = cross(normal, tangentX);
    return tangentX * local.x + tangentY * local.y + normal * local.z;
}

[numthreads(ENVIRONMENT_THREADS, ENVIRONMENT_THREADS, 1)]
void CS_BrdfLut(uint3 id : SV_DispatchThreadID)
{
    uint2 size;
    g_BRDFOutput.GetDimensions(size.x, size.y);
    if (any(id.xy >= size))
        return;
    const float NdotV = (id.x + 0.5f) / size.x;
    const float roughness = (id.y + 0.5f) / size.y;
    const float alpha = roughness * roughness;
    const float3 toEye = float3(sqrt(1.f - NdotV * NdotV), 0.f, NdotV);
    const float3 normal = float3(0.f, 0.f, 1.f);
    float2 scaleBias = 0.f;
    [loop] for (uint i = 0; i < BRDF_SAMPLE_COUNT; ++i)
    {
        const float3 halfVector = ImportanceSample_GGX(Hammersley(i, BRDF_SAMPLE_COUNT), normal, alpha);
        const float3 toLight = 2.f * dot(toEye, halfVector) * halfVector - toEye;
        const float NdotL = saturate(toLight.z);
        if (NdotL <= 0.f)
            continue;
        const float NdotH = saturate(halfVector.z);
        const float VdotH = saturate(dot(toEye, halfVector));
        // f_s n.l / pdf with pdf = D n.h / (4 v.h): D cancels, leaving V 4 n.l v.h / n.h.
        const float weight = Node_VisibilitySmithGGXCorrelated(NdotL, NdotV, alpha) * 4.f * NdotL * VdotH
            / max(NdotH, 1e-4f);
        const float fresnel = pow(1.f - VdotH, 5.f);
        scaleBias += float2(1.f - fresnel, fresnel) * weight;
    }
    g_BRDFOutput[id.xy] = scaleBias / BRDF_SAMPLE_COUNT;
}

[numthreads(ENVIRONMENT_THREADS, ENVIRONMENT_THREADS, 1)]
void CS_Prefilter(uint3 id : SV_DispatchThreadID)
{
    const uint size = (uint)g_EnvironmentFilter.y;
    if (any(id.xy >= size) || id.z >= 6)
        return;
    const float3 normal = Cube_Direction(id.z, (id.xy + 0.5f) / size);
    const float roughness = g_EnvironmentFilter.x;
    if (roughness <= 0.f)
    {
        g_EnvironmentOutput[id] = float4(g_EnvironmentCaptureTexture.SampleLevel(LinearClampSampler, normal, 0.f).rgb, 1.f);
        return;
    }
    const float alpha = roughness * roughness;
    const uint sampleCount = (uint)g_EnvironmentFilter.w;
    const float captureSize = g_EnvironmentFilter.z;
    const float texelSolidAngle = 4.f * PI / (6.f * captureSize * captureSize);
    float3 radiance = 0.f;
    float weight = 0.f;
    [loop] for (uint i = 0; i < sampleCount; ++i)
    {
        const float3 halfVector = ImportanceSample_GGX(Hammersley(i, sampleCount), normal, alpha);
        const float3 toLight = 2.f * dot(normal, halfVector) * halfVector - normal;
        const float NdotL = dot(normal, toLight);
        if (NdotL <= 0.f)
            continue;
        // N = V: pdf of L = D(h) NdotH / (4 VdotH) = D / 4.
        const float NdotH = saturate(dot(normal, halfVector));
        const float denominator = NdotH * NdotH * (alpha * alpha - 1.f) + 1.f;
        const float distribution = alpha * alpha / (PI * denominator * denominator);
        const float sampleSolidAngle = 1.f / (sampleCount * distribution * 0.25f + 1e-4f);
        const float mip = max(0.5f * log2(sampleSolidAngle / texelSolidAngle) + 1.f, 0.f);
        radiance += g_EnvironmentCaptureTexture.SampleLevel(LinearClampSampler, toLight, mip).rgb * NdotL;
        weight += NdotL;
    }
    g_EnvironmentOutput[id] = float4(radiance / max(weight, 1e-4f), 1.f);
}

[numthreads(ENVIRONMENT_THREADS, ENVIRONMENT_THREADS, 1)]
void CS_Irradiance(uint3 id : SV_DispatchThreadID)
{
    const uint size = (uint)g_EnvironmentFilter.y;
    if (any(id.xy >= size) || id.z >= 6)
        return;
    const float3 normal = Cube_Direction(id.z, (id.xy + 0.5f) / size);
    const float sourceMip = g_EnvironmentFilter.x;
    const uint sourceSize = (uint)g_EnvironmentFilter.z;
    const float texelSpan = 2.f / sourceSize;
    float3 irradiance = 0.f;
    [loop] for (uint face = 0; face < 6; ++face)
    {
        [loop] for (uint y = 0; y < sourceSize; ++y)
        {
            [loop] for (uint x = 0; x < sourceSize; ++x)
            {
                const float2 uv = (float2(x, y) + 0.5f) / sourceSize;
                const float2 st = uv * 2.f - 1.f;
                // Solid angle of a cube texel: its area on the unit-distance face over the cubed distance.
                const float solidAngle = texelSpan * texelSpan / pow(1.f + dot(st, st), 1.5f);
                const float3 direction = Cube_Direction(face, uv);
                const float cosine = dot(normal, direction);
                if (cosine <= 0.f)
                    continue;
                irradiance += g_EnvironmentCaptureTexture.SampleLevel(PointClampSampler, direction, sourceMip).rgb *
                    cosine * solidAngle;
            }
        }
    }
    g_EnvironmentOutput[id] = float4(irradiance / PI, 1.f);
}

// Pass order is ENVIRONMENT in Engine_Enum.h.
technique11 DefaultTechnique
{
    pass BrdfLut
    {
        ComputeShader = compile cs_5_0 CS_BrdfLut();
    }

    pass Prefilter
    {
        ComputeShader = compile cs_5_0 CS_Prefilter();
    }

    pass Irradiance
    {
        ComputeShader = compile cs_5_0 CS_Irradiance();
    }
}
