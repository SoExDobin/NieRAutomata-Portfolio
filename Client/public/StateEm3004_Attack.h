#pragma once
#include "StateEm3004.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm3004_Attack final : public StateEm3004
{
public:
	explicit StateEm3004_Attack(const wstring& tag, const Shared<Em3004>& owner);
	~StateEm3004_Attack() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;

private:
	enum class PHASE : uint8 { WAIT, START, LOOP, END };

	PHASE m_Phase{ PHASE::WAIT };
	Float m_Wait{};

	static constexpr Float AimWait = 65.f / 60.f;

public:
	static Shared<StateEm3004_Attack> Create(const wstring& tag, const Shared<Em3004>& owner);
};

NS_END
