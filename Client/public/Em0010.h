#pragma once
#include "Monster.h"
#include "Em0010Body.h"

NS_BEGIN(Engine)
class SphereCollider;
NS_END

NS_BEGIN(Client)

class Em0010Body;
class Em0010Movement;

class CLIENT_DLL Em0010 final : public Monster
{
public:
	explicit Em0010();
	explicit Em0010(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	explicit Em0010(const Em0010& rhs);
	~Em0010() override;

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
	const TRANSFORM_FRAME& Get_BodyModelTransform() const override
	{
		return m_MainBody->Get_ModelTransform();
	}
	void TakeDamage(const DAMAGE_INFO& dmgInfo) override;
	void Launch_Up(Float height) override;
	void Slam_Down(const Shared<GameObject>& plunger) override;
	void OnDeath() override;

public:
	Bool Get_Ranged() const { return m_Ranged; }
	void Set_Ranged(Bool ranged) { m_Ranged = ranged; }

public:
	void OnCollisionEnter(const Shared<Collider>& ownCollider, const Shared<Collider>& targetCollider) override;
	void OnCollisionStay(const Shared<Collider>& ownCollider, const Shared<Collider>& targetCollider) override;
	void OnCollisionExit(const Shared<Collider>& ownCollider, const Shared<Collider>& targetCollider) override;

private:
	HRESULT Ready_PartObjects();
	HRESULT Ready_Components();

private:
	Shared<Em0010Body> m_MainBody{nullptr};
	Shared<Em0010Movement> m_Em0010Movement{nullptr};
	Shared<SphereCollider> m_PhysicalZone{nullptr};
	Bool m_Ranged{ false };

public:
	static Shared<Em0010> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	Shared<GameObject> Clone(void* arg) override;
	void Apply_PushoutCorrection(const Vector3& correction) override;
	void OnAttackHit(const Shared<GameObject>& target) override;

	enum class EM0010_STATE
	{
		IDLE = 0,
		WALK_F = 1, WALK_B = 2,
		WALK_L = 3, WALK_R = 4,
		WALK_LOOK_TARGET_L = 5, WALK_LOOK_TARGET_R = 6,
		WALK_END = 7, 

		SPRINT_1 = 9, SPRINT_2 = 10,
		START_SPRINT_1 = 12, START_SPRINT_2 = 13,
		START_SPRINT_3 = 14, SPRINT_END = 15,

		ESCAPE_BACK = 20,	// 0x0041

		HIT_FRONT_1 = 23, HIT_FRONT_2 = 24,
		HIT_FRONT_3 = 25,
		HIT_BACK_1 = 26, HIT_BACK_2 = 27,
		HIT_BACK_3 = 28,
		BACK_DROP_1 = 42, BACK_DROP_2 = 43,
		BACK_DROP_3 = 44,
		AIR_LAUNCH = 58,   // DM_UPPER a0170
		AIR_HOVER = 59,    // DM_UPPER a0171 loop
		AIR_LAND = 60,     // DM_UPPER a0172
		AIR_REHIT = 61,    // DM_UPPER alternate a0173
		AIR_RECOVER = 70,  // DM_UPPER a0180

		DEAD_1 = 74,  // 0x0190
		DEAD_2 = 75,  // 0x0191
		DEAD_3 = 81,  // 0x0300 (original DM_STUN start, not a death motion)

		FOOT_ATTACK = 83,	// 0x0500
		JUMP_TO_1 = 84,		// 0x0502
		JUMP_TO_2 = 85,		// 0x0503
		JUMP_TO_3 = 86,		// 0x0504
		SWING_FRONT = 87,	// 0x0510
		PUNCH_FRONT = 88,	// 0x0512
		SWING_TWICE = 89,

		SHOOT_START = 94,	// 0x0550
		SHOOT_END = 95,		// 0x0551
		SHOOT_LOOP = 96,	// 0x0552
	};

};

NS_END
