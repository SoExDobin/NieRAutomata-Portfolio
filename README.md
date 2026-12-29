# NieRAutomata-Portfolio

《NieR:Automata》의 폐허 도시와 전투를 DirectX 11 자체 엔진으로 옮긴 학습용 모작입니다. 개인 프로젝트로 엔진과 게임, 에디터, 모델 변환 도구를 모두 만들었습니다. 1차 개발 뒤 데이터 관리, 렌더링, 셰이더 구조를 리팩토링해 맵을 넓혀도 60 FPS 이상을 유지하게 했고, 그 위에 캐릭터 전투를 더했습니다.

- 포트폴리오 페이지: https://soexdobin.xyz/projects/nier-automata/?ref=github
- 리팩토링 영상: https://youtu.be/EFdMzHZHLIs

## 개요

| 항목 | 내용 |
| --- | --- |
| 개발 기간 | 1차 2026.01 ~ 04, 리팩토링 2026.09 ~ 10 |
| 제작 | 개인, 학습 목적 모작 |
| 개발 환경 | C++20, DirectX 11, HLSL |
| 라이브러리 | PhysX, Jolt, RTTR, Recast, FMOD |
| 담당 | Engine, Client, Editor, Launcher, ModelConverter |
| 개발 도구 | GitHub 이슈, PR, Actions 릴리즈 빌드, Obsidian 작업 기록 |

## 전체 흐름

ModelConverter로 변환한 원작 모델을 Editor에서 배치해 씬으로 저장하고, 게임은 그 씬을 불러와 실행합니다. Editor와 게임은 같은 Engine DLL을 씁니다.

- 데이터: 원작 FBX → ModelConverter가 엔진 모델, 애니메이션 바이너리로 변환 → Editor에서 배치, 편집 → 씬, Prefab을 JSON으로 저장 → 게임에서 복원
- 프레임: 오브젝트 Update, LateUpdate → 카메라 행렬 갱신 → FixedUpdate, 물리 → 렌더 그룹 제출 → 충돌 판정 → Draw, Present
- 렌더링: 그림자 → G-buffer → SSAO, Volumetric Light → 조명, 합성 → 반투명, Distortion → 발광 → Bloom, 화면 보정 → UI

## 리팩토링

### 01 Reflection, GUID 기반 데이터 관리

씬 오브젝트, Prefab, Animation Preset에 GUID를 붙여 파일로 저장하고, 프로퍼티는 Reflection 등록 정보로 저장, 복원합니다.

- 결과: 새 클래스는 이름, 부모, 프로퍼티를 적는 등록 코드만 추가하면 저장, 로드 코드를 고치지 않고 Editor에서 바로 편집하고 저장할 수 있습니다.
- 기술 설명: [타입 등록, GUID, 씬 복원, 카메라 대상 연결과 Prefab, Animation Preset](docs/01-reflection-guid.md)

### 02 월드 렌더링 최적화

맵을 변환할 때 메시를 용도대로 나눠, 멀리 있는 타일은 LOD 메시로 그리고, 시야 밖이거나 가려진 메시는 Frustum, Hi-Z Occlusion Culling으로 빼고, 반복 소품은 Instancing으로 한 번에 그립니다.

- 결과: 네 가지를 모두 껐을 때와 켰을 때를 비교하면 폐허 도시(Level 3)는 25 FPS에서 149 FPS로, 놀이공원(Level 4)은 69 FPS에서 169 FPS로 올랐습니다. Release 빌드, 1920×1080, RTX 3060 Laptop GPU에서 측정했습니다.
- 기술 설명: [메시 역할 분류, LOD, Frustum Culling, Hi-Z Occlusion Culling, Instancing, 측정](docs/02-world-rendering.md)

### 03 공용 셰이더 구조와 Render Target 셰이딩

여러 셰이더가 함께 쓰는 값은 Constant Buffer로, 반복 계산은 공용 함수로 Engine이 제공하고, 그리는 순서와 Render Target은 Renderer가 정합니다.

- 결과: Client 셰이더는 공용 파일을 include해 쓰고, Client 오브젝트는 들어갈 렌더 그룹 하나만 고르면 됩니다.
- 기술 설명: [Constant Buffer, 공용 셰이더 함수, 렌더 그룹과 Render Target](docs/03-shader-render-target.md)

## 트러블슈팅

### 04 PBR, IBL 조명

텍스처로 재질 값을 넣은 머리카락이 의도한 색과 음영으로 나오지 않던 문제를 PBR 조명과 IBL로 해결했습니다.

- 결과: 텍스처의 재질 값은 바꾸지 않고도 머리카락이 은색으로 보이고 위아래 명암이 나뉩니다. 드레스와 무기도 같은 조명으로 계산됩니다.
- 기술 설명: [원인, 직접광, 환경 캡처와 필터](docs/04-pbr-ibl.md)

## 캐릭터, 전투 구현

### 05 캐릭터 전투 시스템

플레이어 행동을 12개 State로 나눠 콤보와 회피, 공중 연결을 잇고, 적중과 회피 순간은 Time Scale로 강조합니다.

- 결과: 지상 콤보에서 공중 콤보로, 회피에서 반격으로 끊기지 않고 넘어갑니다.
- 기술 설명: [State 구성, Hit Stop과 회피 슬로우 모션](docs/05-combat.md)

## 작업 방식

### 06 AI 활용

리팩토링은 AI로 빠르게 개발하되 단계마다 검증을 거치는 방식으로 진행했습니다. 작업 기록, 계획 문서, Hook 설정은 이 저장소에 포함하지 않았고, 진행 방식은 [포트폴리오 페이지](https://soexdobin.xyz/projects/nier-automata/?ref=github)의 AI 활용 장에 정리했습니다.

- 작업 단위는 GitHub 이슈로 나눠 체크리스트로 범위를 적고, 기능 브랜치와 PR로 합칠 때 바꾼 내용과 확인 방법을 커밋 메시지와 이슈 댓글에 남겼습니다.
- 작업마다 설계 초안을 쓰고 Phase로 나눴습니다. 각 Phase에 검증과 최적화를 함께 넣어, 시스템 전체 테스트까지 통과해야 Phase가 끝나게 했습니다. 01의 GUID 기반 데이터 관리도 같은 방식으로 진행했습니다.

## 저장소 안내

| 폴더 | 역할 |
| --- | --- |
| `Engine/` | DirectX 11 엔진 DLL. 렌더러, 리소스, 오브젝트, 컴포넌트, 리플렉션, 물리, 사운드 |
| `Client/` | 게임 로직. 플레이어, 몬스터, 보스, 상태 머신, 이펙트, UI, 레벨 |
| `Editor/` | ImGui 기반 에디터. Hierarchy, Inspector, 애니메이션 프리셋, 모델 뷰어 |
| `Launcher/` | 게임 실행 파일 |
| `ModelConverter/` | FBX → 엔진 모델, 애니메이션 바이너리 변환 도구 |
| `Engine/bin/shaders/` | Engine 공용 HLSL 셰이더(Effect 11). `Client/bin/shaders/`에 같은 파일이 복사되어 있고, 맵, 메시, 이펙트 셰이더는 Client에만 있습니다 |

- 엔진, 게임, 에디터, 런처, 모델 변환 도구의 소스만 담았습니다. 원작 자산인 모델, 텍스처, 사운드와 씬 데이터는 뺐기 때문에 저장소만으로는 빌드, 실행되지 않습니다.
- 빌드 구성은 Debug, Development(최적화 + 디버그 도구), Release 세 가지이고, 외부 라이브러리는 `vcpkg.json`으로 받습니다. FMOD SDK는 재배포 대상이 아니라 포함하지 않았습니다.
- 01~05에서 설명하지 않은 코드 위치: [그 밖의 애니메이션, 모델 코드](docs/other-code.md)
