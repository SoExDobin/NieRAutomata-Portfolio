#pragma once
#include "StateEm0010.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm0010_Dead final : public StateEm0010
{
public:
	explicit StateEm0010_Dead(const wstring& tag, const Shared<Em0010>& owner);
	~StateEm0010_Dead() override;

private:
	HRESULT Initialize() override;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void Late_Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	void Enter_BlowAway();
	void Burst();

private:
	enum class PHASE : uint8 { FALL, LAND, SHATTER };

	PHASE m_Phase{ PHASE::FALL };
	Bool m_BlowAway{ false };
	Float m_Timer{};

	const Float n_BlowSpeed{ 12.f };		// horizontal launch, m/s (about 6 m of flight)
	const Float n_BlowMaxScale{ 2.5f };		// each launch goes 1x..2.5x as far, at random
	const Float n_BlowLift{ 8.f };			// vertical launch, m/s (Movement gravity 30)
	const Float n_MaxAirTime{ 3.f };		// bursts anyway if it never lands
	const Float n_ExplodeSize{ 4.f };

public:
	static Shared<StateEm0010_Dead> Create(const wstring& tag, const Shared<Em0010>& owner);
};

NS_END
