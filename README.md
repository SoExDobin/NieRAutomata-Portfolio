# NieR:Automata 모작 — 기술 문서

C++20, DirectX 11 자체 엔진으로 《NieR:Automata》의 폐허 도시와 전투를 학습 목적으로 옮긴 개인 프로젝트의 소스 공개 저장소입니다.

- **[포트폴리오 페이지](https://soexdobin.xyz/projects/nier-automata/)**: 문제, 판단, 결과를 먼저 보는 요약본
- **[리팩토링 영상 (YouTube)](https://youtu.be/EFdMzHZHLIs)**

이 문서는 포트폴리오 페이지와 같은 장 순서로 구조, 데이터 흐름, 핵심 함수를 설명합니다. 페이지에서 궁금한 장이 있으면 이 문서의 같은 번호 장을 읽으면 됩니다.

- 엔진, 게임, 에디터, 런처, 모델 변환 도구의 소스만 담았습니다.
- **게임 리소스(모델, 텍스처, 사운드)와 씬 데이터는 포함하지 않습니다.** 원작 자산이기 때문입니다.
- 코드를 읽기 위한 저장소입니다. 이 저장소만으로는 빌드, 실행되지 않습니다.

## 개요

| 항목 | 내용 |
| --- | --- |
| 개발 기간 | 1차 2026.01 ~ 04, 리팩토링 2026.09 ~ 10 |
| 제작 | 개인, 학습 목적 모작 |
| 개발 환경 | C++20, DirectX 11, HLSL |
| 라이브러리 | PhysX, Jolt, RTTR, Recast, FMOD |
| 담당 | Engine, Client, Editor, Launcher, ModelConverter |
| 개발 도구 | GitHub 이슈, PR, Actions 릴리즈 빌드, Obsidian 작업 기록 |

## 목차

| 장 | 내용 | 시작할 코드 |
| --- | --- | --- |
| [01 Reflection, GUID 기반 데이터 관리](#01-reflection-guid-기반-데이터-관리) | 등록 코드 한 곳으로 씬, Prefab, Animation Preset을 저장, 복원하고 Editor에서 편집 | [Engine_ReflectionRegistration.h](Engine/public/Engine_ReflectionRegistration.h), [LevelSerializer](Engine/private/LevelSerializer.cpp) |
| [02 월드 렌더링 최적화](#02-월드-렌더링-최적화) | 원작 메시 구분을 살려 LOD, Frustum, Hi-Z Occlusion Culling, Instancing 적용 | [WorldMap](Client/private/WorldMap.cpp), [Renderer](Engine/private/Renderer.cpp) |
| [03 공용 셰이더 구조와 Render Target 셰이딩](#03-공용-셰이더-구조와-render-target-셰이딩) | Engine이 Constant Buffer, 공용 함수, Render Target 순서를 제공하고 Client는 그룹만 고름 | [EngineShaderConstantBuffer.hlsli](Engine/bin/shaders/EngineShaderConstantBuffer.hlsli), [Renderer](Engine/private/Renderer.cpp) |
| [04 PBR, IBL 조명](#04-pbr-ibl-조명) | G-buffer의 Metallic, Roughness로 PBR 조명, 카메라 자리 큐브맵으로 IBL | [EngineShaderMaterial.hlsli](Engine/bin/shaders/EngineShaderMaterial.hlsli), [EnvironmentShader.hlsl](Engine/bin/shaders/EnvironmentShader.hlsl) |
| [05 캐릭터 전투 시스템](#05-캐릭터-전투-시스템) | 12개 State로 행동 전환, Time Scale로 Hit Stop과 회피 슬로우 모션 | [Pl0000](Client/private/Pl0000.cpp), [State2B_Evade](Client/private/State2B_Evade.cpp) |
| [06 AI 활용](#06-ai-활용) | 이슈, PR, 작업 기록으로 AI 작업 단위를 나누고 단계마다 검증 | — |

---

## 프로젝트 구성

| 폴더 | 역할 |
| --- | --- |
| `Engine/` | DirectX 11 엔진 DLL. 렌더러, 리소스, 오브젝트, 컴포넌트, 리플렉션, 물리, 사운드 |
| `Client/` | 게임 로직. 플레이어, 몬스터, 보스, 상태 머신, 이펙트, UI, 레벨 |
| `Editor/` | ImGui 기반 에디터. Hierarchy, Inspector, 애니메이션 프리셋, 모델 뷰어 |
| `Launcher/` | 게임 실행 파일 |
| `ModelConverter/` | FBX → 엔진 모델, 애니메이션 바이너리 변환 도구 |
| `Engine/bin/shaders/` | Engine 공용 HLSL 셰이더(Effect 11). `Client/bin/shaders/`에 같은 파일이 복사되어 있고, 맵, 메시, 이펙트 셰이더는 Client에만 있습니다 |

빌드 구성은 Debug, Development(최적화 + 디버그 도구), Release 세 가지이고, 외부 라이브러리는 `vcpkg.json`으로 받습니다. FMOD SDK는 재배포 대상이 아니라 포함하지 않았습니다.

---

## 01 Reflection, GUID 기반 데이터 관리

새 클래스는 이름, 부모, 프로퍼티를 적는 등록 코드만 추가하면 저장, 로드 코드를 고치지 않고 Editor와 런타임에서 편집, 저장됩니다. Client는 RTTR 문법을 직접 쓰지 않습니다.

```text
Client/private/reflection/<Type>_Reflection.cpp   ENGINE_REFLECTION_REGISTRATION(Type) { ReflectedTypeBuilder ... }
  → 모듈마다 정적 등록 목록(ModuleReflectionRegistrar)에 모음
  → Collect_ModuleReflection으로 Engine에 한 번에 넘김 (Engine 타입은 rttr_generated/)
  → LevelSerializer: 등록된 프로퍼티를 JSON으로 저장, 복원
  → Editor Inspector: 같은 등록 정보로 편집 UI를 그림
```

### 등록: `ReflectedTypeBuilder`

```cpp
ENGINE_REFLECTION_REGISTRATION(MonsterSpawner)
{
	ReflectedTypeBuilder<MonsterSpawner>(batch, "MonsterSpawner", "GameObject")
		.Property("Monsters", &MonsterSpawner::Get_Monsters, &MonsterSpawner::Set_Monsters)
			.Meta(AssetType, Asset_Type_Key::Prefab)
		.Property("SpreadRadius", &MonsterSpawner::Get_SpreadRadius, &MonsterSpawner::Set_SpreadRadius)
			.Meta(Min, 0.f)
			.Meta(Max, 100.f);
}
```

- `ENGINE_REFLECTION_REGISTRATION`은 등록 함수를 선언하고, 정적 `ModuleReflectionRegistrar`로 그 함수를 모듈 목록에 넣습니다. 초기화 코드에 타입을 하나씩 적지 않아도 됩니다.
- `.Property(이름, Getter, Setter)`로 프로퍼티를, `.Meta(키, 값)`으로 Inspector 표시 이름, 범위, 에셋 종류 같은 메타데이터를 붙입니다.
- Client 타입 등록 파일은 `Client/private/reflection/`에 74개 있습니다.

### GUID

- `Guid<Tag>`(`Engine_ID.h`)는 128비트 값이고, `ObjectGuid`, `AssetGuid`, `PrefabGuid`를 태그로 구분해 서로 섞어 쓰지 못하게 합니다.
- 오브젝트는 처음 만들 때 `Create_ObjectGuid`(`CoCreateGuid`)로 GUID를 한 번 받고, 저장 파일에 그대로 남습니다.
- 다른 오브젝트를 가리키는 프로퍼티는 GUID로 저장합니다. 카메라의 `Target`(`Camera_rttr.cpp`), 체력 바의 `Target`(`HpBarWorldUI_Reflection.cpp`, `ReferenceBase = "Entity"`)이 그 예입니다.

### 복원: `LevelSerializer::DeSerializeDocument`

1. JSON을 읽고 `roots`부터 오브젝트를 모두 만들어, 저장된 GUID → 만든 오브젝트 표(`objectGuidMap`)를 채웁니다.
2. 등록된 타입 이름과 만든 Prototype의 타입이 다르면 실패로 보고 되돌립니다(`RollbackLoad`).
3. 프로퍼티를 씁니다. `OBJECT_REF` 값은 표에서 찾아 바꾸므로, Prefab을 여러 번 꺼내 GUID가 새로 생겨도 같은 문서 안의 참조가 새 오브젝트를 가리킵니다. 대상이 없으면 경고만 남깁니다.

### 이 구조 위의 기능

| 기능 | 내용 | 코드 |
| --- | --- | --- |
| 카메라 대상 연결 | Hierarchy에서 끌어 놓은 오브젝트를 GUID로 저장하고, 다시 불러오면 같은 오브젝트를 따라감 | `Engine/private/rttr_generated/Camera_rttr.cpp` |
| Prefab, 몬스터 스폰 | 스포너 Inspector에서 Prefab과 수량을 고르면 그 Prefab으로 몬스터 생성 | `Engine/private/PrefabManager.cpp`, `Client/private/MonsterSpawner.cpp` |
| Animation Preset | Reflection에 등록한 AnimationState 값마다 클립을 짝지어 Preset 파일로 저장 | `Editor/private/AnimationPresetEditor.cpp`, `Editor/private/ModelViewer.cpp` |

### 관련 파일

| 파일 | 내용 |
| --- | --- |
| `Engine/public/Engine_Reflection.h`, `Engine_ReflectionRegistration.h`, `Engine_RTTR_Metadata.h` | RTTR을 감춘 등록, 메타데이터 계층, GUID 참조(ObjectRef) |
| `Engine/public/Engine_ID.h`, `Engine/private/Engine_ID.cpp` | 태그별 GUID 타입과 생성 |
| `Engine/public/Object.h` | 리플렉션 기반 `Cast<T>` |
| `Engine/private/TypeCatalog.*`, `Engine/private/rttr_generated/` | 엔진 타입 카탈로그와 생성된 등록 코드 |
| `Client/private/reflection/`, `Client/private/ClientTypeRegistration.cpp` | Client 타입별 등록 파일 |
| `Engine/private/LevelSerializer.cpp`, `PrefabManager.cpp` | 씬, Prefab 저장과 복원 |
| `Editor/private/Inspector*.cpp`, `Hierarchy.cpp` | 리플렉션으로 그리는 에디터 편집 UI |

---

## 02 월드 렌더링 최적화

원작 월드 타일 하나에는 화면용 메시가 300~500개 있고, 메시는 화면용, LOD, 충돌(COL), 인스턴스, 그림자용으로 나뉘어 있습니다. 1차 개발에서는 이를 매 프레임 전부 그려 맵 섹터 3개만 불러와도 draw가 4,000번을 넘었습니다. 그래서 변환 단계에서 메시를 용도대로 나누고, 그리는 양을 줄이는 판정을 차례로 넣었습니다.

```text
FBX 월드 타일
  → ModelConverter / Nier_Fbx_Rule: 메시 이름 토큰으로 역할 분류 (본체, _LOD, _COL, _INST, _SHADOW)
  → WorldMap::Render (타일마다, 렌더 그룹마다)
      1. LOD: 겉보기 크기(반지름 / 거리)로 LOD0~2 선택
      2. 타일 경계 상자 판정 → 보이지 않으면 타일 전체를 건너뜀
      3. 메시 묶음(8×8 격자) 판정 → 메시별 판정
      4. 반복 소품(PROP_BATCH)은 인스턴스 버퍼로 한 번에 그림
  → Game::Is_Visible = Pipeline::Is_Visible(Frustum) && !Renderer::Is_Occluded(Hi-Z)
```

### 메시 역할 분류: `Nier_Fbx_Rule`

메시 이름의 토큰으로 역할을 정합니다. `COL`, `COLLISION`, `HEXGROUND`는 충돌, `LOD`와 숫자는 LOD 단계이고, 그림자용 메시는 LOD 단계가 될 수 없어 LOD보다 먼저 판정합니다. 역할마다 `_LOD`, `_SHADOW`, `_COL`, `_INST` 접미사를 붙여 내보냅니다.

### LOD: `WorldMap`

- 겉보기 크기가 0.70 이상이면 LOD0, 0.35 이상이면 LOD1, 그보다 작으면 LOD2를 그립니다(`Band_From_Size`). 경계에서 깜빡이지 않게 10% 이력(`LOD_HYSTERESIS`)을 둡니다. 내려갈 때는 기준값의 90%보다 작아져야 바뀝니다.
- 소품은 크기에 맞춘 별도 비율(`PROP_LOD_SIZE_SCALE`, 기본 0.7, 0.2)을 씁니다.

### Frustum Culling

타일 상자 → 메시 묶음 상자 → 메시 상자 순서로 판정합니다. 묶음 안에 판정할 메시가 2개 이상일 때만 묶음 상자를 먼저 보고, 묶음이 보이지 않으면 그 안의 메시를 모두 뺍니다. 묶음 격자 8은 Level 3에서 2, 4, 8을 비교해 판정 수가 가장 적은 값으로 골랐습니다.

### Hi-Z Occlusion Culling: `Renderer::Is_Occluded`

1. 화면 깊이를 블록 8×8 단위로 줄여 스테이징 텍스처 3장에 돌려 가며 복사합니다(`Capture_OcclusionDepth`).
2. 다음 프레임에는 아직 읽지 않은 복사본 중 새것부터 보고, GPU가 덜 끝낸 것은 기다리지 않고 넘깁니다(`Read_OcclusionDepth`). 그래서 판정에 쓰는 깊이는 지난 프레임 것입니다.
3. 판정할 상자를 그 깊이를 그린 카메라로 투영하고, 사각형이 4텍셀 안에 들어오는 밉 레벨까지 올라갑니다.
4. 그 범위에서 가장 먼 깊이보다 상자의 가장 가까운 깊이가 더 멀면 가려진 것으로 봅니다. 카메라 뒤로 넘어가거나 화면 밖이면 판정하지 않습니다(보이는 쪽으로 처리).

### Instancing과 그림자 패스

- 풀, 잔해, 가로등처럼 여러 번 놓이는 소품은 원작의 인스턴스 구분대로 `PROP_BATCH`에 모아, LOD 레벨별 인스턴스만 골라 한 번에 그립니다(`Update_PropLods`, `VIBuffer_Instance`).
- 그림자 패스에서는 반 대각선이 캐스케이드 텍셀 몇 개보다 작은 메시를 건너뜁니다(`SHADOW_MIN_CASTER_TEXELS`).

### 측정

Release 빌드, 1920×1080, Intel Core i5-12500H. 항목마다 같은 위치, 같은 시점에서 켠 상태 → 끈 상태입니다. 같은 조건을 다시 재면 ±10% 차이가 있습니다.

| 항목 | 폐허 도시, Level 3 | 놀이공원, Level 4 |
| --- | --- | --- |
| LOD | 149 FPS, 6.7 ms, draw 1,570 → 98 FPS, 10.2 ms, draw 1,802 | 170 FPS, 5.9 ms, draw 1,466 → 145 FPS, 6.9 ms, draw 1,464 |
| Frustum Culling | 151 FPS, 6.6 ms, draw 1,497 → 66 FPS, 15.2 ms, draw 7,690 | 167 FPS, 6.0 ms, draw 1,466 → 98 FPS, 10.2 ms, draw 5,099 |
| Occlusion Culling | 148 FPS, 6.7 ms, draw 1,575 → 93 FPS, 10.8 ms, draw 5,048 | 163 FPS, 6.2 ms, draw 1,463 → 128 FPS, 7.8 ms, draw 3,829 |
| Instancing (CPU 시간) | 8.87 ms, draw 7,227 → 12.38 ms, draw 16,264 | 5.86 ms, draw 4,710 → 6.92 ms, draw 8,407 |
| 네 가지 모두 | 149 FPS, 6.7 ms, draw 1,510 → 25 FPS, 40.2 ms, draw 26,032 | 169 FPS, 5.9 ms, draw 1,441 → 69 FPS, 14.4 ms, draw 9,455 |

- 항목을 하나씩 끄고 1.5초 기다린 뒤 3초 평균을 냈습니다. 수직 동기를 끄고, 그림자와 SSAO는 켰습니다.
- Instancing은 소품을 모두 그리는 조건(Frustum, Occlusion Culling 끔, LOD 켬, 그림자, SSAO, Volumetric Light 끔)에서 Update 시작부터 Present 전까지의 CPU 시간을 2회 평균했습니다.

### 관련 파일

| 파일 | 내용 |
| --- | --- |
| `ModelConverter/Nier_Fbx_Rule.cpp` | 월드 FBX 메시 역할 분류 |
| `Client/private/WorldMap.cpp` | 타일 LOD, 묶음, 메시 판정, 소품 인스턴싱 |
| `Engine/private/Renderer.cpp` | Hi-Z 깊이 캡처, 읽기, `Is_Occluded`, 렌더 그룹 제출 |
| `Engine/private/Pipeline.cpp` | 카메라 행렬과 Frustum 판정 |
| `Engine/public/Engine_Rendering_Const.h` | Occlusion, 그림자, IBL 상수 |
| `Engine/public/Mesh.h`, `StaticMesh.h`, `SkeletalMesh.h`, `InstanceMesh.h` | Mesh 공통 기반과 정적, 스키닝, 인스턴스 메시 분리 |
| `Engine/private/Model.cpp` (`Render_Meshes`) | 연속 재질 바인딩 생략 |
| `Engine/private/VIBuffer_Instance.cpp` | 반복 소품, 이펙트 인스턴싱 |
| `Engine/private/JobManager.cpp`, `ResourceManager.cpp` | 셰이더, 텍스처, 모델 병렬 로딩 |

---

## 03 공용 셰이더 구조와 Render Target 셰이딩

1차 개발에서는 Client 셰이더마다 행렬, 조명 값을 그때그때 선언해, 같은 값이 여러 셰이더에 다른 방식으로 중복됐습니다. 리팩토링에서는 Engine이 공용 값을 Constant Buffer로, 반복 계산을 공용 함수로 제공하고 Client 셰이더는 이를 include해 씁니다.

### Constant Buffer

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

### 공용 셰이더 함수

| 파일 | 내용 |
| --- | --- |
| `EngineShaderMaterial.hlsli` | `Node_` 함수: 노멀 맵, 재질 마스크, G-buffer 쓰기(`Node_WriteGBuffer`), 점광원 감쇠, 캐스케이드 그림자, PBR 조명 |
| `EngineShaderCommon.hlsli`, `EngineShaderDefine.hlsli` | 공통 수학, 정의 |
| `EngineShaderVertex.hlsli`, `EngineShaderScreenPass.hlsli` | 정점 형식, 화면 패스 정점 셰이더 |
| `EngineShaderSceneTexture.hlsli`, `EngineShaderMaterialTexture.hlsli` | Render Target, 재질 텍스처 바인딩 |

### 렌더 그룹과 Render Target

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

### 관련 파일

| 파일 | 내용 |
| --- | --- |
| `Engine/private/Renderer.cpp` | 패스 순서: G-buffer → SSAO → Volumetric → 조명 → 합성 → 반투명, 왜곡 → 발광 → Bloom, 화면 보정 → UI |
| `Engine/private/RenderTarget*.cpp` | Render Target, MRT 관리 |
| `Engine/private/LightManager.cpp`, `Light.cpp` | 방향광, 점광원, 캐스케이드 그림자 |
| `Engine/public/Shader_CBuffer_Define.h`, `Engine_Rendering_Const.h` | 셰이더와 공유하는 Constant Buffer, 상수 |
| `Engine/bin/shaders/DeferredShader.hlsl`, `PostProcessShader.hlsl`, `BloomShader.hlsl` | 디퍼드 조명, SSAO, 후처리, Bloom |
| `Client/bin/shaders/Shader_VtxMesh_Map.hlsl`, `Shader_VtxMeshInstance_Map.hlsl` | 월드 타일 재질. 원작 셰이더 그래프를 패스별로 재구성 |

---

## 04 PBR, IBL 조명

원작 화면과 Blender 렌더를 기준으로 텍스처에 재질 값을 넣었지만, 확산광만 계산하는 기존 식으로는 머리카락이 의도한 색과 음영으로 나오지 않았습니다. 머리카락은 다른 부위보다 Metallic 값이 높아 주변이 비치는 반사가 색을 정하므로, 반사에 쓸 주변 데이터가 필요했습니다. 그래서 Metallic과 Roughness를 G-buffer(`RT_MATERIAL`)에 담아 PBR 조명으로 계산하고, 주변 장면을 큐브맵으로 찍어 반사에 쓰는 IBL을 더했습니다.

```text
// Node_ShadingSurface (EngineShaderMaterial.hlsli)
f0 = lerp(0.04, albedo, metallic)              // DIELECTRIC_F0 = 0.04
environmentBRDF = (A, B)                       // BRDF LUT(N·V, roughness), 준비 전에는 근사식
diffuse  = albedo × (1 - metallic) × (Irradiance(normal) + 직접광)
radiance = Prefilter(reflect(-toEye, normal), mip = roughness × 마지막 mip)
specular = radiance × (f0 × A + B) + 직접광 GGX
```

### 직접광

`Node_DirectLight`가 Cook-Torrance GGX로 계산합니다. 분포는 `Node_DistributionGGX`, 가시성은 `Node_VisibilitySmithGGXCorrelated`, 프레넬은 `Node_FresnelSchlick`입니다.

### 환경 캡처와 필터: `Renderer`

1. 방향광이 있는 화면에서만, 카메라 자리에서 큐브 한 면(128×128, RGBA16F)을 프레임마다 하나씩 찍습니다(`Begin_EnvironmentFace`, `End_EnvironmentFace`). 타이틀, 로딩 화면은 찍지 않습니다.
2. 여섯 면이 모이면 `Filter_Environment`가 `EnvironmentShader.hlsl`의 Compute 패스로 거릅니다.
   - `Prefilter`: 거칠기별 반사 큐브, mip 6단계(mip m의 거칠기 = m / 5)
   - `Irradiance`: 확산 조도 큐브(32×32)
   - `BrdfLut`: split-sum LUT(128×128)
3. 조명 셰이더는 `Bind_Environment`로 이 결과를 받습니다. LUT가 준비되기 전에는 근사식으로 (A, B)를 구합니다(`Node_EnvironmentBRDF`).

### 결과

Metallic이 1에 가까우면 확산광 몫이 거의 0이 되고, 반사 색 f0는 albedo, 곧 머리카락 색이 됩니다. 윗면은 하늘을, 아랫면은 바닥을 비추므로 텍스처의 재질 값을 바꾸지 않고도 머리카락이 은색으로 보이고 위아래 명암이 나뉩니다. 드레스와 무기도 같은 조명으로 계산됩니다.

### 관련 파일

| 파일 | 내용 |
| --- | --- |
| `Engine/bin/shaders/EngineShaderMaterial.hlsli` | `Node_ShadingSurface`, `Node_DirectLight`, `Node_EnvironmentBRDF`, GGX 함수 |
| `Engine/bin/shaders/EnvironmentShader.hlsl` | `BrdfLut`, `Prefilter`, `Irradiance` 패스 |
| `Engine/bin/shaders/DeferredShader.hlsl` | 조명 패스에서 PBR, IBL 적용 |
| `Engine/private/Renderer.cpp` | 환경 큐브 생성, 면 캡처, 필터, 바인딩 |
| `Engine/public/Engine_Rendering_Const.h` | `ENVIRONMENT_CAPTURE_SIZE`, `ENVIRONMENT_MIP_COUNT`, `IRRADIANCE_SIZE`, `BRDF_LUT_SIZE` |

---

## 05 캐릭터 전투 시스템

무기를 바꿔 가며 콤보를 잇다가 회피하고, 적을 띄워 공중 콤보로 이어 가는 흐름을 목표로 했습니다. 행동이 수시로 바뀌어도 꼬이지 않도록 플레이어 행동을 State로 나누고, 적중과 회피 순간은 Time Scale로 강조했습니다.

### State 구성: `Pl0000StateMachine`

플레이어(2B) 행동은 `State2B`를 상속한 12개 State로 나눴습니다. 각 State가 입력과 애니메이션 진행률을 보고 다음 State를 고릅니다.

| State | 행동 |
| --- | --- |
| `State2B_Idle`, `Walk`, `Run`, `Sprint` | 대기, 이동 |
| `State2B_Jump`, `Ledge` | 점프, 턱 잡기 |
| `State2B_AttackGround`, `AttackAir` | 지상 콤보, 띄운 적을 잇는 공중 콤보 |
| `State2B_Evade` | 회피, 완벽 회피 |
| `State2B_Hit` | 피격 |
| `State2B_PodAttack`, `PodGlide` | Pod 사격, 활강 |

### Hit Stop과 회피 슬로우 모션: `Pl0000::Trigger_GlobalLag`

```cpp
void Pl0000::Trigger_GlobalLag(Float timeScale, Float duration)
{
	if (m_IsGlobalLagActive && m_GlobalLagTimer >= duration)
		return;                          // 진행 중인 것보다 짧은 요청은 무시
	m_GlobalLagTimer = duration;
	m_IsGlobalLagActive = true;
	GAME_INSTANCE->Set_TimeScale(timeScale);
}
```

| 호출 위치 | 배율, 시간 |
| --- | --- |
| `WP0070Body.cpp` (소검 적중), `PodLaser.cpp` | 0.2배, 0.05초 |
| `WP0220Body.cpp` (대검 적중) | 0.2배, 0.2초 |
| `State2B_Evade.cpp` (완벽 회피) | 0.2배, 0.75초 |

- 남은 시간은 배율이 걸리지 않은 실제 시간(`Compute_UnscaledTimeDelta`)으로 줄여, Hit Stop이 배율만큼 길어지지 않습니다.
- 진행 중인 것보다 짧은 요청은 무시하므로, 회피 슬로우 모션 도중의 적중이 슬로우 모션을 끊지 않습니다.
- 완벽 회피는 몸 주변 감지 구(`Pl0000EvadeChecker`, `SphereCollider`)에 적의 공격이 닿았을 때 판정합니다. 무적 시간, 잔상(`Pl0000EvadeGhost`), 약한 색 분리를 함께 겁니다.

### 관련 파일

| 파일 | 내용 |
| --- | --- |
| `Client/private/Pl0000*.cpp`, `State2B_*.cpp` | 플레이어 입력, 이동, 상태 머신, 지상, 공중 콤보, 회피 판정 |
| `Client/private/WP0070Body.cpp`, `WP0220Body.cpp` | 소검, 대검 판정과 Hit Stop 요청 |
| `Engine/private/Game.cpp`, `Engine/public/Timer.h` | `Set_TimeScale`, `Compute_UnscaledTimeDelta` |
| `Client/private/Em*.cpp`, `StateEm*.cpp` | 일반 몬스터와 보스(Em3000, Em8000) 상태, 패턴 |
| `Client/private/EmMovement.cpp`, `EmLaser.cpp`, `EmRing.cpp` | 보스들이 함께 쓰는 루트 모션 이동, 레이저, 링 패턴 |
| `Client/private/MonsterSpawner.cpp` | 씬에 배치하는 몬스터 스포너 |
| `Client/private/CameraEventSystem.cpp`, `EmCutscene.cpp` | 이벤트 카메라, 보스 등장 연출 |
| `Client/private/CommunicationUI.cpp` | Pod 통신 UI, 자막 |
| `Engine/private/SoundManager.cpp`, `SoundEmitter.cpp` | FMOD 사운드, 거리 감쇠 발음체 |

---

## 06 AI 활용

리팩토링은 AI로 빠르게 개발하되 단계마다 검증을 거치는 방식으로 진행했습니다. 작업 기록, 계획 문서, Hook 설정은 이 저장소에 포함하지 않았고, 진행 방식은 [포트폴리오 페이지](https://soexdobin.xyz/projects/nier-automata/)의 AI 활용 장에 정리했습니다.

- 작업 단위는 GitHub 이슈로 나눠 체크리스트로 범위를 적고, 기능 브랜치와 PR로 합칠 때 바꾼 내용과 확인 방법을 커밋 메시지와 이슈 댓글에 남겼습니다.
- 작업마다 설계 초안을 쓰고 Phase로 나눴습니다. 각 Phase에 검증과 최적화를 함께 넣어, 시스템 전체 테스트까지 통과해야 Phase가 끝나게 했습니다. 01장의 GUID 기반 데이터 관리도 같은 방식으로 진행했습니다.

---

## 그 밖의 애니메이션, 모델 코드

| 파일 | 내용 |
| --- | --- |
| `ModelConverter/Converter.cpp` | FBX → 엔진 모델, 애니메이션 바이너리 변환 |
| `Engine/private/Model.cpp`, `Animation.cpp`, `Channel.cpp`, `Bone.cpp` | 모델 로드, 키프레임 샘플링, 본 계층 |
| `Engine/private/AnimationTracker.cpp` | 애니메이션 재생, 블렌드 상태 |
| `Editor/private/ModelViewer.cpp`, `AssetBrowser.cpp` | 모델 확인, 에셋 탐색 |
| `Engine/private/PhysicsManager.cpp` | PhysX 씬, 캐릭터 컨트롤러, Jolt 소프트바디를 감춘 관리자 |
| `Engine/private/WorldCollider.cpp` | 원작 COL 메시로 만든 지형 충돌 |
| `Engine/private/CollisionManager.cpp`, `*Collider.cpp` | 공격, 시야, 회피 판정을 PhysX 씬 쿼리로 처리 |
| `Engine/private/SoftBody.cpp` | 머리카락, 치마 본 체인 소프트바디 |
| `Engine/private/Navigation*.cpp`, `NavCell.cpp` | 길찾기용 내비게이션 |
| `Client/private/ThirdPersonCamera.cpp` | 3인칭 카메라 벽, 바닥 충돌 |
