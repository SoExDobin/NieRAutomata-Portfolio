#pragma once
#include "StateEm3000.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm3000_Dead final : public StateEm3000
{
public:
	explicit StateEm3000_Dead(const wstring& tag, const Shared<Em3000>& owner);
	~StateEm3000_Dead() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	Float m_Elapsed{};
	Bool m_Finished{ false };

	// The howl starts at 1550 frame 56 and em3000_runaway_howl lasts 3.1 s.
	static constexpr Float BlastTime = 56.f / 60.f + 3.1f;
	static constexpr Float CryTime = 2.8f;		// em3000_vo_shout (3.4 s) fades from about 2.8 s
	static constexpr Float FinalBlastSize = 12.f;

public:
	static Shared<StateEm3000_Dead> Create(const wstring& tag, const Shared<Em3000>& owner);
};

NS_END
