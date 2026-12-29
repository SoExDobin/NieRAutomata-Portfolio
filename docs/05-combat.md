# 05 캐릭터 전투 시스템

[← README](../README.md) | [이전: 04 PBR, IBL 조명](04-pbr-ibl.md)

기술: State Machine, Time Scale

무기를 바꿔 가며 콤보를 잇다가 회피하고, 적을 띄워 공중 콤보로 이어 가는 흐름을 목표로 했습니다. 행동이 수시로 바뀌어도 꼬이지 않도록 플레이어 행동을 State로 나누고, 적중과 회피 순간은 Time Scale로 강조했습니다.

## State 구성: `Pl0000StateMachine`

플레이어(2B) 행동은 `State2B`를 상속한 12개 State로 나눴습니다. 각 State가 입력과 애니메이션 진행률을 보고 다음 State를 고릅니다.

| State | 행동 |
| --- | --- |
| `State2B_Idle`, `Walk`, `Run`, `Sprint` | 대기, 이동 |
| `State2B_Jump`, `Ledge` | 점프, 턱 잡기 |
| `State2B_AttackGround`, `AttackAir` | 지상 콤보, 띄운 적을 잇는 공중 콤보 |
| `State2B_Evade` | 회피, 완벽 회피 |
| `State2B_Hit` | 피격 |
| `State2B_PodAttack`, `PodGlide` | Pod 사격, 활강 |

## Hit Stop과 회피 슬로우 모션: `Pl0000::Trigger_GlobalLag`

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
| [`WP0070Body.cpp`](../Client/private/WP0070Body.cpp) (소검 적중), [`PodLaser.cpp`](../Client/private/PodLaser.cpp) | 0.2배, 0.05초 |
| [`WP0220Body.cpp`](../Client/private/WP0220Body.cpp) (대검 적중) | 0.2배, 0.2초 |
| [`State2B_Evade.cpp`](../Client/private/State2B_Evade.cpp) (완벽 회피) | 0.2배, 0.75초 |

- 남은 시간은 배율이 걸리지 않은 실제 시간(`Compute_UnscaledTimeDelta`)으로 줄여, Hit Stop이 배율만큼 길어지지 않습니다.
- 진행 중인 것보다 짧은 요청은 무시하므로, 회피 슬로우 모션 도중의 적중이 슬로우 모션을 끊지 않습니다.
- 완벽 회피는 몸 주변 감지 구(`Pl0000EvadeChecker`, `SphereCollider`)에 적의 공격이 닿았을 때 판정합니다. 무적 시간, 잔상(`Pl0000EvadeGhost`), 약한 색 분리를 함께 겁니다.

## 관련 파일

| 파일 | 내용 |
| --- | --- |
| `Client/private/Pl0000*.cpp`, `State2B_*.cpp` | 플레이어 입력, 이동, 상태 머신, 지상, 공중 콤보, 회피 판정 |
| [`Client/private/WP0070Body.cpp`](../Client/private/WP0070Body.cpp), [`WP0220Body.cpp`](../Client/private/WP0220Body.cpp) | 소검, 대검 판정과 Hit Stop 요청 |
| [`Engine/private/Game.cpp`](../Engine/private/Game.cpp), [`Engine/public/Timer.h`](../Engine/public/Timer.h) | `Set_TimeScale`, `Compute_UnscaledTimeDelta` |
| `Client/private/Em*.cpp`, `StateEm*.cpp` | 일반 몬스터와 보스(Em3000, Em8000) 상태, 패턴 |
| [`Client/private/EmMovement.cpp`](../Client/private/EmMovement.cpp), [`EmLaser.cpp`](../Client/private/EmLaser.cpp), [`EmRing.cpp`](../Client/private/EmRing.cpp) | 보스들이 함께 쓰는 루트 모션 이동, 레이저, 링 패턴 |
| [`Client/private/MonsterSpawner.cpp`](../Client/private/MonsterSpawner.cpp) | 씬에 배치하는 몬스터 스포너 |
| [`Client/private/CameraEventSystem.cpp`](../Client/private/CameraEventSystem.cpp), [`EmCutscene.cpp`](../Client/private/EmCutscene.cpp) | 이벤트 카메라, 보스 등장 연출 |
| [`Client/private/CommunicationUI.cpp`](../Client/private/CommunicationUI.cpp) | Pod 통신 UI, 자막 |
| [`Engine/private/SoundManager.cpp`](../Engine/private/SoundManager.cpp), [`SoundEmitter.cpp`](../Engine/private/SoundEmitter.cpp) | FMOD 사운드, 거리 감쇠 발음체 |
