#pragma once
#include "StateEm0000.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm0000_Chase final : public StateEm0000
{
public:
	explicit StateEm0000_Chase(const wstring& tag, const Shared<Em0000>& owner);
	~StateEm0000_Chase() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;

private:
	Float m_FarAttackCheck{};
	const Float n_FarAttackCheckInterval{ 1.f };

public:
	static Shared<StateEm0000_Chase> Create(const wstring& tag, const Shared<Em0000>& owner);
};

NS_END
