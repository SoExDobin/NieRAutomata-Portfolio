#pragma once
#include "StateEm3004.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm3004_Fall final : public StateEm3004
{
public:
	explicit StateEm3004_Fall(const wstring& tag, const Shared<Em3004>& owner);
	~StateEm3004_Fall() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	void Land();

private:
	Bool m_Dropping{ false };
	Bool m_HasFloor{ false };
	Float m_FloorY{};
	Float m_FallSpeed{};
	Float m_HangTime{};

	static constexpr Float HangDuration = 0.5f;		// s under the ceiling before it drops
	static constexpr Float DropGravity = 15.f;		// m/s^2, half the movement's: about 1.4 s down a 14 m drop

public:
	static Shared<StateEm3004_Fall> Create(const wstring& tag, const Shared<Em3004>& owner);
};

NS_END
