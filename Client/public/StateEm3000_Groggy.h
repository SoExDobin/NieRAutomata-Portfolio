#pragma once
#include "StateEm3000.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm3000_Groggy final : public StateEm3000
{
public:
	explicit StateEm3000_Groggy(const wstring& tag, const Shared<Em3000>& owner);
	~StateEm3000_Groggy() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	Float m_LoopTime{};

	static constexpr Float LoopDuration = 7.f;
	static constexpr Float BlastSize = 20.f;

public:
	static Shared<StateEm3000_Groggy> Create(const wstring& tag, const Shared<Em3000>& owner);
};

NS_END
