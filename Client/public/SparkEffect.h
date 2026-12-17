#pragma once
#include "ParticleEffect.h"

NS_BEGIN(Engine)
class Shader;
class Texture;
class VIBuffer_Particle_Point;
NS_END

NS_BEGIN(Client)

class CLIENT_DLL SparkEffect final : public ParticleEffect
{
public:
	typedef struct tagSparkEffectDesc : public PARTICLE_EFFECT_DESC
	{
		ATK_TYPE atkType{};
		Vector3 position{};
		Quaternion rotation{ 0.f, 0.f, 0.f, 1.f };
		Bool refract{ false };
		Float impact{ 0.f };
		Float electric{ 0.f };
	} SPARK_EFFECT_DESC;

public:
	explicit SparkEffect();
	explicit SparkEffect(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	explicit SparkEffect(const SparkEffect& rhs);
	~SparkEffect() override = default;
	
public:
	HRESULT Initialize_Prototype() override;
	HRESULT Initialize(void* arg) override;
	void On_Destroy() override { ParticleEffect::On_Destroy(); }
	void On_Enable() override { ParticleEffect::On_Enable(); }
	void On_Disable() override { ParticleEffect::On_Disable(); }

public:
	void Priority_Update(Float timeDelta) override;
	void Update(Float timeDelta) override;
	void Late_Update(Float timeDelta) override;
	void Fixed_Update(Float fixedDelta) override;
	void Submit_RenderGroup() override;
	HRESULT Render() override;

private:
	HRESULT Ready_Components();
	HRESULT Bind_ShaderResources();

private:
	struct SPARK
	{
		uint32 frame{};
		Vector3 position{};
		Vector3 velocity{};
		Vector3 direction{};
		Float lifeTime{};
		Float height{};		// length at launch speed
		Float launchSpeed{};
	};
	static constexpr uint32 MaxSparks = 64;
	static constexpr Float StretchScale = 1.6f;
	static constexpr Float StretchMin = 0.35f;
	static constexpr Float StretchMax = 2.5f;
	static constexpr Float DissolveFrom = 0.3f;
	struct SPRAY_SHAPE
	{
		uint32 count{};
		Float spread{}, minSpeed{}, maxSpeed{}, gravity{}, drag{}, life{}, width{};
	};
	static constexpr SPRAY_SHAPE SwordSpray{ 120, 0.55f, 8.f, 22.f, 9.f, 3.f, 0.4f, 0.05f };
	static constexpr SPRAY_SHAPE PodSpray{ 48, 0.6f, 6.f, 14.f, 9.f, 3.f, 0.3f, 0.04f };
	static constexpr SPRAY_SHAPE ImpactSpray{ 128, 0.9f, 6.f, 16.f, 18.f, 1.5f, 0.8f, 0.06f };
	static constexpr uint32 MaxSpray = 384;
	static constexpr Float SprayTrail = 0.035f;
	static inline const Vector4 SprayTint{ 1.f, 0.4f, 0.12f, 3.f };	// cooled colour (a: brightness); they leave white-gold
	static constexpr uint32 ImpactSparks = 32;
	static constexpr Float ImpactMinSpeed = 9.f;
	static constexpr Float ImpactMaxSpeed = 18.f;
	static constexpr Float ImpactMinAngle = 0.25f;
	static constexpr Float ImpactMaxAngle = 1.2f;
	static constexpr Float ImpactGravity = 18.f;
	static constexpr Float ImpactGlowTime = 0.15f;
	static constexpr Float ImpactRefractFrom = 2.f;
	static constexpr Float ImpactGlitch = 0.35f;
	static constexpr Float ImpactGlitchTime = 0.25f;
	static constexpr Float ElectricRate = 30.f;
	static constexpr Float ElectricMinTime = 0.2f;
	static constexpr Float ElectricMaxTime = 0.4f;
	static constexpr uint32 ElectricSparks = 6;
	static inline const Vector4 ElectricTint{ 4.f, 1.8f, 0.8f, 2.5f };
	static inline const Vector4 ElectricSparkTint{ 5.f, 2.25f, 1.f, 4.f };
	// A blow on the floor's sparks, in the same orange.
	static inline const Vector4 ImpactSparkTint{ 5.f, 2.25f, 1.f, 4.f };
	enum FLARE_IMAGE : uint32 { FLARE_STARBURST = 0, FLARE_CROSS = 3, FLARE_GLOW = 4, FLARE_END = 6 };
	static constexpr Float FlareTime = 0.3f;
	static constexpr Float FlareSize = 1.5f;
	static constexpr Float GlintSize = 0.3f;
	static constexpr Float GlintRate = 9.f;
	static inline const Vector4 FlareTint{ 3.f, 1.35f, 0.6f, 1.f };
	static inline const Vector4 ElectricGlowTint{ 1.2f, 0.54f, 0.24f, 1.f };
	// The white-hot flash at a Pod hit that the sparks fly out of.
	static constexpr Float GlowTime = 0.1f;
	static constexpr Float GlowSize = 0.8f;
	static constexpr Float RefractTime = 0.45f;
	static constexpr Float RefractSize = 3.f;
	static constexpr Float RefractStrength = 4.f;
	static constexpr Float RefractEmissive = 1.f;
	static constexpr Float RefractLift = 1.5f;
	enum SLASH_FRAME : uint32 { SLASH_BURST, SLASH_LINE, SLASH_HAZE, SLASH_SPARKS, SLASH_END };
	static constexpr Float SlashTime = 0.15f;
	// The line covers about 3/4 of its frame, so a 5 m quad shows a cut about 3.75 m long.
	static constexpr Float SlashLength = 5.f;
	static constexpr uint32 NumLineSparks = 3;

	Shared<Shader> m_Shader{ nullptr };
	Shared<Texture> m_Texture{ nullptr };
	Shared<VIBuffer_Particle_Point>  m_Buffer{ nullptr };
	SPARK m_Sparks[MaxSparks]{};
	uint32 m_NumSparks{};
	SPRAY_SHAPE m_Spray{};		// count 0: no spray
	Vector3 m_SprayAxis{};
	Bool m_AnchorBottom{ false };
	Bool m_Refract{ false };
	Float m_Impact{ 0.f };
	Float m_Gravity{ 6.f };
	Float m_Electric{ 0.f };
	uint32 m_ElectricFrame{};
	Float m_ElectricRoll{};
	uint32 m_ElectricLevel{};
	wstring m_ElectricPath{};
	uint32 m_ElectricFrames{};
	ComPtr<ID3D11ShaderResourceView> m_FlareSRVs[FLARE_END]{};
	Float m_FlareRoll{};
	Bool Is_Glowing() const { return m_Impact > 0.f || m_Electric > 0.f; }
	Float m_Duration{ 0.f };
	Vector3 m_HitPosition{};
	Float m_Age{ 0.f };
	ComPtr<ID3D11ShaderResourceView> m_SlashSRVs[SLASH_END]{};
	Vector3 m_SlashAxis{};
	Float m_SlashRoll{ 0.f };
	Float m_LineSparkOffsets[NumLineSparks]{};

public:
	static Shared<SparkEffect> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	Shared<GameObject> Clone(void* arg) override;
};

NS_END
