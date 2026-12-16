#pragma once
#include "StateEm0000.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm0000_Attack final : public StateEm0000
{
public:
	explicit StateEm0000_Attack(const wstring& tag, const Shared<Em0000>& owner);
	~StateEm0000_Attack() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	Float m_LoopTime{};
	const Float n_AimUntil{ 0.35f };	// progress of the wind-up during which it still turns
	const Float n_TrumpetTime{ 3.f };	// EmInfo statue trumpet attack: M1_05b1 LOOP TIME_180

public:
	static Shared<StateEm0000_Attack> Create(const wstring& tag, const Shared<Em0000>& owner);
};

NS_END
