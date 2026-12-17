#pragma once
#include "StateEm3000.h"

NS_BEGIN(Client)

class EmLaser;

class CLIENT_DLL StateEm3000_Range final : public StateEm3000
{
public:
	explicit StateEm3000_Range(const wstring& tag, const Shared<Em3000>& owner);
	~StateEm3000_Range() override = default;

private:
	HRESULT Initialize() override;

public:
	Bool StateEnterInvoke() override;
	void Update(Float timeDelta) override;
	void StateExitInvoke() override;

private:
	enum class PATTERN : uint8
	{
		LASER,
		HOMING,
		RING,
		WAVE_BARRAGE,
		STRAIGHT_BARRAGE,	// danmak 2 (05a5-05a7): straight bullets from the ports
		HOWITZER,			// danmak 3 (05c0-05c2): shells lobbed on the 05c1 notifies
		RISING_BARRAGE,
		END
	};
	struct CLIPS
	{
		ANIM start;
		ANIM loop;
		ANIM end;
		Bool hasEnd{ true };
	};

	CLIPS Get_Clips(PATTERN pattern) const;
	void Begin_Attack() const;
	Bool Is_AttackOver() const;
	void End_Attack() const;

	Weak<EmLaser> m_Laser{};

	PATTERN m_Pattern{};
	uint32 m_Visits{};
	Float m_LoopTime{};		// seconds in the loop clip

	static constexpr Float RisingTime = 7.f;	// two turns of 05a1

public:
	static constexpr uint32 PatternCount = ETOI(PATTERN::END);	// its first visits take the patterns in order
	static Shared<StateEm3000_Range> Create(const wstring& tag, const Shared<Em3000>& owner);
};

NS_END
