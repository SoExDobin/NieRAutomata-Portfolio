#pragma once
#include "State2B.h"

NS_BEGIN(Client)

class CLIENT_DLL State2B_Ledge final : public State2B
{
public:
	explicit State2B_Ledge(const wstring& tag, const Shared<Pl0000>& owner);
	~State2B_Ledge() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void Late_Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	Bool Find_Ledge();

private:
	Float m_TopY{};			// the ledge's top surface
	Float m_Height{};		// top above the feet when grabbed
	Vector3 m_Facing{};		// into the wall
	Float m_Pull{};			// how far the feet are drawn to the wall during the rise
	Bool m_IsOnTop{ false };

public:
	static Shared<State2B_Ledge> Create(const wstring& tag, const Shared<Pl0000>& owner);
};

NS_END
