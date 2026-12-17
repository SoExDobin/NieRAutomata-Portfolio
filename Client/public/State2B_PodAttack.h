#pragma once
#include "State2B.h"

NS_BEGIN(Client)

class PodLaser;

class CLIENT_DLL State2B_PodAttack final : public State2B
{
public:
	explicit State2B_PodAttack(const wstring& tag, const Shared<Pl0000>& owner);
	~State2B_PodAttack() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void Late_Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	void Update_Facing();
	Bool Has_ActionInput() const;

private:
	// pl0000_1200 sways from the recoil until frame 210 of 328, then holds a still pose.
	const Float n_FireEnd = { 210.f / 328.f };
	const Float n_CancelDelay = { 0.2f };

	Weak<PodLaser> m_Laser{};
	Bool m_Fired{ false };
	Float m_SinceFire{};

public:
	static Shared<State2B_PodAttack> Create(const wstring& tag, const Shared<Pl0000>& owner);
};

NS_END
