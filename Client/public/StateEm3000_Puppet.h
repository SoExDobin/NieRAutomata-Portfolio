#pragma once
#include "StateEm3000.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm3000_Puppet final : public StateEm3000
{
public:
	explicit StateEm3000_Puppet(const wstring& tag, const Shared<Em3000>& owner);
	~StateEm3000_Puppet() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	Bool m_Summoned{ false };
	Float m_Elapsed{};

	static constexpr Float SummonTime = 56.f / 60.f;

public:
	static Shared<StateEm3000_Puppet> Create(const wstring& tag, const Shared<Em3000>& owner);
};

NS_END
