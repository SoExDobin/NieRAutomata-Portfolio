#pragma once
#include "StateEm8000.h"
#include "EmCutscene.h"

NS_BEGIN(Client)

class CLIENT_DLL StateEm8000_Intro final : public StateEm8000
{
public:
	explicit StateEm8000_Intro(const wstring& tag, const Shared<Em8000>& owner);
	~StateEm8000_Intro() override = default;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	// Moves the boss from where it was placed to the foot of its wall and hangs it there.
	void Hang();
	void Land();
	void Place_Camera() const;
	void Set_ChildAt(const wstring& child, const Vector3& worldOffset) const;

private:
	Bool m_Hanging{ false };
	EmCutscene m_Cutscene{};
	Float m_Time{};
	Vector3 m_Landing{};		// where the boss was placed
	Vector3 m_BodyShift{};
	Float m_JumpScale{ 1.f };
	int32 m_BodyBoneIndex{ -1 };

	static constexpr Float JumpTravel = 36.24f;		// 2051's root motion, metres to the boss's side
	static constexpr Float WallGap = 1.2f;
	static constexpr Float OwnerClear = 2.f;		// the boss's feet stay this far out from the wall
	static constexpr Float HangHeight = 26.f;		// 2050: bone1's height over the boss's feet
	static constexpr Float WallSearch = 60.f;

public:
	static Shared<StateEm8000_Intro> Create(const wstring& tag, const Shared<Em8000>& owner);
};

NS_END
