#pragma once
#include "StateEm3000.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm3000_Chase final : public StateEm3000
{
public:
	explicit StateEm3000_Chase(const wstring& tag, const Shared<Em3000>& owner);
	~StateEm3000_Chase() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	Float m_VoiceWait{};	// until the next bark
	Float m_StompWait{};	// until the next stomp roll

	static constexpr Double VoiceMinWait = 2.5;
	static constexpr Double VoiceMaxWait = 4.5;
	static constexpr Double StompChance = 0.5;
	static constexpr Float StompRetryTime = 1.f;

public:
	static Shared<StateEm3000_Chase> Create(const wstring& tag, const Shared<Em3000>& owner);
};

NS_END
