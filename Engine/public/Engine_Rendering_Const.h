#pragma once

#include <array>
#include <string_view>

namespace Engine
{
	namespace ShaderCB
	{
		inline constexpr std::string_view Material = "MaterialBuffer";
		inline constexpr std::string_view Camera = "CameraBuffer";
		inline constexpr std::string_view Object = "ObjectBuffer";
		inline constexpr std::string_view Light = "LightBuffer";
		inline constexpr std::string_view Screen = "ScreenBuffer";
		inline constexpr std::string_view Skeletal = "SkeletalBuffer";
		inline constexpr std::string_view Shadow = "ShadowBuffer";
		inline constexpr std::string_view PostProcess = "PostProcessBuffer";
		inline constexpr std::string_view Environment = "EnvironmentBuffer";
		inline constexpr std::string_view Beam = "BeamBuffer";

		inline constexpr std::array<std::string_view, ETOI(ConstantBuffer::END)> Names =
		{
			Material,
			Camera,
			Object,
			Light,
			Screen,
			Skeletal,
			Shadow,
			PostProcess,
			Environment,
			Beam,
		};
	}

	constexpr const Char* WorldMatrix = "g_WorldMatrix";
	constexpr const Char* ViewMatrix = "g_ViewMatrix";
	constexpr const Char* ProjMatrix = "g_ProjMatrix";
	constexpr const Char* BoneMatrices = "g_BoneMatrices";


	constexpr const Char* DefaultMap = "g_Texture";
	constexpr const Char* DiffuseMap = "g_DiffuseTexture";
	constexpr const Char* NormalMap = "g_NormalTexture";
	constexpr const Char* ShadeMap = "g_ShadeTexture";
	constexpr const Char* MaterialMap = "g_MaterialTexture";
	constexpr const Char* DepthMap = "g_DepthTexture";
	constexpr const Char* SpecularMap = "g_SpecularTexture";
	constexpr const Char* ShadowMap = "g_ShadowTexture";
	constexpr const Char* BakedShadowMap = "g_BakedShadowTexture";
	constexpr const Char* AOMap = "g_AOTexture";
	constexpr const Char* VolumetricMap = "g_VolumetricTexture";	// the integrated froxel volume (Texture3D)
	constexpr const Char* FroxelInput = "g_FroxelInput";			// PostProcessShader compute input
	constexpr const Char* FroxelOutput = "g_FroxelOutput";		// PostProcessShader compute output (UAV)
	constexpr const Char* FroxelMap = "g_FroxelTexture";			// the inject volume in DeferredShader's FROXEL_DEBUG
	constexpr const Char* BloomMap = "g_BloomTexture";
	constexpr const Char* EmissiveMap = "g_EmissiveTexture";
	constexpr const Char* SceneMap = "g_SceneTexture";
	constexpr const Char* CompareMap = "g_CompareTexture";	// RT_COMPARE in DeferredShader's DIFF_DEBUG
	// Engine noise textures (EngineShaderNoise.hlsli), made and bound by ResourceManager.
	constexpr const Char* NoiseMap2D = "g_NoiseTexture2D";
	constexpr const Char* NoiseMap3D = "g_NoiseTexture3D";
	constexpr const Char* EnvironmentMap = "g_EnvironmentTexture";				// prefiltered specular cube
	constexpr const Char* IrradianceMap = "g_IrradianceTexture";				// diffuse irradiance cube
	constexpr const Char* BRDFMap = "g_BRDFTexture";							// split-sum scale and bias
	constexpr const Char* EnvironmentCaptureMap = "g_EnvironmentCaptureTexture";	// the probe capture cube
	constexpr const Char* EnvironmentOutput = "g_EnvironmentOutput";			// EnvironmentShader cube output (UAV)
	constexpr const Char* BRDFOutput = "g_BRDFOutput";							// EnvironmentShader LUT output (UAV)


	constexpr const Char* DirectionLight = "g_LightDir";
	constexpr const Char* DiffuseLight = "g_LightDiffuse";
	constexpr const Char* SpecularLight = "g_LightSpecular";
	constexpr const Char* AmbientLight = "g_LightAmbient";



	const std::wstring RT_DIFFUSE = L"RenderTargetDiffuse";
	const std::wstring RT_NORMAL = L"RenderTargetNormal";
	const std::wstring RT_SHADE = L"RenderTargetShade";
	const std::wstring RT_MATERIAL = L"RenderTargetMaterial";
	const std::wstring RT_DEPTH = L"RenderTargetDepth";
	const std::wstring RT_SPECULAR = L"RenderTargetSpecular";
	const std::wstring RT_HDR = L"RenderTargetHdr";
	// Copy of RT_HDR taken before RENDERGROUP::DISTORTION, which samples it with offsets.
	const std::wstring RT_SCENE = L"RenderTargetScene";


	const std::wstring MRT_GameObject = L"MultiRenderTargetGameObjects";
	const std::wstring MRT_LIGHT = L"MultiRenderTargetLights";
	const std::wstring RT_AO_RAW = L"RenderTargetAORaw";	// SSAO 원본 (노이즈 있음)
	const std::wstring RT_AO = L"RenderTargetAO";			// 깊이 인지 블러 후
	const std::wstring MRT_SSAO = L"MultiRenderTargetSSAO";
	const std::wstring MRT_SSAO_BLUR = L"MultiRenderTargetSSAOBlur";
	const std::wstring RT_VOLUMETRIC = L"RenderTargetVolumetric";
	const std::wstring MRT_VOLUMETRIC = L"MultiRenderTargetVolumetric";
	const std::wstring RT_BLOOM_H = L"RenderTargetBloomH";	// 블룸: 밝은 부분을 가로로 흐린 것
	const std::wstring RT_BLOOM = L"RenderTargetBloom";		// 세로까지 흐린 결과 (화면 보정이 더한다)
	const std::wstring MRT_BLOOM_H = L"MultiRenderTargetBloomH";
	const std::wstring MRT_BLOOM = L"MultiRenderTargetBloom";
	const std::wstring RT_EMISSIVE = L"RenderTargetEmissive";
	const std::wstring MRT_EMISSIVE = L"MultiRenderTargetEmissive";
	const std::wstring RT_COMPARE = L"RenderTargetCompare";
	const std::wstring MRT_COMPARE = L"MultiRenderTargetCompare";

	inline constexpr uint32 SHADOW_CASCADE_COUNT = 2;
	inline constexpr uint32 SHADOW_MAP_SIZE = 2048;
	inline constexpr Float SHADOW_DISTANCE = 60.f;
	inline constexpr Float SHADOW_SPLIT_LAMBDA = 0.7f;		// practical split: 1 = logarithmic, 0 = uniform
	inline constexpr Float SHADOW_CASCADE_OVERLAP = 0.3f;
	inline constexpr Float SHADOW_CASTER_MARGIN = 500.f;
	inline constexpr Float SHADOW_MIN_CASTER_TEXELS = 2.f;
	inline constexpr Float SHADOW_DEPTH_BIAS = 0.03f;
	inline constexpr uint32 BAKED_SHADOW_MAP_SIZE = 8192;	// static map, D16 (128MB); Level 3 gives about 0.1 m texels
	inline constexpr Float BAKED_SHADOW_DEPTH_BIAS = 0.0001f;

	inline constexpr uint32 OCCLUSION_DEPTH_BLOCK = 8;		// 줄인 깊이 텍셀 하나가 덮는 View 픽셀 (가로·세로)
	inline constexpr uint32 OCCLUSION_STAGING_COUNT = 3;	// GPU를 기다리지 않고 읽으려고 돌려 쓰는 스테이징 수
	inline constexpr Float OCCLUSION_MAX_EYE_SHIFT = 1.f;	// 깊이를 그린 카메라에서 이만큼(m) 넘게 옮겨진 View(컷 전환)는 그 깊이로 판정하지 않는다

	inline constexpr Float SSAO_RADIUS = 1.5f;		// 샘플 반구 반지름 (월드 m)
	inline constexpr Float SSAO_INTENSITY = 1.5f;	// 차폐 비율에 곱하는 세기
	inline constexpr Float SSAO_BIAS = 0.02f;		// 자기 차폐를 막는 View 깊이 여유 (m)

	inline constexpr Float VOLUMETRIC_INTENSITY = 0.6f;	// 해 색에 곱하는 산란 세기 (정규화 HG x pi 기준, 예전 0.15 x 4)
	inline constexpr Float VOLUMETRIC_DENSITY = 0.003f;		// 평균 공기 밀도 (1/m): 산란과 헤이즈 감쇠 (L7b 선형 합성: 0.006 -> 0.003)
	inline constexpr Float VOLUMETRIC_DISTANCE = 150.f;		// 프록셀 볼륨의 먼 끝 View 깊이 (m), 헤이즈도 여기서 멈춘다
	inline constexpr Float VOLUMETRIC_ANISOTROPY = 0.5f;	// Henyey-Greenstein g: 해 쪽을 볼수록 밝다
	inline constexpr Float VOLUMETRIC_NOISE = 0.5f;			// 밀도를 엔진 3D 노이즈로 흔드는 비율 (0 균일)
	inline constexpr Float VOLUMETRIC_NOISE_SCALE = 1.f / 64.f;	// 노이즈 타일 수 / m (64 m에 한 번)
	// 빔(LIGHT_DESC::beam > 0)이 있는 켜진 스팟을 해와 같은 프록셀 볼륨에 넣는 최대 수 (BeamBuffer 배열 크기와 같게).
	inline constexpr uint32 VOLUMETRIC_BEAM_MAX = 16;
	// 프록셀 격자: 화면 x·y 칸 수(해상도와 무관), View 깊이 슬라이스 수, 슬라이스가 지수로 늘기 시작하는 가까운 깊이 (m).
	inline constexpr uint32 FROXEL_GRID_X = 240;
	inline constexpr uint32 FROXEL_GRID_Y = 135;
	inline constexpr uint32 FROXEL_GRID_Z = 32;
	inline constexpr Float FROXEL_NEAR = 2.f;
	inline constexpr uint32 FROXEL_THREAD_GROUP = 8;		// PostProcessShader FROXEL_THREADS
	inline constexpr Float GLOW_BLOOM = 3.f;				// 발광(RT_EMISSIVE)을 블룸에 넣는 세기, 레벨 블룸 세기와 따로

	inline constexpr uint32 ENVIRONMENT_CAPTURE_SIZE = 128;		// 프로브 캡처 큐브 한 면 (RGBA16F, mip 전체)
	inline constexpr uint32 ENVIRONMENT_MIP_COUNT = 6;			// prefiltered 큐브 mip 수: mip m의 거칠기 = m / (수 - 1)
	inline constexpr uint32 IRRADIANCE_SIZE = 32;				// 확산 조도 큐브 한 면
	inline constexpr uint32 IRRADIANCE_SOURCE_MIP = 4;			// 조도를 합칠 캡처 mip (128 → 8x8 x 6면)
	inline constexpr uint32 BRDF_LUT_SIZE = 128;				// split-sum LUT (NdotV, 거칠기)
	inline constexpr uint32 ENVIRONMENT_SAMPLE_COUNT = 64;		// prefilter GGX 중요도 샘플 수
	inline constexpr uint32 ENVIRONMENT_THREAD_GROUP = 8;		// EnvironmentShader ENVIRONMENT_THREADS
	inline constexpr Float ENVIRONMENT_RECAPTURE_DISTANCE = 8.f;	// 카메라가 프로브에서 이만큼(m) 넘게 옮기면 다시 찍는다
	inline constexpr uint32 ENVIRONMENT_VIEW_INDEX = 0xFFFFu;	// 프로브 면을 그리는 View 번호(RenderTargetManager 사본)

	const std::wstring DEBUG_TILE_TEXTURE{};
	struct RenderTargetDebugTile
	{
		const std::wstring& tag;
		DEFERRED pass;
		const char* label;
		float x;
		float y;
		float size;
	};
	const RenderTargetDebugTile RenderTargetDebugTiles[] =
	{
		// G-buffer
		{ RT_DIFFUSE, DEFERRED::DEBUG, "RT_DIFFUSE  RGBA8 sRGB\nMRT_GameObject #0: linear albedo (tile raw, dark)\nwrite STATIC, NONBLEND, DECAL\nread Render_Lights", 112.5f, 112.5f, 225.f },
		{ RT_NORMAL, DEFERRED::DEBUG, "RT_NORMAL  RGBA16\nMRT_GameObject #1: n*0.5+0.5\nwrite STATIC, NONBLEND, DECAL\nread Render_SSAO, Render_Lights", 112.5f, 337.5f, 225.f },
		{ RT_MATERIAL, DEFERRED::DEBUG, "RT_MATERIAL  RGBA8\nMRT_GameObject #2: metal, rough, AO, sss\nwrite STATIC, NONBLEND, DECAL\nread Render_Lights", 112.5f, 562.5f, 225.f },
		{ RT_DEPTH, DEFERRED::DEPTH_DEBUG, "RT_DEPTH  R32F, log view depth 1-150 m\nMRT_GameObject #3: depth 0..1\nwrite STATIC, NONBLEND, DECAL\nread SSAO, Lights, Bloom, Grade, DEPTH_REDUCE", 112.5f, 787.5f, 225.f },
		// SSAO and lights
		{ RT_AO_RAW, DEFERRED::CHANNEL_DEBUG,"RT_AO_RAW  R8\nMRT_SSAO\nwrite Render_SSAO: SSAO\nread SSAO_BLUR", 337.5f, 112.5f, 225.f },
		{ RT_AO, DEFERRED::CHANNEL_DEBUG,"RT_AO  R8\nMRT_SSAO_BLUR\nwrite Render_SSAO: SSAO_BLUR\nread Render_Lights: DIRECTIONAL", 337.5f, 337.5f, 225.f },
		{ RT_SHADE, DEFERRED::DEBUG, "RT_SHADE  RGBA16F\nMRT_LIGHT #0: diffuse light, no albedo\nwrite Render_Lights\nread Render_Deferred: COMBINED", 337.5f, 562.5f, 225.f },
		{ RT_SPECULAR, DEFERRED::DEBUG, "RT_SPECULAR  RGBA16F\nMRT_LIGHT #1: direct + IBL + local fill\nwrite Render_Lights\nread Render_Deferred: COMBINED", 337.5f, 787.5f, 225.f },
		// Shadows (outside RenderTargetManager)
		{ DEBUG_TILE_TEXTURE, DEFERRED::SHADOW_DEBUG, "BakedShadowMap  D16 8192\nstatic casters, whole level\nwrite Render_Shadows: STATIC bake\nread Lights, Volumetric, Grade", 562.5f, 112.5f, 225.f },
		{ DEBUG_TILE_TEXTURE, DEFERRED::CASCADE0_DEBUG, "ShadowMap [0]  R32 2048, depth^32\nnear cascade, dynamic casters\nwrite Render_Shadows: cascade 0\nread Lights, Bind_ForwardLighting", 562.5f, 337.5f, 225.f },
		{ DEBUG_TILE_TEXTURE, DEFERRED::CASCADE1_DEBUG, "ShadowMap [1]  R32 2048, depth^32\nfar cascade, dynamic casters\nwrite Render_Shadows: cascade 1\nread Lights, Bind_ForwardLighting", 562.5f, 562.5f, 225.f },
		// Screen passes
		{ RT_VOLUMETRIC, DEFERRED::DEBUG,"RT_VOLUMETRIC  RGBA16F (Debug)\nMRT_VOLUMETRIC: froxel light, sun + beams\nwrite Render_Volumetric: FROXEL_RESOLVE\nread DIFF_DEBUG vs RT_COMPARE", 787.5f, 112.5f, 225.f },
		{ DEBUG_TILE_TEXTURE, DEFERRED::FROXEL_DEBUG, "Froxel inject  RGBA16F 240x135x32\nslice 16 (17-20 m): in-scatter / extinction / 2\nwrite Render_Volumetric: FROXEL_INJECT\nread FROXEL_INTEGRATE", 787.5f, 337.5f, 225.f },
		{ RT_EMISSIVE, DEFERRED::DEBUG, "RT_EMISSIVE  R11G11B10F\nMRT_EMISSIVE\nwrite RENDERGROUP::EMISSIVE\nread Render_Bloom: HORIZONTAL, Render_Grade: GRADE", 787.5f, 562.5f, 225.f },
		{ RT_HDR, DEFERRED::DEBUG, "RT_HDR  RGBA16F, HDR (shown clipped at 1)\nscene target: Begin_SceneRenderTarget\nwrite PRIORITY .. EMISSIVE, RT_SCENE copy for DISTORTION\nread Render_Bloom, Render_Grade: GRADE (tone map)", 787.5f, 787.5f, 225.f },
		{ RT_BLOOM_H, DEFERRED::DEBUG, "RT_BLOOM_H  R11G11B10F\nMRT_BLOOM_H\nwrite Render_Bloom: HORIZONTAL\nread VERTICAL", 1012.5f, 112.5f, 225.f },
		{ RT_BLOOM, DEFERRED::DEBUG, "RT_BLOOM  R11G11B10F\nMRT_BLOOM\nwrite Render_Bloom: VERTICAL\nread GRADE", 1012.5f, 337.5f, 225.f },
		{ RT_COMPARE, DEFERRED::DEBUG, "RT_COMPARE  RGBA16F\nMRT_COMPARE: reference of a pass\nwrite Render_Volumetric: 256-step march\nread DIFF_DEBUG", 1012.5f, 562.5f, 225.f },
		{ DEBUG_TILE_TEXTURE, DEFERRED::DIFF_DEBUG, "Diff  max abs(target - RT_COMPARE) x 64\ntarget named by the reference pass\nempty without one", 1012.5f, 787.5f, 225.f },
		// Integrated froxel volume (outside RenderTargetManager)
		{ DEBUG_TILE_TEXTURE, DEFERRED::FROXEL_VOLUME_DEBUG, "Froxel volume  RGBA16F 240x135x32\nlast slice (150 m): scatter / (1-T) / 2\nwrite Render_Volumetric: FROXEL_INTEGRATE\nread Render_Grade: GRADE", 1237.5f, 562.5f, 225.f },
		{ DEBUG_TILE_TEXTURE, DEFERRED::ENVIRONMENT_CAPTURE_DEBUG, "Environment capture  RGBA16F cube 128\nprobe at the camera, HDR, mip 0\nwrite Begin_EnvironmentFace: 1 face/frame\nread PREFILTER, IRRADIANCE", 1462.5f, 112.5f, 225.f },
		{ DEBUG_TILE_TEXTURE, DEFERRED::ENVIRONMENT_PREFILTER_DEBUG, "Prefiltered  RGBA16F cube 128, 6 mips\nroughness 0.2 0.4 / 0.6 1.0 quarters\nwrite Filter_Environment: PREFILTER\nread Lights: env specular", 1462.5f, 337.5f, 225.f },
		{ DEBUG_TILE_TEXTURE, DEFERRED::ENVIRONMENT_IRRADIANCE_DEBUG, "Irradiance  RGBA16F cube 32\ncosine sum of capture mip 4 / pi\nwrite Filter_Environment: IRRADIANCE\nread Lights: ambient", 1462.5f, 562.5f, 225.f },
		{ DEBUG_TILE_TEXTURE, DEFERRED::ENVIRONMENT_BRDF_DEBUG, "BRDF LUT  RG16F 128\nx NdotV, y roughness (up = rough)\nr scale, g bias of f0\nwrite Initialize: BRDF_LUT", 1462.5f, 787.5f, 225.f },
		{ DEBUG_TILE_TEXTURE, DEFERRED::FURNACE_DEBUG, "Furnace  white surface, radiance 1\nx NdotV, y roughness (up = rough)\nleft metal 0, right 1; top IBL, bottom direct\ngrey 0.5 = energy 1, metal (A + B) / 2", 1237.5f, 787.5f, 225.f },
	};
}
