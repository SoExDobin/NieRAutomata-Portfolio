# 그 밖의 애니메이션, 모델 코드

[← README](../README.md)

01~05 장에서 설명하지 않은 코드의 위치입니다.

| 파일 | 내용 |
| --- | --- |
| [`ModelConverter/Converter.cpp`](../ModelConverter/Converter.cpp) | FBX → 엔진 모델, 애니메이션 바이너리 변환 |
| [`Engine/private/Model.cpp`](../Engine/private/Model.cpp), [`Animation.cpp`](../Engine/private/Animation.cpp), [`Channel.cpp`](../Engine/private/Channel.cpp), [`Bone.cpp`](../Engine/private/Bone.cpp) | 모델 로드, 키프레임 샘플링, 본 계층 |
| [`Engine/private/AnimationTracker.cpp`](../Engine/private/AnimationTracker.cpp) | 애니메이션 재생, 블렌드 상태 |
| [`Editor/private/ModelViewer.cpp`](../Editor/private/ModelViewer.cpp), [`AssetBrowser.cpp`](../Editor/private/AssetBrowser.cpp) | 모델 확인, 에셋 탐색 |
| [`Engine/private/PhysicsManager.cpp`](../Engine/private/PhysicsManager.cpp) | PhysX 씬, 캐릭터 컨트롤러, Jolt 소프트바디를 감춘 관리자 |
| [`Engine/private/WorldCollider.cpp`](../Engine/private/WorldCollider.cpp) | 원작 COL 메시로 만든 지형 충돌 |
| [`Engine/private/CollisionManager.cpp`](../Engine/private/CollisionManager.cpp), `*Collider.cpp` | 공격, 시야, 회피 판정을 PhysX 씬 쿼리로 처리 |
| [`Engine/private/SoftBody.cpp`](../Engine/private/SoftBody.cpp) | 머리카락, 치마 본 체인 소프트바디 |
| `Engine/private/Navigation*.cpp`, [`NavCell.cpp`](../Engine/private/NavCell.cpp) | 길찾기용 내비게이션 |
| [`Client/private/ThirdPersonCamera.cpp`](../Client/private/ThirdPersonCamera.cpp) | 3인칭 카메라 벽, 바닥 충돌 |
