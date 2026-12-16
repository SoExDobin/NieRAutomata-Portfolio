#pragma once
#include "StateEm8000.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm8000_Ball final : public StateEm8000
{
public:
	explicit StateEm8000_Ball(const wstring& tag, const Shared<Em8000>& owner);
	~StateEm8000_Ball() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	enum class PATTERN { UTURN, PRESS, SPIN };
	void Start(ANIM clip, Bool loop = false, Float blend = 0.f);
	void Start_Next();
	void Update_Dash();
	void Update_Press();

private:
	ANIM m_Clip{ ANIM::BALL_IN };
	Float m_Elapsed{};			// since the current clip started
	Float m_Wait{};				// left of the pause before the next attack
	Float m_SpinTime{};
	Float m_RingTimer{};		// left until the spin's next volley
	uint32 m_Rings{};			// thrown in this spin
	Bool m_Returning{};			// the U-turn dash's second roll
	uint32 m_Next{};			// into Cycle

	static constexpr PATTERN Cycle[] = { PATTERN::UTURN, PATTERN::UTURN, PATTERN::PRESS, PATTERN::PRESS, PATTERN::SPIN };
	static constexpr Float WaitTime = 0.8f;
	static constexpr Float DashSteerTime = 44.f / 60.f;		// 0545 sets off (its hit goes on) at 44
	static constexpr Float ReturnSteerTime = 1.f;
	static constexpr Float PressJumpFrame = 24.f;			// 054A leaves the floor at 24
	static constexpr Float PressLandFrame = 91.f;			// and lands at 91 (its wide landing sphere)
	static constexpr Float PressTopFrame = 60.f;			// its ball is in the air from 30 to 90, highest at 60
	static constexpr Float PressAirHalf = 30.f;
	static constexpr Float PressRootSpeed = 9.73f / 73.f;
	static constexpr Float PressMaxScale = 4.f;
	static constexpr Float NearTarget = 2.f;				// closer than this the player is under the ball: no turning
	static constexpr Float SpinTime = 180.f / 60.f;			// TIME_180
	static constexpr Float SpinLap = 60.f / 60.f;			// one lap of 054C (its .anim runs 60 ticks at 60 a second)
	static constexpr uint32 RingShots = 16;
	static constexpr Float RingInterval = 0.15f;			// about 20 volleys, 320 orbs in a spin

public:
	static Shared<StateEm8000_Ball> Create(const wstring& tag, const Shared<Em8000>& owner);
};

NS_END
