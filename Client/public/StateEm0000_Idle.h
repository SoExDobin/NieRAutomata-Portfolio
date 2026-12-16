#pragma once
#include "StateEm0000.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm0000_Idle final : public StateEm0000
{
public:
	explicit StateEm0000_Idle(const wstring& tag, const Shared<Em0000>& owner);
	~StateEm0000_Idle() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;

private:
	void Update_Visit(Float timeDelta);

private:
	enum class VISIT { REST, WALK, THROW };
	VISIT m_Visit{ VISIT::REST };
	Float m_VisitTime{};		// REST: left to wait; WALK, THROW: spent so far
	Vector3 m_VisitPoint{};

public:
	static Shared<StateEm0000_Idle> Create(const wstring& tag, const Shared<Em0000>& owner);
};

NS_END
