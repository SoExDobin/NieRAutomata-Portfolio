# 03 공용 셰이더 구조와 Render Target 셰이딩

[← README](../README.md) | [이전: 02 월드 렌더링 최적화](02-world-rendering.md) | [다음: 04 PBR, IBL 조명](04-pbr-ibl.md)

기술: Constant Buffer, HLSL, Deferred Rendering, MRT, Cascaded Shadow Map, SSAO

1차 개발에서는 Client 셰이더마다 행렬, 조명 값을 그때그때 선언해, 같은 값이 여러 셰이더에 다른 방식으로 중복됐습니다. 리팩토링에서는 Engine이 공용 값을 Constant Buffer로, 반복 계산을 공용 함수로 제공하고 Client 셰이더는 이를 include해 씁니다.

## Constant Buffer

C++ 쪽 `Shader_CBuffer_Define.h`의 `alignas(16)` 구조체와 HLSL 쪽 `EngineShaderConstantBuffer.hlsli`의 `cbuffer`가 짝을 이룹니다.

| cbuffer | 용도 |
| --- | --- |
| `MaterialBuffer` | 재질 값 |
| `CameraBuffer`, `ObjectBuffer` | 카메라, 오브젝트 행렬 |
| `LightBuffer`, `ShadowBuffer` | 조명, 캐스케이드 그림자 |
| `ScreenBuffer`, `PostProcessBuffer` | 화면 크기, 후처리 값 |
| `EnvironmentBuffer` | IBL 환경 값 |
| `SkeletalBuffer` | 스키닝 본 행렬 |
| `BeamBuffer` | 레이저 이펙트 |

## 공용 셰이더 함수

| 파일 | 내용 |
| --- | --- |
| [`EngineShaderMaterial.hlsli`](../Engine/bin/shaders/EngineShaderMaterial.hlsli) | `Node_` 함수: 노멀 맵, 재질 마스크, G-buffer 쓰기(`Node_WriteGBuffer`), 점광원 감쇠, 캐스케이드 그림자, PBR 조명 |
| [`EngineShaderCommon.hlsli`](../Engine/bin/shaders/EngineShaderCommon.hlsli), [`EngineShaderDefine.hlsli`](../Engine/bin/shaders/EngineShaderDefine.hlsli) | 공통 수학, 정의 |
| [`EngineShaderVertex.hlsli`](../Engine/bin/shaders/EngineShaderVertex.hlsli), [`EngineShaderScreenPass.hlsli`](../Engine/bin/shaders/EngineShaderScreenPass.hlsli) | 정점 형식, 화면 패스 정점 셰이더 |
| [`EngineShaderSceneTexture.hlsli`](../Engine/bin/shaders/EngineShaderSceneTexture.hlsli), [`EngineShaderMaterialTexture.hlsli`](../Engine/bin/shaders/EngineShaderMaterialTexture.hlsli) | Render Target, 재질 텍스처 바인딩 |

## 렌더 그룹과 Render Target

어떤 그룹을 어떤 순서로 그리고 어느 Render Target에 쓸지는 Engine의 `Renderer`가 정합니다. Client 오브젝트는 `RENDERGROUP`(`PRIORITY, NONLIGHT, STATIC, NONBLEND, DECAL, BLEND, DISTORTION, WORLDUI, UI, EMISSIVE, UI_OVERLAY`) 중 하나만 고릅니다.

| 단계 | Render Target |
| --- | --- |
| G-buffer | `RT_DIFFUSE`, `RT_NORMAL`, `RT_MATERIAL`, `RT_DEPTH` |
| SSAO, Volumetric Light | `RT_AO`, `RT_VOLUMETRIC` |
| 조명 | `RT_SHADE`, `RT_SPECULAR` |
| 합성, 반투명, Distortion | 화면. Distortion은 `RT_SCENE` 사본을 읽음 |
| 발광 | `RT_EMISSIVE` |
| Bloom, 화면 보정 | `RT_BLOOM` → 화면 → UI |

Distortion과 화면 보정은 지금 화면을 읽어 같은 화면에 다시 쓰므로, Engine이 직전에 화면을 `RT_SCENE`에 복사해 두고(`Copy_BoundRenderTarget`) 셰이더는 사본을 읽습니다. 강한 공격에 맞았을 때의 색 분리, Glitch는 Client가 `Game::Start_ScreenGlitch(세기, 시간)` 하나로 요청합니다.

## 관련 파일

| 파일 | 내용 |
| --- | --- |
| [`Engine/private/Renderer.cpp`](../Engine/private/Renderer.cpp) | 패스 순서: G-buffer → SSAO → Volumetric → 조명 → 합성 → 반투명, 왜곡 → 발광 → Bloom, 화면 보정 → UI |
| `Engine/private/RenderTarget*.cpp` | Render Target, MRT 관리 |
| [`Engine/private/LightManager.cpp`](../Engine/private/LightManager.cpp), [`Light.cpp`](../Engine/private/Light.cpp) | 방향광, 점광원, 캐스케이드 그림자 |
| [`Engine/public/Shader_CBuffer_Define.h`](../Engine/public/Shader_CBuffer_Define.h), [`Engine_Rendering_Const.h`](../Engine/public/Engine_Rendering_Const.h) | 셰이더와 공유하는 Constant Buffer, 상수 |
| [`Engine/bin/shaders/DeferredShader.hlsl`](../Engine/bin/shaders/DeferredShader.hlsl), [`PostProcessShader.hlsl`](../Engine/bin/shaders/PostProcessShader.hlsl), [`BloomShader.hlsl`](../Engine/bin/shaders/BloomShader.hlsl) | 디퍼드 조명, SSAO, 후처리, Bloom |
| [`Client/bin/shaders/Shader_VtxMesh_Map.hlsl`](../Client/bin/shaders/Shader_VtxMesh_Map.hlsl), [`Shader_VtxMeshInstance_Map.hlsl`](../Client/bin/shaders/Shader_VtxMeshInstance_Map.hlsl) | 월드 타일 재질. 원작 셰이더 그래프를 패스별로 재구성 |
