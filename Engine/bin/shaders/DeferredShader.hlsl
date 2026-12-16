#include "EngineShaderDefine.hlsli"
#include "EngineShaderMaterial.hlsli"
#include "EngineShaderNoise.hlsli"
#include "EngineShaderSceneTexture.hlsli"
#include "EngineShaderScreenPass.hlsli"

texture2D g_Texture;
texture2D g_DiffuseTexture;
texture2D g_NormalTexture;
texture2D g_ShadeTexture;
texture2D g_MaterialTexture;
texture2D g_SpecularTexture;
texture2D g_AOTexture;              // RT_AO, SSAO after blur
texture2D g_CompareTexture;         // RT_COMPARE (Debug), the reference DIFF_DEBUG subtracts
Texture3D<float4> g_FroxelTexture;  // Renderer's froxel inject volume (Debug FROXEL_DEBUG tile)
TextureCube g_EnvironmentCaptureTexture;

float4 PS_Debug(VS_OUT input) : SV_TARGET0
{
    return g_Texture.Sample(LinearClampSampler, input.texcoord);
}

// MRT_LIGHT layout: RT_SHADE, RT_SPECULAR.
struct PS_LIGHT_OUT
{
    float4 shade : SV_TARGET0;
    float4 specular : SV_TARGET1;
};

PS_LIGHT_OUT PS_Directional(VS_OUT input)
{
    PS_LIGHT_OUT output;
    float3 encodedNormal = g_NormalTexture.Sample(LinearClampSampler, input.texcoord).xyz;
    float3 normal = normalize(encodedNormal * 2.f - 1.f);
    float4 material = g_MaterialTexture.Sample(LinearClampSampler, input.texcoord);
    float depth = g_DepthTexture.Sample(LinearClampSampler, input.texcoord).r;
    float3 albedo = g_DiffuseTexture.Sample(LinearClampSampler, input.texcoord).rgb;
    float3 worldPosition = Node_ReconstructWorldPosition(input.texcoord, depth, g_ProjInverseMatrix, g_ViewInverseMatrix);
    const float ssao = g_SSAOParams.w > 0.f ? g_AOTexture.Sample(LinearClampSampler, input.texcoord).r : 1.f;
    const float ao = min(ssao, material.b);
    float3 shade, specular;
    Node_DirectionalLight(normal, worldPosition, albedo, material.r, material.g, ao, shade, specular);
    output.shade = float4(shade, 1.f);
    output.specular = float4(specular, 1.f);

    // Ctrl+F8 Cascade Colors: 캐스케이드 0~3을 빨강·초록·파랑·노랑으로 물들인다. 그림자 거리 밖은 그대로 둔다.
    if (g_ShadowDebug.x > 0.f)
    {
        const float3 cascadeTints[5] = { float3(1.f, 0.35f, 0.35f), float3(0.35f, 1.f, 0.35f),
            float3(0.35f, 0.35f, 1.f), float3(1.f, 1.f, 0.35f), float3(1.f, 1.f, 1.f) };
        output.shade.rgb *= cascadeTints[Node_ShadowCascade(mul(float4(worldPosition, 1.f), g_ViewMatrix).z)];
    }
    return output;
}

PS_LIGHT_OUT Node_LocalLight(float2 texcoord, float3 worldPosition, bool spot)
{
    PS_LIGHT_OUT output;
    output.shade = float4(0.f, 0.f, 0.f, 1.f);
    output.specular = float4(0.f, 0.f, 0.f, 1.f);
    const float3 toLightRaw = g_LightPosition.xyz - worldPosition;
    const float distance = length(toLightRaw);
    if (distance < g_LightRange)
    {
        const float3 normal = normalize(g_NormalTexture.Sample(PointClampSampler, texcoord).xyz * 2.f - 1.f);
        const float4 material = g_MaterialTexture.Sample(PointClampSampler, texcoord);
        const float3 albedo = g_DiffuseTexture.Sample(PointClampSampler, texcoord).rgb;
        const ShadingSurface surface = Node_ShadingSurface(normal, worldPosition, albedo, material.r, material.g);

        LightSample light;
        light.toLight = toLightRaw / max(distance, 1e-4f);
        const float attenuation = Node_PointAttenuation(distance, g_LightRange) *
            (spot ? Node_SpotCone(-light.toLight, normalize(g_LightDir.xyz), g_LightSpot.x, g_LightSpot.y) : 1.f);
        light.diffuse = g_LightDiffuse.rgb * attenuation;
        light.specular = g_LightSpecular.rgb * attenuation;
        light.visibility = 1.f;     // local lights cast no shadow

        float3 shade = 0.f, specular = 0.f;
        Node_DirectLight(surface, light, 1.f, shade, specular);
        specular += Node_EnvironmentSpecular(surface,
            Node_SkyGradientRadiance(surface, float3(0.f, 0.f, 0.f), light.diffuse))
            * Node_SpecularOcclusion(surface.NdotV, material.b, surface.roughness);
        output.shade.rgb = shade;
        output.specular.rgb = specular;
    }
    return output;
}

PS_LIGHT_OUT PS_Point(VS_OUT input)
{
    const float depth = g_DepthTexture.Sample(PointClampSampler, input.texcoord).r;
    clip(0.99999f - depth);     // sky
    const float3 worldPosition = Node_ReconstructWorldPosition(input.texcoord, depth, g_ProjInverseMatrix, g_ViewInverseMatrix);
    clip(g_LightRange - length(g_LightPosition.xyz - worldPosition));
    return Node_LocalLight(input.texcoord, worldPosition, false);
}

PS_LIGHT_OUT PS_Spot(VS_OUT input)
{
    const float depth = g_DepthTexture.Sample(PointClampSampler, input.texcoord).r;
    clip(0.99999f - depth);     // sky
    const float3 worldPosition = Node_ReconstructWorldPosition(input.texcoord, depth, g_ProjInverseMatrix, g_ViewInverseMatrix);
    clip(g_LightRange - length(g_LightPosition.xyz - worldPosition));
    return Node_LocalLight(input.texcoord, worldPosition, true);
}

float4 PS_Combined(VS_OUT input) : SV_TARGET0
{
    float4 diffuse = g_DiffuseTexture.Sample(LinearClampSampler, input.texcoord);
    float4 shade = g_ShadeTexture.Sample(LinearClampSampler, input.texcoord);
    float4 specular = g_SpecularTexture.Sample(LinearClampSampler, input.texcoord);
    float4 material = g_MaterialTexture.Sample(LinearClampSampler, input.texcoord);
    clip(diffuse.a - 0.0001f);
    return float4(Node_CombineLighting(diffuse.rgb, material.r, shade.rgb, specular.rgb), diffuse.a);
}

static const uint SSAO_SAMPLE_COUNT = 12;

float PS_SSAO(VS_OUT input) : SV_TARGET0
{
    const float depth = g_DepthTexture.Sample(PointClampSampler, input.texcoord).r;
    if (depth >= 1.f)
        return 1.f;     // 하늘

    const float radius = g_SSAOParams.x;
    const float intensity = g_SSAOParams.y;
    const float bias = g_SSAOParams.z;

    const float3 normal = normalize(g_NormalTexture.Sample(PointClampSampler, input.texcoord).xyz * 2.f - 1.f);
    const float3 position = Node_ReconstructWorldPosition(input.texcoord, depth, g_ProjInverseMatrix, g_ViewInverseMatrix);
    const float centerZ = Node_ViewDepth(depth, g_ProjMatrix);

    // 법선을 z축으로 하는 좌표계
    const float3 up = abs(normal.y) < 0.99f ? float3(0.f, 1.f, 0.f) : float3(1.f, 0.f, 0.f);
    const float3 tangent = normalize(cross(up, normal));
    const float3 bitangent = cross(normal, tangent);

    // 픽셀마다 샘플을 다르게 돌린다. 생기는 노이즈는 PS_SSAO_Blur가 지운다.
    const float rotation = Node_IGN(input.position.xy) * TWO_PI;

    float occlusion = 0.f;
    [unroll] for (uint i = 0; i < SSAO_SAMPLE_COUNT; ++i)
    {
        // 반구 위 나선(황금각)으로 퍼뜨리고, 가까운 샘플을 더 촘촘히 둔다.
        const float t = (i + 0.5f) / SSAO_SAMPLE_COUNT;
        const float phi = i * 2.39996323f + rotation;
        const float r = sqrt(t);
        const float3 direction = tangent * (cos(phi) * r) + bitangent * (sin(phi) * r) + normal * sqrt(1.f - t);
        const float3 samplePosition = position + direction * radius * lerp(0.1f, 1.f, t * t);

        // 샘플을 화면으로 투영 (clip.w = 샘플의 View 깊이)
        const float4 clip = mul(mul(float4(samplePosition, 1.f), g_ViewMatrix), g_ProjMatrix);
        const float2 sampleUV = clip.xy / clip.w * float2(0.5f, -0.5f) + 0.5f;
        if (any(sampleUV < 0.f) || any(sampleUV > 1.f))
            continue;

        // 그 자리 표면이 샘플보다 앞에 있으면 가려진 것. 멀리 떨어진 물체는 range로 덜 센다.
        const float sceneZ = Node_ViewDepth(g_DepthTexture.SampleLevel(PointClampSampler, sampleUV, 0).r, g_ProjMatrix);
        const float range = saturate(radius / abs(centerZ - sceneZ));
        occlusion += (sceneZ < clip.w - bias ? 1.f : 0.f) * range;
    }
    return saturate(1.f - intensity * occlusion / SSAO_SAMPLE_COUNT);
}

float4 PS_ShadowDebug(VS_OUT input) : SV_TARGET0
{
    const float depth = g_BakedShadowTexture.SampleLevel(LinearClampSampler, input.texcoord, 0).r;
    return float4(depth, depth, depth, 1.f);
}

float4 PS_CascadeDebug(VS_OUT input, uniform uint cascade) : SV_TARGET0
{
    const float depth = pow(g_ShadowTexture.SampleLevel(LinearClampSampler, float3(input.texcoord, cascade), 0).r, 32.f);
    return float4(depth, depth, depth, 1.f);
}

// 같은 프레임 비교: 대상 RT(g_Texture)와 참조 RT_COMPARE의 채널별 차이 중 가장 큰 것을 64배, 회색으로. 0이면 검정.
float4 PS_DiffDebug(VS_OUT input) : SV_TARGET0
{
    const float3 target = g_Texture.Sample(PointClampSampler, input.texcoord).rgb;
    const float3 reference = g_CompareTexture.Sample(PointClampSampler, input.texcoord).rgb;
    const float3 diff = abs(target - reference);
    const float value = saturate(max(diff.r, max(diff.g, diff.b)) * 64.f);
    return float4(value, value, value, 1.f);
}

float4 PS_FroxelDebug(VS_OUT input) : SV_TARGET0
{
    const float4 froxel = g_FroxelTexture.SampleLevel(PointClampSampler, float3(input.texcoord, 0.5f), 0);
    return float4(saturate(froxel.rgb / max(froxel.a, 1e-6f) * 0.5f), 1.f);
}

// 한 채널 RT(R8): PS_Debug는 (r, 0, 0)이라 빨갛게 나오므로 r을 회색으로.
float4 PS_ChannelDebug(VS_OUT input) : SV_TARGET0
{
    const float value = g_Texture.Sample(LinearClampSampler, input.texcoord).r;
    return float4(value, value, value, 1.f);
}

static const float DEPTH_DEBUG_DISTANCE = 150.f;
float4 PS_DepthDebug(VS_OUT input) : SV_TARGET0
{
    const float depth = g_Texture.Sample(PointClampSampler, input.texcoord).r;
    const float viewDepth = Node_ViewDepth(depth, g_ProjMatrix);
    const float value = depth < 1.f ? saturate(log2(max(viewDepth, 1.f)) / log2(DEPTH_DEBUG_DISTANCE)) : 1.f;
    return float4(value, value, value, 1.f);
}

float4 PS_FroxelVolumeDebug(VS_OUT input) : SV_TARGET0
{
    uint3 grid;
    g_VolumetricTexture.GetDimensions(grid.x, grid.y, grid.z);
    const float4 froxel = g_VolumetricTexture.SampleLevel(PointClampSampler, float3(input.texcoord, (grid.z - 0.5f) / grid.z), 0);
    return float4(saturate(froxel.rgb / max(1.f - froxel.a, 1e-3f) * 0.5f), 1.f);
}

float3 Debug_CubeDirection(float2 texcoord)
{
    const float longitude = (texcoord.x * 2.f - 1.f) * PI;
    const float latitude = (0.5f - texcoord.y) * PI;
    return float3(cos(latitude) * sin(longitude), sin(latitude), cos(latitude) * cos(longitude));
}

float4 PS_EnvironmentCaptureDebug(VS_OUT input) : SV_TARGET0
{
    const float3 color = g_EnvironmentCaptureTexture.SampleLevel(LinearClampSampler, Debug_CubeDirection(input.texcoord), 0.f).rgb;
    return float4(Node_ToneMap(color), 1.f);
}

// Quarters: mips 1, 2 (top) and 3, last (bottom), roughness mip / last mip.
float4 PS_EnvironmentPrefilterDebug(VS_OUT input) : SV_TARGET0
{
    const uint2 quarter = input.texcoord >= 0.5f;
    const float mips[4] = { 1.f, 2.f, 3.f, g_EnvironmentParams.z };
    const float3 direction = Debug_CubeDirection(frac(input.texcoord * 2.f));
    const float3 color = g_EnvironmentTexture.SampleLevel(LinearClampSampler, direction, mips[quarter.y * 2 + quarter.x]).rgb;
    return float4(Node_ToneMap(color), 1.f);
}

float4 PS_EnvironmentIrradianceDebug(VS_OUT input) : SV_TARGET0
{
    const float3 color = g_IrradianceTexture.SampleLevel(LinearClampSampler, Debug_CubeDirection(input.texcoord), 0.f).rgb;
    return float4(Node_ToneMap(color), 1.f);
}

// x NdotV, y roughness with rough at the top.
float4 PS_EnvironmentBRDFDebug(VS_OUT input) : SV_TARGET0
{
    const float2 scaleBias = g_BRDFTexture.SampleLevel(PointClampSampler, float2(input.texcoord.x, 1.f - input.texcoord.y), 0.f);
    return float4(scaleBias, 0.f, 1.f);
}

static const uint FURNACE_SAMPLES = 512;

float4 PS_FurnaceDebug(VS_OUT input) : SV_TARGET0
{
    const float2 cell = frac(input.texcoord * 2.f);
    const float metalness = input.texcoord.x < 0.5f ? 0.f : 1.f;
    const float NdotV = max(cell.x, 1e-3f);
    const float roughness = 1.f - cell.y;
    const float3 normal = float3(0.f, 0.f, 1.f);
    const float3 toEye = float3(sqrt(1.f - NdotV * NdotV), 0.f, NdotV);
    const ShadingSurface surface = Node_ShadingSurface(normal, g_CameraPosition.xyz - toEye, float3(1.f, 1.f, 1.f),
        metalness, roughness);

    float3 shade = 0.f;
    float3 specular = 0.f;
    if (input.texcoord.y < 0.5f)
    {
        shade = surface.diffuseEnergy;
        specular = Node_EnvironmentSpecular(surface, float3(1.f, 1.f, 1.f))
            * Node_SpecularOcclusion(surface.NdotV, 1.f, roughness);
    }
    else
    {
        LightSample light;
        light.toLight = normal;
        light.diffuse = 1.f;
        light.specular = 0.f;
        light.visibility = 1.f;
        Node_DirectLight(surface, light, 1.f, shade, specular);

        const float alpha = max(roughness, MIN_ROUGHNESS) * max(roughness, MIN_ROUGHNESS);
        light.diffuse = 0.f;
        [loop] for (uint i = 0; i < FURNACE_SAMPLES; ++i)
        {
            const float2 u = float2((i + 0.5f) / FURNACE_SAMPLES, reversebits(i) * 2.3283064365386963e-10f);
            const float cosTheta = sqrt((1.f - u.x) / (1.f + (alpha * alpha - 1.f) * u.x));
            const float sinTheta = sqrt(1.f - cosTheta * cosTheta);
            const float phi = 2.f * PI * u.y;
            const float3 halfVector = float3(sinTheta * cos(phi), sinTheta * sin(phi), cosTheta);
            const float VdotH = dot(toEye, halfVector);
            light.toLight = 2.f * VdotH * halfVector - toEye;
            if (light.toLight.z > 0.f && VdotH > 0.f)
            {
                const float pdf = Node_DistributionGGX(cosTheta, roughness) * cosTheta / (4.f * VdotH);
                light.specular = 1.f / (PI * pdf * FURNACE_SAMPLES);
                Node_DirectLight(surface, light, 1.f, shade, specular);
            }
        }
    }
    return float4(Node_CombineLighting(float3(1.f, 1.f, 1.f), metalness, shade, specular) * 0.5f, 1.f);
}

// 4x4 평균으로 회전 무늬를 지운다. 깊이가 5% 넘게 다른 픽셀은 다른 물체로 보고 빼서 경계가 번지지 않게 한다.
float PS_SSAO_Blur(VS_OUT input) : SV_TARGET0
{
    const float depth = g_DepthTexture.Sample(PointClampSampler, input.texcoord).r;
    if (depth >= 1.f)
        return 1.f;
    const float centerZ = Node_ViewDepth(depth, g_ProjMatrix);

    float sum = 0.f;
    float weightSum = 0.f;
    [unroll] for (int y = -2; y < 2; ++y)
        [unroll] for (int x = -2; x < 2; ++x)
        {
            const float2 uv = input.texcoord + float2(x, y) * g_ScreenTexel.xy;
            const float z = Node_ViewDepth(g_DepthTexture.Sample(PointClampSampler, uv).r, g_ProjMatrix);
            const float weight = abs(z - centerZ) <= 0.05f * centerZ ? 1.f : 0.f;
            sum += g_Texture.Sample(PointClampSampler, uv).r * weight;
            weightSum += weight;
        }
    return weightSum > 0.f ? sum / weightSum : 1.f;
}

float PS_DepthReduce(VS_OUT input) : SV_TARGET0
{
    const int2 origin = int2(input.position.xy) * 8;
    float depth = 0.f;
    [unroll] for (int y = 0; y < 8; ++y)
        [unroll] for (int x = 0; x < 8; ++x)
            depth = max(depth, g_DepthTexture.Load(int3(origin + int2(x, y), 0)).r);
    return depth;
}

technique11 DefaultTechnique
{
    pass Debug
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_Debug();
    }

    pass Directional
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_None, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_Directional();
    }

    pass Point
    {
        SetRasterizerState(RS_Scissor);
        SetDepthStencilState(DSS_None, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_Point();
    }

    pass Combined
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_None, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_Combined();
    }

    pass SSAO
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_None, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_SSAO();
    }

    pass SSAO_Blur
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_None, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_SSAO_Blur();
    }

    pass ShadowDebug
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_ShadowDebug();
    }

    pass DepthReduce
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_None, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_DepthReduce();
    }

    pass Spot
    {
        SetRasterizerState(RS_Scissor);
        SetDepthStencilState(DSS_None, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_Spot();
    }

    pass CascadeDebug0
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_CascadeDebug(0);
    }

    pass CascadeDebug1
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_CascadeDebug(1);
    }

    pass DiffDebug
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_DiffDebug();
    }

    pass FroxelDebug
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_FroxelDebug();
    }

    pass ChannelDebug
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_ChannelDebug();
    }

    pass DepthDebug
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_DepthDebug();
    }

    pass FroxelVolumeDebug
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_FroxelVolumeDebug();
    }

    pass EnvironmentCaptureDebug
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_EnvironmentCaptureDebug();
    }

    pass EnvironmentPrefilterDebug
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_EnvironmentPrefilterDebug();
    }

    pass EnvironmentIrradianceDebug
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_EnvironmentIrradianceDebug();
    }

    pass EnvironmentBRDFDebug
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_EnvironmentBRDFDebug();
    }

    pass FurnaceDebug
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_FurnaceDebug();
    }
}
