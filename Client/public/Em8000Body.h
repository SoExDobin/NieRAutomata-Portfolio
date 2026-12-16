#pragma once
#include "PartObject.h"
#include "Em8000.h"

NS_BEGIN(Engine)
class SphereCollider;
class SoundEmitter;
NS_END

NS_BEGIN(Client)

class EmLaser;
class MonsterAOE;

class CLIENT_DLL Em8000Body final : public PartObject
{
public:
	explicit Em8000Body();
	explicit Em8000Body(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	explicit Em8000Body(const Em8000Body& rhs);
	~Em8000Body() override = default;

public:
	const TRANSFORM_FRAME& Get_ModelTransform() const;
	Shared<Model> Get_ModelComponent() { return m_Model; }
	void Set_Animation(uint32 animIndex, Float blendDuration, Bool isLoop);
	uint32 Get_CurrentAnimationIndex() const;
	Bool Is_AnimationFinished() const;

public:
	// Where a plate of armour is in the world as the model stands now.
	Vector3 Get_ArmourPosition(uint32 index) const;
	void Break_Armour(uint32 index);
	// After 0540 has thrown the plates off, none is drawn any more.
	void Hide_Armour();
	void Begin_Laser();
	void End_Laser();
	void Play_LoopSound(const wstring& soundTag);
	void Stop_LoopSound();
	void Start_Hum();
	void Power_Down();
	// A one-off sound from the body where its clips' own sounds come from.
	void Play_Sound(const wstring& soundTag) const;
	void Fire_Gun(uint32 pellets, Float spread);
	void Fire_Cone(uint32 count, Bool permanent);
	// Stops everything an interrupted attack left running (dizzy spell, death).
	void End_Attacks();
	void Burst(Float size, Bool atBody);
	// The body's centre (bone3) in the world: the ball's centre once it has curled up.
	Vector3 Get_BodyPosition() const { return Get_BonePosition(m_BodyBoneIndex); }
	// The ball's own spheres are out to hit (rolling, jumping, spinning).
	Bool Is_BallAttacking() const;
	void Set_Lift(Float height);
	void Telegraph();

public:
	HRESULT Initialize_Prototype() override;
	HRESULT Initialize(void* arg) override;
	HRESULT Begin() override;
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

private:
	HRESULT Bind_ShaderResources();
	HRESULT Ready_Components();
	HRESULT Ready_AnimationNotify();
	Vector3 Get_BonePosition(int32 boneIndex) const;
	void Hide_Plate(uint32 index);
	void Burst_Plate(uint32 index) const;
	void Set_Attack(Weak<MonsterAOE> attack, Bool active) const;
	void Spread_Ring(const Vector3& center, Float endRadius, Bool filled = false) const;
	void Throw_Sparks(int32 boneIndex, Float impact, Bool onFloor = true, Float ahead = 0.f) const;
	void Update_Crackle(Float timeDelta);
	Vector3 Get_LaserDirection() const;
	void Track_Eye(Float timeDelta);

private:
	int32					m_RootBoneIndex{ -1 };
	int32					m_BodyBoneIndex{ -1 };
	int32					m_EyeBoneIndex{ -1 };
	array<int32, Em8000::NumArmour> m_ArmourBoneIndices{};
	vector<Bool>			m_HiddenMeshes{};
	Shared<Shader>			m_Shader{ nullptr };
	Shared<Model>			m_Model{ nullptr };
	Shared<SphereCollider>	m_HitBox{ nullptr };
	Shared<SoundEmitter>	m_SoundEmitter{ nullptr };
	Weak<MonsterAOE>		m_BladeAttacks[2]{};
	Weak<MonsterAOE>		m_PressAttack{};
	array<Weak<MonsterAOE>, Em8000::NumTailSpheres> m_TailAttacks{};
	Weak<MonsterAOE>		m_StabAttack{};		// the tail's drill in 0556
	Weak<MonsterAOE>		m_BallAttack{};		// the ball rolling, jumping and spinning into the player
	Weak<MonsterAOE>		m_BallLandAttack{};	// 054A's landing
	Weak<MonsterAOE>		m_SlamAttack{};		// 0530's box where the tail lands
	array<Bool, Em8000::NumArmour> m_PlateHidden{};
	int32					m_GunBoneIndex{ -1 };		// bone32, the centre gun's breech
	int32					m_MuzzleBoneIndex{ -1 };	// bone33, its barrel
	array<int32, 2>			m_BladeBoneIndices{ -1, -1 };
	int32					m_TailBoneIndex{ -1 };
	int32					m_TailTipBoneIndex{ -1 };
	Weak<EmLaser>			m_Laser{};
	Float					m_LaserDrop{};		// the beam's fall per metre out, set when it starts
	uint32					m_LoopSound{};
	uint32					m_HumSound{};
	Float					m_TellAge{ -1.f };	// since the last Telegraph, < 0 when none is running
	Float					m_CrackleWait{};
	Float					m_CrackleSnapWait{};	// until a crackle next snaps
	Vector3					m_EyeFacing{};
	Quaternion				m_EyeTurn{};		// the eye's turn on top of the clip's, in model space

	// The plates' meshes (each a pair: the plate and its rim), in Em8000's armour order.
	static inline const Char* ArmourMeshes[Em8000::NumArmour] = {
		"RightlegParts_000", "RightlegParts_010", "RightlegParts_020",
		"LeftlegParts_000", "LeftlegParts_010", "LeftlegParts_020",
	};
	static constexpr Float BodyRadius = 3.9f;
	static constexpr Float RingSpreadSpeed = 12.f;
	static constexpr Float AreaSpreadSpeed = 160.f;
	static constexpr Float RingDamage = 25.f;
	static inline const Vector3 RingTint{ 1.f, 0.45f, 0.2f };	// the orange rings of the reference video (0:59-1:07)
	static constexpr Float RingBandWidth = 1.5f;
	static constexpr Float RingGlowWidth = 4.f;
	static constexpr Float RingHaze = 1.f;
	static constexpr Float AreaFlame = 5.f;
	static constexpr Float AreaFlash = 20.f;
	static constexpr Float LaserMinReach = 12.f;
	static constexpr Float LaserMaxReach = 30.f;
	static constexpr Float BreakBlastSize = 6.f;
	static constexpr Float GunShotSpeed = 18.f;
	static constexpr Float GunShotDamage = 7.f;
	static constexpr Float GunShotRange = 40.f;
	static constexpr Float MuzzleReach = 1.f;		// on past bone33 to the barrel's mouth
	static constexpr Float ConeShotSpeed = 10.f;
	static constexpr Float ConeShotRange = 35.f;
	static constexpr Float ConeShotAngle = 20.f;	// degrees off the eye's facing at most
	static constexpr Float FootImpact = 1.f;
	static constexpr Float TailImpact = 1.5f;
	static constexpr Float StabImpact = 0.5f;
	static constexpr Float BodyImpact = 2.5f;
	static constexpr Float SparkLift = 0.1f;		// over the floor, so the flash is not cut by it
	static constexpr Float HitSparkAhead = 2.f;
	static constexpr Double CrackleMinWait = 0.04;
	static constexpr Double CrackleMaxWait = 0.1;
	static constexpr Double CrackleMinSize = 1.2;
	static constexpr Double CrackleMaxSize = 2.6;
	static constexpr Double CrackleSpread = 0.6;
	static constexpr Double CrackleSnapMinWait = 0.4;
	static constexpr Double CrackleSnapMaxWait = 1.2;
	// Rings and the shockwave briefly glitch the screen as they are born (EmRing glitch).
	static constexpr Float RingGlitch = 0.5f;
	static constexpr Float AreaGlitch = 0.8f;
	static constexpr Float TellSize = 3.f;
	static constexpr Float EyeTargetHeight = 1.f;	// the player's chest over their feet

public:
	static Shared<Em8000Body> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	Shared<GameObject> Clone(void* arg) override;
};

NS_END
