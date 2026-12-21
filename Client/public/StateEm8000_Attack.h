#pragma once
#include "StateEm8000.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm8000_Attack final : public StateEm8000
{
public:
	explicit StateEm8000_Attack(const wstring& tag, const Shared<Em8000>& owner);
	~StateEm8000_Attack() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	ANIM m_Clip{ ANIM::SCISSORS };
	Float m_Elapsed{};
	Float m_SteerTime{};

	static constexpr Float BladeSteerTime = 1.3f;		// 0600/0610 hit at 98 (1.63 s)
	static constexpr Float JumpSteerTime = 1.5f;		// 0605 hits at 112 (1.87 s)
	static constexpr Float StompSteerTime = 0.5f;		// 0500 lands at 129; the stomps turn the body themselves
	static constexpr Float SlamSteerTime = 0.8f;		// 0530 comes down at 65 (1.08 s)
	static constexpr Float TailSteerTime = 1.f;

public:
	static Shared<StateEm8000_Attack> Create(const wstring& tag, const Shared<Em8000>& owner);
};

NS_END
