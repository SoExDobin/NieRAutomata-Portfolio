#pragma once
#include "State2B_AttackGround.h"

NS_BEGIN(Client)

class CLIENT_DLL StateA2_AttackGround final : public State2B_AttackGround
{
public:
	explicit StateA2_AttackGround(const wstring& tag, const Shared<Pl0000>& owner);
	~StateA2_AttackGround() override = default;

private:
	HRESULT Initialize() override;

public:
	void Update(Float timeDelta) override;

public:
	static Shared<StateA2_AttackGround> Create(const wstring& tag, const Shared<Pl0000>& owner);
};

NS_END
