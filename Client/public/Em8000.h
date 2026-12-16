#pragma once
#include "Monster.h"

NS_BEGIN(Engine)
class SphereCollider;
NS_END

NS_BEGIN(Client)

class Em8000Body;
class EmMovement;
class MonsterHitBox;

class CLIENT_DLL Em8000 final : public Monster
{
public:
	// State tags of the boss state machine.
	enum class EM8000_STATE { IDLE, MOVE, ATTACK, LASER, GROGGY, DEAD, INTRO, TAIL_STAB, GUN, BALL };

	enum class EM8000_ANIM
	{
		IDLE = 0,				// 0000
		MOVE_F_START = 1,		// 0010 hover forward
		MOVE_F_LOOP = 2,		// 0011
		MOVE_F_END = 3,			// 0012
		MOVE_B_START = 4,		// 0013 hover back
		MOVE_B_LOOP = 5,		// 0014
		MOVE_B_END = 6,			// 0015
		MOVE_L_START = 7,		// 0016 hover left
		MOVE_L_LOOP = 8,		// 0017
		MOVE_L_END = 9,			// 0018
		MOVE_R_START = 10,		// 0019 hover right
		MOVE_R_LOOP = 11,		// 001a
		MOVE_R_END = 12,		// 001b
		DEAD = 13,				// 0190
		GROGGY_IN = 14,			// 0300
		GROGGY_LOOP = 15,		// 0301
		GROGGY_END = 16,		// 0302
		JUMP_PRESS = 17,		// 0500
		STOMP_A = 18,			// 0560
		STOMP_B = 19,			// 0561
		SCISSORS = 20,			// 0600
		JUMP_SCISSORS = 21,		// 0605
		BLADE_SLAM = 22,		// 0610
		LASER_START = 23,		// 0700
		LASER_LOOP = 24,		// 0701
		LASER_END = 25,			// 0702
		TAIL_SWEEP = 26,		// 0520 tail swung round
		TAIL_STAB_START = 27,	// 0555 turns to bring the tail's drill round
		TAIL_STAB_END = 28,		// 0557 turns back
		TAIL_STAB_LOOP = 29,	// 0556 one stab a lap
		SPIN_FIRE_START = 30,	// 0703
		SPIN_FIRE_LOOP = 31,	// 0704 fires as it spins
		SPIN_FIRE_END = 32,		// 0705
		SHOTGUN_START = 33,		// 0720
		SHOTGUN_LOOP = 34,		// 0721 one blast a lap
		SHOTGUN_END = 35,		// 0722
		INTRO_HANG = 36,		// 2050 hanging on the building
		INTRO_JUMP = 37,		// 2051 the jump down to the field
		TAIL_STAB_BACK = 38,	// 055a the drill brought up at the player behind
		BALL_IN = 39,			// 0540 sheds the armour and curls up into the ball
		BALL_IDLE = 40,			// 0542
		BALL_DASH_START = 41,	// 0545 winds up and sets off rolling
		BALL_DASH_LOOP = 42,	// 0546 rolls on
		BALL_DASH_TURN = 43,	// 0547 the U-turn
		BALL_DASH_END = 44,		// 0548 hops and brakes
		BALL_DIZZY = 45,		// 0320 wobbles after the U-turn dash
		BALL_PRESS = 46,		// 054a the blade type's ball jump press
		BALL_SPIN_START = 47,	// 054b
		BALL_SPIN_LOOP = 48,	// 054c spins on the spot
		BALL_SPIN_END = 49,		// 054d
		TAIL_SLAM = 50,
		BALL_OUT = 51,
	};

	enum class ATTACK { SCISSORS, BLADE_SLAM, JUMP_SCISSORS, JUMP_PRESS, STOMP, TAIL_SWEEP, TAIL_SLAM, SHOTGUN, SPIN_FIRE };

	static constexpr uint32 NumArmour = 6;
	static inline const Char* ArmourBones[NumArmour] = { "bone1570", "bone1586", "bone1602", "bone1826", "bone1842", "bone1858" };
	static constexpr uint32 NumTailSpheres = 7;
	static constexpr Float SlamReach = 14.f;
	static constexpr Float SlamHeight = 2.f;
	static inline const Vector3 SlamExtents{ 2.f, 2.f, 10.f };
	static constexpr Float StabInset = 2.f;
	static inline const Vector3 StabExtents{ 1.6f, 5.f, 2.f };

public:
	explicit Em8000() = default;
	explicit Em8000(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	explicit Em8000(const Em8000& rhs);
	~Em8000() override = default;

public:
	HRESULT Initialize_Prototype() override;
	HRESULT Initialize(void* arg) override;
	void On_Destroy() override;

public:
	void Priority_Update(Float timeDelta) override;
	void Update(Float timeDelta) override;
	void Late_Update(Float timeDelta) override;
	void Fixed_Update(Float fixedDelta) override;
	HRESULT Render() override;
	void Submit_RenderGroup() override;

public:
	const TRANSFORM_FRAME& Get_BodyModelTransform() const override;
	void TakeDamage(const DAMAGE_INFO& dmgInfo) override;
	void OnDeath() override;

public:
	Bool Change_State(EM8000_STATE state);
	Bool Is_State(EM8000_STATE state) const;
	Shared<Em8000Body> Get_Body() const { return m_MainBody; }
	ATTACK Get_NextAttack() const { return m_NextAttack; }
	void Set_NextAttack(ATTACK attack) { m_NextAttack = attack; }
	Bool Is_ArmourBroken(uint32 index) const { return index < NumArmour && m_ArmourHp[index] <= 0.f; }
	Bool Is_BallDue() const { return m_BallDue && !m_BallForm; }
	Bool Is_BallForm() const { return m_BallForm; }
	// 0540 sheds the plates still on: they take no more hits and break no dizzy spell.
	void Enter_BallForm();
	static void Start_Bgm();
	static constexpr SOUNDCHANNEL BgmChannel = SOUNDCHANNEL::CHANNEL_23;
	static constexpr Float BgmVolume = 0.32f;		// level with the boss opera (BGM_Bt_Opera at 0.5)
	static constexpr uint32 BgmLoopStartMs = 20000;
	static constexpr Float BgmFadeOutTime = 3.f;

public:
	Float Get_MaxHp() const { return m_MaxHp; }
	void Set_MaxHp(Float maxHp) { m_MaxHp = maxHp; m_Hp = maxHp; }
	Float Get_ArmourHp() const { return m_ArmourMaxHp; }
	void Set_ArmourHp(Float armourHp);
	Float Get_GroggyTime() const { return m_GroggyTime; }
	void Set_GroggyTime(Float seconds) { m_GroggyTime = seconds; }
	Float Get_GroggyDamageScale() const { return m_GroggyDamageScale; }
	void Set_GroggyDamageScale(Float scale) { m_GroggyDamageScale = scale; }
	Float Get_StompRingRadius() const { return m_StompRingRadius; }
	void Set_StompRingRadius(Float radius) { m_StompRingRadius = radius; }
	Float Get_PressAreaRadius() const { return m_PressAreaRadius; }
	void Set_PressAreaRadius(Float radius) { m_PressAreaRadius = radius; }
	Float Get_LaserWidth() const { return m_LaserWidth; }
	void Set_LaserWidth(Float width) { m_LaserWidth = width; }
	Float Get_LaserLength() const { return m_LaserLength; }
	void Set_LaserLength(Float length) { m_LaserLength = length; }
	Float Get_TailTurnSpeed() const { return m_TailTurnSpeed; }
	void Set_TailTurnSpeed(Float degrees) { m_TailTurnSpeed = degrees; }
	// Inspector: the share of MaxHp at or under which it turns into the ball for good.
	Float Get_RageHpRatio() const { return m_RageHpRatio; }
	void Set_RageHpRatio(Float ratio) { m_RageHpRatio = ratio; }
	// Inspector: how much higher than the clip's own 10 m the ball's jump press (054A) goes.
	Float Get_BallPressLift() const { return m_BallPressLift; }
	void Set_BallPressLift(Float height) { m_BallPressLift = height; }
	Float Get_EyeTrackAngle() const { return m_EyeTrackAngle; }
	void Set_EyeTrackAngle(Float degrees) { m_EyeTrackAngle = degrees; }
	Float Get_EyeTrackSpeed() const { return m_EyeTrackSpeed; }
	void Set_EyeTrackSpeed(Float degrees) { m_EyeTrackSpeed = degrees; }

public:
	void OnCollisionEnter(const Shared<Collider>& ownCollider, const Shared<Collider>& targetCollider) override;
	void OnCollisionStay(const Shared<Collider>& ownCollider, const Shared<Collider>& targetCollider) override;
	void OnCollisionExit(const Shared<Collider>& ownCollider, const Shared<Collider>& targetCollider) override;

private:
	HRESULT Ready_PartObjects();
	HRESULT Ready_Components();
	// The unbroken plate whose sphere the hit landed on, or NumArmour for the body.
	uint32 Find_HitArmour(const Vector3& hitPosition) const;
	void Break_Armour(uint32 index);

private:
	Shared<Em8000Body> m_MainBody{ nullptr };
	Shared<EmMovement> m_Movement{ nullptr };
	Shared<SphereCollider> m_PhysicalZone{ nullptr };
	array<Weak<MonsterHitBox>, NumArmour> m_ArmourHitBoxes{};
	array<Float, NumArmour> m_ArmourHp{};
	uint32 m_BrokenArmour{};
	Bool m_GroggyDue{ false };
	Bool m_BallDue{ false };
	Bool m_BallForm{ false };
	ATTACK m_NextAttack{ ATTACK::JUMP_PRESS };

	Float m_ArmourMaxHp{ 600.f };
	Float m_GroggyTime{ 5.f };
	Float m_GroggyDamageScale{ 2.f };
	Float m_StompRingRadius{ 32.f };
	Float m_PressAreaRadius{ 26.f };
	Float m_LaserWidth{ 2.f };			// on request (2026-10-15); Em3000's beams are 0.7
	Float m_LaserLength{ 80.f };
	Float m_TailTurnSpeed{ 40.f };
	Float m_RageHpRatio{ 0.3f };		// "HP 30% 이하" (2026-10-16)
	Float m_BallPressLift{ 6.f };
	// "always looking at the player" (2026-10-16); not source data.
	Float m_EyeTrackAngle{ 60.f };
	Float m_EyeTrackSpeed{ 180.f };

	static constexpr uint32 ArmourPerGroggy = 3;

public:
	static Shared<Em8000> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	Shared<GameObject> Clone(void* arg) override;
};

NS_END
