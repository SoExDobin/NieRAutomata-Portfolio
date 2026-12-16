#pragma once
#include "StateEm8000.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm8000_TailStab final : public StateEm8000
{
public:
	explicit StateEm8000_TailStab(const wstring& tag, const Shared<Em8000>& owner);
	~StateEm8000_TailStab() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	void Turn_TailToTarget(Float timeDelta) const;

private:
	Float m_Time{};

	static constexpr Float StabTime = 120.f / 60.f;		// TIME_120: 0556 laps on until this, then ends its lap
	static constexpr Float StabLap = 54.f / 60.f;		// one lap of 0556 (its .anim runs 54 ticks at 60 a second)
	static constexpr Float BehindAngle = 120.f;			// DIR_180 ROT_60: the player this far round starts 055A

public:
	static Shared<StateEm8000_TailStab> Create(const wstring& tag, const Shared<Em8000>& owner);
};

NS_END
