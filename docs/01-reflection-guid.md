# 01 Reflection, GUID 기반 데이터 관리

[← README](../README.md) | [다음: 02 월드 렌더링 최적화](02-world-rendering.md)

기술: RTTR, GUID, Prefab, Animation Preset

새 클래스는 이름, 부모, 프로퍼티를 적는 등록 코드만 추가하면 저장, 로드 코드를 고치지 않고 Editor와 런타임에서 편집, 저장됩니다. Client는 RTTR 문법을 직접 쓰지 않습니다.

```text
Client/private/reflection/<Type>_Reflection.cpp   ENGINE_REFLECTION_REGISTRATION(Type) { ReflectedTypeBuilder ... }
  → 모듈마다 정적 등록 목록(ModuleReflectionRegistrar)에 모음
  → Collect_ModuleReflection으로 Engine에 한 번에 넘김 (Engine 타입은 rttr_generated/)
  → LevelSerializer: 등록된 프로퍼티를 JSON으로 저장, 복원
  → Editor Inspector: 같은 등록 정보로 편집 UI를 그림
```

## 등록: `ReflectedTypeBuilder`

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

## GUID

- `Guid<Tag>`(`Engine_ID.h`)는 128비트 값이고, `ObjectGuid`, `AssetGuid`, `PrefabGuid`를 태그로 구분해 서로 섞어 쓰지 못하게 합니다.
- 오브젝트는 처음 만들 때 `Create_ObjectGuid`(`CoCreateGuid`)로 GUID를 한 번 받고, 저장 파일에 그대로 남습니다.
- 다른 오브젝트를 가리키는 프로퍼티는 GUID로 저장합니다. 카메라의 `Target`(`Camera_rttr.cpp`), 체력 바의 `Target`(`HpBarWorldUI_Reflection.cpp`, `ReferenceBase = "Entity"`)이 그 예입니다.

## 복원: `LevelSerializer::DeSerializeDocument`

1. JSON을 읽고 `roots`부터 오브젝트를 모두 만들어, 저장된 GUID → 만든 오브젝트 표(`objectGuidMap`)를 채웁니다.
2. 등록된 타입 이름과 만든 Prototype의 타입이 다르면 실패로 보고 되돌립니다(`RollbackLoad`).
3. 프로퍼티를 씁니다. `OBJECT_REF` 값은 표에서 찾아 바꾸므로, Prefab을 여러 번 꺼내 GUID가 새로 생겨도 같은 문서 안의 참조가 새 오브젝트를 가리킵니다. 대상이 없으면 경고만 남깁니다.

## 이 구조 위의 기능

| 기능 | 내용 | 코드 |
| --- | --- | --- |
| 카메라 대상 연결 | Hierarchy에서 끌어 놓은 오브젝트를 GUID로 저장하고, 다시 불러오면 같은 오브젝트를 따라감 | [`Engine/private/rttr_generated/Camera_rttr.cpp`](../Engine/private/rttr_generated/Camera_rttr.cpp) |
| Prefab, 몬스터 스폰 | 스포너 Inspector에서 Prefab과 수량을 고르면 그 Prefab으로 몬스터 생성 | [`Engine/private/PrefabManager.cpp`](../Engine/private/PrefabManager.cpp), [`Client/private/MonsterSpawner.cpp`](../Client/private/MonsterSpawner.cpp) |
| Animation Preset | Reflection에 등록한 AnimationState 값마다 클립을 짝지어 Preset 파일로 저장 | [`Editor/private/AnimationPresetEditor.cpp`](../Editor/private/AnimationPresetEditor.cpp), [`Editor/private/ModelViewer.cpp`](../Editor/private/ModelViewer.cpp) |

## 관련 파일

| 파일 | 내용 |
| --- | --- |
| [`Engine/public/Engine_Reflection.h`](../Engine/public/Engine_Reflection.h), [`Engine_ReflectionRegistration.h`](../Engine/public/Engine_ReflectionRegistration.h), [`Engine_RTTR_Metadata.h`](../Engine/public/Engine_RTTR_Metadata.h) | RTTR을 감춘 등록, 메타데이터 계층, GUID 참조(ObjectRef) |
| [`Engine/public/Engine_ID.h`](../Engine/public/Engine_ID.h), [`Engine/private/Engine_ID.cpp`](../Engine/private/Engine_ID.cpp) | 태그별 GUID 타입과 생성 |
| [`Engine/public/Object.h`](../Engine/public/Object.h) | 리플렉션 기반 `Cast<T>` |
| `Engine/private/TypeCatalog.*`, [`Engine/private/rttr_generated/`](../Engine/private/rttr_generated/) | 엔진 타입 카탈로그와 생성된 등록 코드 |
| [`Client/private/reflection/`](../Client/private/reflection/), [`Client/private/ClientTypeRegistration.cpp`](../Client/private/ClientTypeRegistration.cpp) | Client 타입별 등록 파일 |
| [`Engine/private/LevelSerializer.cpp`](../Engine/private/LevelSerializer.cpp), [`PrefabManager.cpp`](../Engine/private/PrefabManager.cpp) | 씬, Prefab 저장과 복원 |
| `Editor/private/Inspector*.cpp`, [`Hierarchy.cpp`](../Editor/private/Hierarchy.cpp) | 리플렉션으로 그리는 에디터 편집 UI |
