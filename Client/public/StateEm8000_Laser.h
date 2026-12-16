#pragma once
#include "StateEm8000.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm8000_Laser final : public StateEm8000
{
public:
	explicit StateEm8000_Laser(const wstring& tag, const Shared<Em8000>& owner);
	~StateEm8000_Laser() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	Float m_Elapsed{};

	static constexpr Float AimTime = 1.1f;		// it turns until just before 0700's laser flag (80)
	static constexpr Float LeadAngle = 60.f;

public:
	static Shared<StateEm8000_Laser> Create(const wstring& tag, const Shared<Em8000>& owner);
};

NS_END
