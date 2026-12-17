#pragma once
#include "Pl0000Parts.h"

NS_BEGIN(Engine)
class OBBCollider;
class SphereCollider;
class SoftBody;
NS_END


NS_BEGIN(Client)

class CLIENT_DLL WP0070Body final : public Pl0000Parts
{
public:
	explicit WP0070Body();
	explicit WP0070Body(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	explicit WP0070Body(const WP0070Body& rhs);
	~WP0070Body() override = default;

public:
	HRESULT Initialize_Prototype() override;
	HRESULT Initialize(void* arg) override;
	void On_Enable() override;
	void On_Destroy() override;

public:
	void Priority_Update(Float timeDelta) override;
	void Update(Float timeDelta) override;
	void Late_Update(Float timeDelta) override;
	void Fixed_Update(Float fixedDelta) override;
	HRESULT Render() override;
	void Submit_RenderGroup() override;

public:
	void OnCollisionEnter(const Shared<Collider>& ownCollider, const Shared<Collider>& targetCollider) override;
	void OnCollisionStay(const Shared<Collider>& ownCollider, const Shared<Collider>& targetCollider) override;
	void OnCollisionExit(const Shared<Collider>& ownCollider, const Shared<Collider>& targetCollider) override;

public:
	TRANSFORM_FRAME Get_ModelTransform() const { return m_Model->Get_RootTransformVelocity(m_RootBoneIndex); }
	void Set_Sheathing();
	void DrawWP0070();
	Bool Is_Sheathing() const { return m_IsSheathing; }
	void Set_Animation(uint32 animIndex, Float blendDuration, Bool isLoop) override;
	void Begin_LaunchAttack();
	void End_LaunchAttack();
	void Recall_ThrownWeapon();
	Bool Is_Thrown() const { return m_ThrowPhase != THROW_PHASE::ATTACHED; }

public:
	Bool Is_DetachedTransform() const { return Is_Thrown(); }
	void Set_DetachedTransform(Bool isDetached) { if (!isDetached) Recall_ThrownWeapon(); }

private:
	void Active_LightWeapon();
	void DeActive_LightWeapon();
	void Impact_Shockwave(const Vector3& offset);
	void Begin_Throw();
	Bool Is_SphereSwing(uint32 animIndex) const;

private:
	HRESULT Bind_ShaderResources();
	HRESULT Ready_Components();
	HRESULT Ready_AnimationNotify();

private:
	int32 m_RootBoneIndex{};
	int32 m_WeaponBoneIndex{};
	Bool m_IsSheathing{ true };
	Bool m_SnapNextAnimation{ true };
	Shared<OBBCollider> m_AttackCollider{ nullptr };
	Shared<SoftBody> m_SoftBody{ nullptr };
	Vector3 m_PrevAttackPivot{};
	Shared<SphereCollider> m_LaunchCollider{ nullptr };
	unordered_set<RuntimeObjectId> m_HitEntities;
	Bool m_PlayerLaunched{ false };

	enum class THROW_PHASE { ATTACHED, FLYING, STUCK, RETURNING };
	THROW_PHASE m_ThrowPhase{ THROW_PHASE::ATTACHED };
	Vector3 m_ThrowDirection{};
	Matrix m_ThrownBlade{};
	Float m_ThrowElapsed{};
	Bool m_ReturnToSheath{ false };


public:
	static Shared<WP0070Body> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	Shared<GameObject> Clone(void* arg) override;

public:
	enum class WP0070_STATE {
		SHEATHE_LIGHT = 0,
		SHEATHE_HEAVY = 1,

		LIGHT_GROUND1		= 4,
		LIGHT_GROUND2		= 5,
		LIGHT_GROUND3		= 6,
		LIGHT_GROUND4		= 7,
		LIGHT_GROUND5		= 8,
		LIGHT_GROUND6		= 9,
		LIGHT_GROUND7		= 10,

		LIGHT_GROUND_RUN	= 32,
		LIGHT_GROUND_HOLD	= 50,
		
		LIGHT_AIR1			= 20,
		LIGHT_AIR2			= 21,
		LIGHT_AIR3			= 22,

		LIGHT_AIR_DOWN_ENTER	= 34,
		LIGHT_AIR_DOWN_HOLD		= 35,
		LIGHT_AIR_DOWN_END		= 36,

		LIGHT_COMBO			= 45
	};
};

NS_END
