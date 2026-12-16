#include "EngineShaderDefine.hlsli"
#include "EngineShaderMaterial.hlsli"
#include "EngineShaderNoise.hlsli"
#include "EngineShaderSceneTexture.hlsli"
#include "EngineShaderScreenPass.hlsli"

// Screen post-processing after the deferred composite (Renderer, POSTPROCESS passes). The bloom is BloomShader.
// ObjectBuffer g_WorldMatrix places the screen quad, ScreenBuffer projects it, CameraBuffer is the view's camera,
// LightBuffer the active directional light (Renderer::Bind_ForwardLighting, with the cascaded shadow and RT_DEPTH),
// PostProcessBuffer the grading and volumetric values, BeamBuffer the spot beams in the air (froxel inject). The froxel
// passes are compute passes (no input layout).

texture2D g_Texture;                // pass input: RT_HDR, the linear HDR scene (grade)
// RT_DEPTH, the froxel volume g_VolumetricTexture, RT_BLOOM and RT_EMISSIVE (read when g_Glow.x is set) come from
// EngineShaderSceneTexture.

// ---- Volumetric light (Ctrl+F4): froxel volume ----
// A volume aligned with the view frustum (Renderer::Render_Volumetric, FROXEL_GRID_* in Engine_Rendering_Const.h):
// screen x and y, and view depth in slices spaced exponentially from the near distance (g_VolumetricPhase.y) to the
// far end (g_Volumetric.z); slice 0 also covers the camera up to its far edge, and nothing is added past the far end.
// 1) FroxelInject, per froxel: the extinction (air density, Node_VolumetricDensity) and the light scattered toward the
//    eye per metre, in the light unit (Node_VolumetricInScatter): the shadowed sun, and the spot beams (BeamBuffer)
//    with their falloff and cone. Both are the mean of FROXEL_SHADOW_TAPS taps along the froxel's depth, so moving
//    characters cut the sun's shafts as buildings do. Beams cast no shadow and add no extinction.
// 2) FroxelIntegrate, per screen column front to back: the light scattered so far and the transmittance at each
//    slice's far edge, with the energy-conserving step integral (Hillaire 2015) instead of a plain sum.
// 3) Grade: one trilinear lookup at the pixel's own view depth (Node_SampleFroxel), so silhouettes stay sharp without
//    a depth-aware upsample (Wronski 2014). No temporal reprojection: nothing is jittered per frame, so nothing flickers.
RWTexture3D<float4> g_FroxelOutput;  // compute output: inject (rgb in-scatter, a extinction) or integrated (rgb scattered, a transmittance)
Texture3D<float4> g_FroxelInput;     // FroxelIntegrate input: the inject volume

static const uint FROXEL_THREADS = 8;        // thread group FROXEL_THREADS x FROXEL_THREADS (FROXEL_THREAD_GROUP in C++)
static const uint FROXEL_SHADOW_TAPS = 4;
static const float3 VOLUMETRIC_WIND = float3(1.2f, 0.f, 0.6f);  // m/s the density noise drifts with
static const float SPOT_BEAM_PHASE_G = 0.3f;                    // Henyey-Greenstein g of the spot beams

// View depth (m) of slice boundary k: 0 for k = 0, then exponential from the near distance to the far end at k = slices.
float Froxel_SliceDepth(float k, float slices)
{
    return k <= 0.f ? 0.f : g_VolumetricPhase.y * exp(log(g_Volumetric.z / g_VolumetricPhase.y) * k / slices);
}

// View-space ray through screen uv, scaled to view depth 1: the view position at depth d is ray * d, and its length
// is the metres of ray per metre of view depth.
float3 Froxel_ViewRay(float2 uv)
{
    const float4 viewPosition = mul(float4(uv.x * 2.f - 1.f, (1.f - uv.y) * 2.f - 1.f, 1.f, 1.f), g_ProjInverseMatrix);
    return viewPosition.xyz / viewPosition.z;
}

float3 Froxel_WorldPosition(float3 ray, float viewDepth)
{
    return mul(float4(ray * viewDepth, 1.f), g_ViewInverseMatrix).xyz;
}

// Air density (1/m) at a world position: g_Volumetric.y varied by up to +-g_VolumetricPhase.z with the engine 3D fBm,
// one noise tile every 1 / g_VolumetricPhase.w metres, drifting with the wind on the main timer.
float Node_VolumetricDensity(float3 worldPosition)
{
    const float3 uvw = (worldPosition - VOLUMETRIC_WIND * g_Time.x) * g_VolumetricPhase.w;
    const float noise = g_NoiseTexture3D.SampleLevel(LinearWrapSampler, uvw.xzy, 0).r;
    return g_Volumetric.y * max(1.f + g_VolumetricPhase.z * (noise * 2.f - 1.f), 0.f);
}

// Sun visibility of a point in the air (1 lit): one tap of the baked static map, darkened by one tap of the dynamic
// cascade that covers its view depth. No PCF: the froxel takes several taps along its depth instead.
float Node_VolumetricLit(float3 worldPosition, float viewDepth)
{
    if (g_ShadowParams.x <= 0.f)
        return 1.f;
    float lit = g_BakedShadowParams.x > 0.f ? Node_BakedShadowTap(worldPosition) : 1.f;
    const uint cascade = Node_ShadowCascade(viewDepth);
    if (cascade < 2)
        lit = min(lit, Node_CascadeShadowTap(cascade, worldPosition));
    return lit;
}

// The sun's Henyey-Greenstein phase toward the eye for a world view direction (1/sr, normalized), larger toward the sun.
float Node_VolumetricPhase(float3 direction)
{
    return Node_HenyeyGreenstein(dot(direction, -normalize(g_LightDir.xyz)), g_VolumetricPhase.x);
}

// Light the spot beams scatter toward the eye at a world position, per unit of radiance (x pi in
// Node_VolumetricInScatter): colour x beam scattering x falloff x cone x phase, summed over BeamBuffer.
// direction is the view ray (camera -> point), so light travelling along fromLight turns by dot(fromLight, -direction).
float3 Node_BeamScatter(float3 worldPosition, float3 direction)
{
    float3 scattering = 0.f;
    const uint count = (uint)g_BeamCount.x;
    [loop] for (uint i = 0; i < count; ++i)
    {
        const float3 fromLight = worldPosition - g_BeamPosition[i].xyz;
        const float distance = length(fromLight);
        if (distance >= g_BeamPosition[i].w)
            continue;
        const float3 ray = fromLight / max(distance, 1e-4f);
        scattering += g_BeamColor[i].rgb * Node_PointAttenuation(distance, g_BeamPosition[i].w) *
            Node_SpotCone(ray, g_BeamDirection[i].xyz, g_BeamDirection[i].w, g_BeamColor[i].w) *
            Node_HenyeyGreenstein(dot(ray, -direction), SPOT_BEAM_PHASE_G);
    }
    return scattering;
}

// Light scattered toward the eye per metre at a point in the air, in the light unit (a light colour is irradiance / pi,
// so x pi): the sun, colour x g_Volumetric.x x air density x shadow x phase, plus the spot beams. The froxel inject and
// the reference march share it, so the diff tile measures only the froxel approximation.
float3 Node_VolumetricInScatter(float3 worldPosition, float viewDepth, float density, float sunPhase, float3 direction)
{
    const float3 sun = g_LightDiffuse.rgb * g_Volumetric.x * density * Node_VolumetricLit(worldPosition, viewDepth) * sunPhase;
    return PI * (sun + Node_BeamScatter(worldPosition, direction));
}

// The step integral of in-scatter S over a step of length d with extinction sigma, light dimmed inside the step too:
// S d (1 - exp(-sigma d)) / (sigma d). The series keeps it at S d where the air is clear (beams with no air density).
float3 Froxel_StepScattering(float3 inScatter, float extinction, float stepLength, float stepTransmittance)
{
    const float opticalDepth = extinction * stepLength;
    const float share = opticalDepth > 1e-3f ? (1.f - stepTransmittance) / opticalDepth : 1.f - 0.5f * opticalDepth;
    return inScatter * stepLength * share;
}

[numthreads(FROXEL_THREADS, FROXEL_THREADS, 1)]
void CS_FroxelInject(uint3 id : SV_DispatchThreadID)
{
    uint3 grid;
    g_FroxelOutput.GetDimensions(grid.x, grid.y, grid.z);
    if (any(id >= grid))
        return;
    const float3 ray = Froxel_ViewRay((id.xy + 0.5f) / grid.xy);
    const float nearDepth = Froxel_SliceDepth(id.z, grid.z);
    const float farDepth = Froxel_SliceDepth(id.z + 1, grid.z);
    const float density = Node_VolumetricDensity(Froxel_WorldPosition(ray, 0.5f * (nearDepth + farDepth)));
    const float3 direction = mul(float4(normalize(ray), 0.f), g_ViewInverseMatrix).xyz;
    const float sunPhase = Node_VolumetricPhase(direction);
    float3 inScatter = 0.f;
    [unroll] for (uint i = 0; i < FROXEL_SHADOW_TAPS; ++i)
    {
        const float depth = lerp(nearDepth, farDepth, (i + 0.5f) / FROXEL_SHADOW_TAPS);
        inScatter += Node_VolumetricInScatter(Froxel_WorldPosition(ray, depth), depth, density, sunPhase, direction);
    }
    g_FroxelOutput[id] = float4(inScatter / FROXEL_SHADOW_TAPS, density);
}

[numthreads(FROXEL_THREADS, FROXEL_THREADS, 1)]
void CS_FroxelIntegrate(uint3 id : SV_DispatchThreadID)
{
    uint3 grid;
    g_FroxelOutput.GetDimensions(grid.x, grid.y, grid.z);
    if (any(id.xy >= grid.xy))
        return;
    const float rayLength = length(Froxel_ViewRay((id.xy + 0.5f) / grid.xy));
    float3 scattering = 0.f;
    float transmittance = 1.f;
    [loop] for (uint z = 0; z < grid.z; ++z)
    {
        const float4 froxel = g_FroxelInput[uint3(id.xy, z)];
        const float stepLength = (Froxel_SliceDepth(z + 1, grid.z) - Froxel_SliceDepth(z, grid.z)) * rayLength;
        const float stepTransmittance = exp(-froxel.a * stepLength);
        scattering += transmittance * Froxel_StepScattering(froxel.rgb, froxel.a, stepLength, stepTransmittance);
        transmittance *= stepTransmittance;
        g_FroxelOutput[uint3(id.xy, z)] = float4(scattering, transmittance);
    }
}

// The integrated volume at screen uv and view depth: rgb light scattered toward the eye (light unit, Grade adds it),
// a transmittance. Texel k holds slice k's far edge; short of the first edge the values fade to none.
float4 Node_SampleFroxel(float2 uv, float viewDepth)
{
    uint3 grid;
    g_VolumetricTexture.GetDimensions(grid.x, grid.y, grid.z);
    const float depth = min(viewDepth, g_Volumetric.z);
    const float firstEdge = Froxel_SliceDepth(1.f, grid.z);
    const float edge = log(max(depth, firstEdge) / g_VolumetricPhase.y) / log(g_Volumetric.z / g_VolumetricPhase.y) * grid.z;
    const float4 froxel = g_VolumetricTexture.SampleLevel(LinearClampSampler, float3(uv, (edge - 0.5f) / grid.z), 0);
    const float share = saturate(depth / firstEdge);
    return float4(froxel.rgb * share, lerp(1.f, froxel.a, share));
}

// The froxel values at this pixel's opaque depth, or at the far end for the sky.
float4 Node_PixelFroxel(float2 uv, float depth)
{
    return Node_SampleFroxel(uv, depth < 1.f ? Node_ViewDepth(depth, g_ProjMatrix) : g_Volumetric.z);
}

// Debug (Ctrl+F1): the scattered light Grade adds (sun and beams, light unit), into RT_VOLUMETRIC, the target
// VolumetricReference is compared with.
float4 PS_FroxelResolve(VS_OUT input) : SV_TARGET0
{
    return float4(Node_PixelFroxel(input.texcoord, g_DepthTexture.Sample(PointClampSampler, input.texcoord).r).rgb, 1.f);
}

// Debug reference (Ctrl+F1, RT_COMPARE): the same air marched per pixel in VOLUMETRIC_REFERENCE_STEPS steps to the
// opaque surface or the far end, with the same density, shadow, phase and beams (Node_VolumetricInScatter). The froxel
// volume approximates this; the diff tile shows abs(RT_VOLUMETRIC - RT_COMPARE) x 64. Remove once signed off.
static const uint VOLUMETRIC_REFERENCE_STEPS = 256;
float4 PS_VolumetricReference(VS_OUT input) : SV_TARGET0
{
    const float depth = g_DepthTexture.Sample(PointClampSampler, input.texcoord).r;
    const float3 ray = Froxel_ViewRay(input.texcoord);
    const float viewDepth = depth < 1.f ? min(Node_ViewDepth(depth, g_ProjMatrix), g_Volumetric.z) : g_Volumetric.z;
    const float stepDepth = viewDepth / VOLUMETRIC_REFERENCE_STEPS;
    const float stepLength = stepDepth * length(ray);
    const float3 direction = mul(float4(normalize(ray), 0.f), g_ViewInverseMatrix).xyz;
    const float sunPhase = Node_VolumetricPhase(direction);
    const float noise = Node_IGN(input.position.xy);
    float3 scattering = 0.f;
    float transmittance = 1.f;
    [loop] for (uint i = 0; i < VOLUMETRIC_REFERENCE_STEPS; ++i)
    {
        const float sampleDepth = (i + noise) * stepDepth;
        const float3 position = Froxel_WorldPosition(ray, sampleDepth);
        const float density = Node_VolumetricDensity(position);
        const float stepTransmittance = exp(-density * stepLength);
        const float3 inScatter = Node_VolumetricInScatter(position, sampleDepth, density, sunPhase, direction);
        scattering += transmittance * Froxel_StepScattering(inScatter, density, stepLength, stepTransmittance);
        transmittance *= stepTransmittance;
    }
    return float4(scattering, 1.f);
}

// Screen glitch (Renderer::Start_ScreenGlitch), both strengths fading to 0: by g_Glow.z red and blue are read up to
// GLITCH_SPLIT apart sideways in opposite directions (the colour split alone for a perfect dodge or a shockwave),
// by g_Glow.w (a hit) of GLITCH_BANDS rows the more the stronger also slip sideways by up to GLITCH_SLIP, both
// re-picked GLITCH_RATE times a second (g_Time). The bloom and glow split with the scene, so the bright sparks part
// widest. Tuned on screen.
static const float GLITCH_SPLIT = 0.006f;
static const float GLITCH_SLIP = 0.03f;
static const float GLITCH_BANDS = 36.f;
static const float GLITCH_RATE = 24.f;

// The fogged screen at uv with its bloom and glow. The bloom already carries the level's bloom intensity
// (BloomShader, Renderer::Render_Bloom); the glow is added unfogged on top.
float3 Node_GradeSource(float2 uv)
{
    float3 color = Node_ApplyFog(g_Texture.Sample(PointClampSampler, uv).rgb, uv);
    if (g_ColorGrade.w > 0.f || g_Glow.x > 0.f)
        color += g_BloomTexture.Sample(LinearClampSampler, uv).rgb;
    if (g_Glow.x > 0.f)
        color += g_EmissiveTexture.Sample(PointClampSampler, uv).rgb;
    return color;
}

// Resolve of RT_HDR to the view target after BLEND/DISTORTION/EMISSIVE, every frame: g_Texture is the HDR scene, sky
// and effects included, so an area darkening (sewer) or a level's look (bright day, night) covers everything but the UI.
// Order: fog, bloom, glow, volumetric (all linear HDR) -> exposure g_ColorGrade.x -> Node_ToneMap (the only tone
// map) -> Node_LinearToSrgb (the only encode) -> contrast, saturation and tint on the display value, as levels tuned them.
// With the volumetric light on, opaque geometry first fades into the ambient-colored haze by the froxel transmittance
// (none added past the far end, so the far city stays readable), then the light scattered toward the eye (the shadowed
// sun and the spot beams, already in the light unit) is added. The sky keeps its own color and gets only the
// scattering, so light shafts and beams show against it.
// The level fog (Node_ApplyFog) comes first, then the bloom, read through the glitch's offsets while one runs.
float4 PS_Grade(VS_OUT input) : SV_TARGET0
{
    float3 color;
    if (g_Glow.z > 0.f)
    {
        const float tick = frac(floor(g_Time.x * GLITCH_RATE) / 4096.f) * 4096.f;
        float2 uv = input.texcoord;
        if (g_Glow.w > 0.f)
        {
            const float band = floor(uv.y * GLITCH_BANDS);
            const float slips = step(1.f - 0.5f * g_Glow.w, Node_Hash21(float2(band, tick)));
            uv.x += (Node_Hash21(float2(tick, band)) * 2.f - 1.f) * GLITCH_SLIP * g_Glow.w * slips;
        }
        const float2 split = float2(GLITCH_SPLIT * g_Glow.z * (0.5f + Node_Hash21(float2(tick, -1.f))), 0.f);
        color = float3(Node_GradeSource(uv + split).r, Node_GradeSource(uv).g, Node_GradeSource(uv - split).b);
    }
    else
        color = Node_GradeSource(input.texcoord);
    if (g_Volumetric.w > 0.f)
    {
        const float depth = g_DepthTexture.Sample(PointClampSampler, input.texcoord).r;
        const float4 froxel = Node_PixelFroxel(input.texcoord, depth);
        if (depth < 1.f)
            color = color * froxel.a + g_LightAmbient.rgb * (1.f - froxel.a);
        color += froxel.rgb;
    }
    color = Node_LinearToSrgb(Node_ToneMap(color * g_ColorGrade.x));
    color = (color - 0.5f) * g_ColorGrade.y + 0.5f;
    const float luma = Node_Luminance(color);
    color = lerp(luma.xxx, color, g_ColorGrade.z) * g_ColorTint.rgb;
    return float4(saturate(color), 1.f);
}

// Pass order is POSTPROCESS in Engine_Enum.h.
technique11 DefaultTechnique
{
    pass Froxel_Inject
    {
        ComputeShader = compile cs_5_0 CS_FroxelInject();
    }

    pass Froxel_Integrate
    {
        ComputeShader = compile cs_5_0 CS_FroxelIntegrate();
    }

    pass Grade
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_None, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_Grade();
    }

    pass Froxel_Resolve
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_None, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_FroxelResolve();
    }

    pass Volumetric_Reference
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_None, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        GeometryShader = NULL;
        PixelShader = compile ps_5_0 PS_VolumetricReference();
    }
}
