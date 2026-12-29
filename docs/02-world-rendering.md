# 02 월드 렌더링 최적화

[← README](../README.md) | [이전: 01 Reflection, GUID 기반 데이터 관리](01-reflection-guid.md) | [다음: 03 공용 셰이더 구조와 Render Target 셰이딩](03-shader-render-target.md)

기술: Frustum Culling, Distance LOD, Hi-Z Occlusion Culling, Instancing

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

## 메시 역할 분류: `Nier_Fbx_Rule`

메시 이름의 토큰으로 역할을 정합니다. `COL`, `COLLISION`, `HEXGROUND`는 충돌, `LOD`와 숫자는 LOD 단계이고, 그림자용 메시는 LOD 단계가 될 수 없어 LOD보다 먼저 판정합니다. 역할마다 `_LOD`, `_SHADOW`, `_COL`, `_INST` 접미사를 붙여 내보냅니다.

## LOD: `WorldMap`

- 겉보기 크기가 0.70 이상이면 LOD0, 0.35 이상이면 LOD1, 그보다 작으면 LOD2를 그립니다(`Band_From_Size`). 경계에서 깜빡이지 않게 10% 이력(`LOD_HYSTERESIS`)을 둡니다. 내려갈 때는 기준값의 90%보다 작아져야 바뀝니다.
- 소품은 크기에 맞춘 별도 비율(`PROP_LOD_SIZE_SCALE`, 기본 0.7, 0.2)을 씁니다.

## Frustum Culling

타일 상자 → 메시 묶음 상자 → 메시 상자 순서로 판정합니다. 묶음 안에 판정할 메시가 2개 이상일 때만 묶음 상자를 먼저 보고, 묶음이 보이지 않으면 그 안의 메시를 모두 뺍니다. 묶음 격자 8은 Level 3에서 2, 4, 8을 비교해 판정 수가 가장 적은 값으로 골랐습니다.

## Hi-Z Occlusion Culling: `Renderer::Is_Occluded`

1. 화면 깊이를 블록 8×8 단위로 줄여 스테이징 텍스처 3장에 돌려 가며 복사합니다(`Capture_OcclusionDepth`).
2. 다음 프레임에는 아직 읽지 않은 복사본 중 새것부터 보고, GPU가 덜 끝낸 것은 기다리지 않고 넘깁니다(`Read_OcclusionDepth`). 그래서 판정에 쓰는 깊이는 지난 프레임 것입니다.
3. 판정할 상자를 그 깊이를 그린 카메라로 투영하고, 사각형이 4텍셀 안에 들어오는 밉 레벨까지 올라갑니다.
4. 그 범위에서 가장 먼 깊이보다 상자의 가장 가까운 깊이가 더 멀면 가려진 것으로 봅니다. 카메라 뒤로 넘어가거나 화면 밖이면 판정하지 않습니다(보이는 쪽으로 처리).

## Instancing과 그림자 패스

- 풀, 잔해, 가로등처럼 여러 번 놓이는 소품은 원작의 인스턴스 구분대로 `PROP_BATCH`에 모아, LOD 레벨별 인스턴스만 골라 한 번에 그립니다(`Update_PropLods`, `VIBuffer_Instance`).
- 그림자 패스에서는 반 대각선이 캐스케이드 텍셀 몇 개보다 작은 메시를 건너뜁니다(`SHADOW_MIN_CASTER_TEXELS`).

## 측정

Release 빌드, 1920×1080, Intel Core i5-12500H, NVIDIA GeForce RTX 3060 Laptop GPU. 항목마다 같은 위치, 같은 시점에서 켠 상태 → 끈 상태입니다. 같은 조건을 다시 재면 ±10% 차이가 있습니다.

| 항목 | 폐허 도시, Level 3 | 놀이공원, Level 4 |
| --- | --- | --- |
| LOD | 149 FPS, 6.7 ms, draw 1,570 → 98 FPS, 10.2 ms, draw 1,802 | 170 FPS, 5.9 ms, draw 1,466 → 145 FPS, 6.9 ms, draw 1,464 |
| Frustum Culling | 151 FPS, 6.6 ms, draw 1,497 → 66 FPS, 15.2 ms, draw 7,690 | 167 FPS, 6.0 ms, draw 1,466 → 98 FPS, 10.2 ms, draw 5,099 |
| Occlusion Culling | 148 FPS, 6.7 ms, draw 1,575 → 93 FPS, 10.8 ms, draw 5,048 | 163 FPS, 6.2 ms, draw 1,463 → 128 FPS, 7.8 ms, draw 3,829 |
| Instancing (CPU 시간) | 8.87 ms, draw 7,227 → 12.38 ms, draw 16,264 | 5.86 ms, draw 4,710 → 6.92 ms, draw 8,407 |
| 네 가지 모두 | 149 FPS, 6.7 ms, draw 1,510 → 25 FPS, 40.2 ms, draw 26,032 | 169 FPS, 5.9 ms, draw 1,441 → 69 FPS, 14.4 ms, draw 9,455 |

- 항목을 하나씩 끄고 1.5초 기다린 뒤 3초 평균을 냈습니다. 수직 동기를 끄고, 그림자와 SSAO는 켰습니다.
- Instancing은 소품을 모두 그리는 조건(Frustum, Occlusion Culling 끔, LOD 켬, 그림자, SSAO, Volumetric Light 끔)에서 Update 시작부터 Present 전까지의 CPU 시간을 2회 평균했습니다.

## 관련 파일

| 파일 | 내용 |
| --- | --- |
| [`ModelConverter/Nier_Fbx_Rule.cpp`](../ModelConverter/Nier_Fbx_Rule.cpp) | 월드 FBX 메시 역할 분류 |
| [`Client/private/WorldMap.cpp`](../Client/private/WorldMap.cpp) | 타일 LOD, 묶음, 메시 판정, 소품 인스턴싱 |
| [`Engine/private/Renderer.cpp`](../Engine/private/Renderer.cpp) | Hi-Z 깊이 캡처, 읽기, `Is_Occluded`, 렌더 그룹 제출 |
| [`Engine/private/Pipeline.cpp`](../Engine/private/Pipeline.cpp) | 카메라 행렬과 Frustum 판정 |
| [`Engine/public/Engine_Rendering_Const.h`](../Engine/public/Engine_Rendering_Const.h) | Occlusion, 그림자, IBL 상수 |
| [`Engine/public/Mesh.h`](../Engine/public/Mesh.h), [`StaticMesh.h`](../Engine/public/StaticMesh.h), [`SkeletalMesh.h`](../Engine/public/SkeletalMesh.h), [`InstanceMesh.h`](../Engine/public/InstanceMesh.h) | Mesh 공통 기반과 정적, 스키닝, 인스턴스 메시 분리 |
| [`Engine/private/Model.cpp`](../Engine/private/Model.cpp) (`Render_Meshes`) | 연속 재질 바인딩 생략 |
| [`Engine/private/VIBuffer_Instance.cpp`](../Engine/private/VIBuffer_Instance.cpp) | 반복 소품, 이펙트 인스턴싱 |
| [`Engine/private/JobManager.cpp`](../Engine/private/JobManager.cpp), [`ResourceManager.cpp`](../Engine/private/ResourceManager.cpp) | 셰이더, 텍스처, 모델 병렬 로딩 |
