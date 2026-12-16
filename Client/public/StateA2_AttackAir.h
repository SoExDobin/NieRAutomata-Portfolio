#pragma once
#include "State2B_AttackAir.h"

NS_BEGIN(Client)

class CLIENT_DLL StateA2_AttackAir final : public State2B_AttackAir
{
public:
	explicit StateA2_AttackAir(const wstring& tag, const Shared<Pl0000>& owner);
	~StateA2_AttackAir() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	void Begin_HeavyDown() override;
	void Begin_RiseCombo();
	void End_Rise();

private:
	Bool m_IsRising{ false };
	Bool m_HasRisen{ false };
	Bool m_RiseCombo{ false };
	Bool m_RiseComboQueued{ false };
	const Float n_RiseComboProgress{ 85.f / 102.f };

public:
	static Shared<StateA2_AttackAir> Create(const wstring& tag, const Shared<Pl0000>& owner);
};

NS_END
