#pragma once
#include "StateEm3000.h"
#include "EmCutscene.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm3000_Intro final : public StateEm3000
{
public:
	explicit StateEm3000_Intro(const wstring& tag, const Shared<Em3000>& owner);
	~StateEm3000_Intro() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	void Begin_Cutscene();
	void Place_Camera() const;
	void Begin_Hover();
	void Play_EventEffects(Float previous) const;
	// One O-shaped ripple (EmRing ROAR) out of the head.
	void Spread_Ripple(Float endRadius, Float strength) const;
	Vector3 Get_HeadPosition() const;
	// The opera comes in at BgmTime and loops through the fight.
	static void Start_Bgm();
	// e001 seq SpeedTrack: the playback rate at this many clip seconds in.
	static Float Get_HoverRate(Float clipTime);

private:
	EmCutscene m_Cutscene{};
	Bool m_HasEventCamera{ false };
	Float m_Time{};
	Float m_HoverClipTime{ -1.f };	// < 0 until the hover starts
	Vector3 m_Stage{};
	Vector3 m_Forward{};
	int32 m_HeadBoneIndex{ -1 };

	static constexpr Float StageDistance = 20.f;	// from the event's spot on the stage out into the dome
	static constexpr Float HoverRootDistance = 9.f;	// e001's root channel forward, stretched to StageDistance
	static constexpr Float EventTime = 14.f;		// the face cut ends and ev0301 starts (reference 0:22.9)
	static constexpr Float FaceFlashTime = 12.2f;
	static constexpr Float FaceFlashSize = 3.f;
	static constexpr Float EventFps = 60.f;
	static constexpr Float SingTime = EventTime + 172.f / EventFps;
	static constexpr Float BgmTime = SingTime + 1.06f;
	static constexpr Float WarningTime = EventTime + 802.f / EventFps;	// back to the player, the WARNING and the hover

public:
	static Shared<StateEm3000_Intro> Create(const wstring& tag, const Shared<Em3000>& owner);
};

NS_END
