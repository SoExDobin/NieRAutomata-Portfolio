#pragma once
#include "Pl0000Parts.h"

NS_BEGIN(Engine)
class OBBCollider;
NS_END


NS_BEGIN(Client)

class CLIENT_DLL WP0220Body final : public Pl0000Parts
{
public:
	explicit WP0220Body();
	explicit WP0220Body(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	explicit WP0220Body(const WP0220Body& rhs);
	~WP0220Body() override = default;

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

private:
	void OnCollisionEnter(const Shared<Collider>& ownCollider, const Shared<Collider>& targetCollider) override;
	void OnCollisionStay(const Shared<Collider>& ownCollider, const Shared<Collider>& targetCollider) override;
	void OnCollisionExit(const Shared<Collider>& ownCollider, const Shared<Collider>& targetCollider) override;

private:
	void Active_LightWeapon();
	void DeActive_LightWeapon();
	void Impact_Shockwave(const Vector3& offset);

public:
	void Set_Sheathing();
	void DrawWP0220();
	Bool Is_Sheathing() const { return m_IsSheathing; }
	void Set_Animation(uint32 animIndex, Float blendDuration, Bool isLoop) override;

private:
	HRESULT Bind_ShaderResources();
	HRESULT Ready_Components();
	HRESULT Ready_AnimationNotify();

public:
	static Shared<WP0220Body> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	Shared<GameObject> Clone(void* arg) override;

private:
	int32 m_RootBoneIndex{};
	int32 m_WeaponBoneIndex{};
	Bool m_IsSheathing{ true };
	Bool m_SnapNextAnimation{ true };
	Shared<OBBCollider> m_AttackCollider{nullptr};
	Vector3 m_PrevAttackPivot{};
	unordered_set<RuntimeObjectId> m_HitEntities;
	Bool m_IsLaunchSwing{ false };

public:
	enum class WP0220_STATE {
		SHEATHE_LIGHT = 0,
		SHEATHE_HEAVY = 1,

		LIGHT_GROUND1 = 3,
		LIGHT_GROUND2 = 4,
		LIGHT_GROUND3 = 5,
		LIGHT_GROUND4 = 6,

		HEAVY_GROUND1 = 7,
		HEAVY_GROUND2 = 9,
		HEAVY_GROUND3 = 11,

		HEAVY_GROUND_HOLD_UNFULL		= 13,
		HEAVY_GROUND_HOLD_CYCLE			= 14,
		HEAVY_GROUND_HOLD_NO_CONTACT	= 15,
		HEAVY_GROUND_HOLD_FULL			= 16,
		HEAVY_GROUND_SPRINT				= 17,
		HEAVY_AIR_UP					= 18,

		HEAVY_AIR_DOWN_ENTER			= 19,
		HEAVY_AIR_DOWN_HOLD				= 20,
		HEAVY_AIR_DOWN_END				= 21,

		HEAVY_COMBO						= 35
	};
};

NS_END
