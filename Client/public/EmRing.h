#pragma once
#include "GameObject.h"

NS_BEGIN(Engine)
class Shader;
class Texture;
NS_END

NS_BEGIN(Client)

class CLIENT_DLL EmRing final : public GameObject
{
public:
	enum class MODE : uint8 { BURST, GROUND, AREA, ROAR };

	typedef struct tagEmRingDesc : public GAMEOBJECT_DESC
	{
		MODE mode{ MODE::BURST };
		Weak<GameObject> target{};
		Vector3 start{};			// the centre on the floor
		uint32 count{ 1 };			// BURST: rings in the volley
		Float interval{};			// BURST: seconds between them
		Float startRadius{ 0.5f };	// BURST: every ring's radius as it is born
		Float firstRadius{ 5.f };
		Float lastRadius{ 5.f };
		Float firstFall{ 1.2f };
		Float lastFall{ 1.2f };
		Float endRadius{ 5.f };
		Float spreadSpeed{ 9.f };	// GROUND, AREA, ROAR
		Float bandWidth{};
		Float glowWidth{};
		Float haze{};
		Bool glow{ false };
		Float flame{};
		Float flash{};
		Float glitch{};
		Vector3 tint{ 1.f, 0.4f, 0.3f };
		Float damage{ 25.f };
		wstring burstSound{};
	} EM_RING_DESC;

public:
	explicit EmRing() = default;
	explicit EmRing(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	explicit EmRing(const EmRing& rhs);
	~EmRing() override = default;

public:
	HRESULT Initialize_Prototype() override;
	HRESULT Initialize(void* arg) override;
	void Update(Float timeDelta) override;
	void Late_Update(Float timeDelta) override;
	HRESULT Render() override;
	void Submit_RenderGroup() override;

private:
	struct RING
	{
		Float spreadTime{};			// BURST: flight time before it bursts
		Float endRadius{};
		Float age{ -1.f };			// below zero until it is born
		Float radius{};
		Float height{};				// BURST: its height over the floor
		Float burstAge{ -1.f };		// BURST: time since it burst, below zero while it flies
		Float wallHeight{};
		Float opacity{};
		Bool hasHit{ false };
		Bool done{ false };
		Bool Is_Shown() const { return age >= 0.f && !done; }
	};

	void Update_Ring(RING& ring, Float timeDelta);
	void Hit_Player(RING& ring, Float bandHalfWidth, Bool filled = false);
	void Play_BurstSound(const RING& ring) const;
	void Add_Draw(const Char* pass, uint32 image, uint32 first, uint32 end, Bool light = true,
		const ComPtr<ID3D11ShaderResourceView>& srv = nullptr);
	vector<ComPtr<ID3D11ShaderResourceView>> Find_Images(const wstring& tag) const;
	Bool Is_Burst() const { return m_Desc.mode == MODE::AREA && !m_FlameImages.empty(); }
	Float Get_BandWidth() const { return m_Desc.bandWidth > 0.f ? m_Desc.bandWidth : BandWidth; }
	Float Get_GlowWidth() const { return m_Desc.glowWidth > 0.f ? m_Desc.glowWidth : GlowWidth; }

private:
	Shared<Shader> m_Shader{};
	Shared<Texture> m_Texture{};
	ComPtr<ID3D11Buffer> m_VertexBuffer{};
	EM_RING_DESC m_Desc{};
	vector<RING> m_Rings{};
	Vector3 m_Center{};
	Float m_Age{};
	struct DRAW { const Char* pass; uint32 image, first, count; Bool light; ComPtr<ID3D11ShaderResourceView> srv; };
	array<DRAW, 20> m_Draws{};
	vector<ComPtr<ID3D11ShaderResourceView>> m_FlameImages{};
	vector<ComPtr<ID3D11ShaderResourceView>> m_FlareImages{};
	Float m_FlashRoll{};
	struct PUFF { Vector3 offset; Float delay, rise, size, roll; };
	vector<PUFF> m_Puffs{};
	uint32 m_NumDraws{};

	static constexpr Float BurstStartHeight = 6.9f;		// BURST: the head (0560's attack box height)
	static constexpr Float RiseHeight = 4.f;			// BURST: how far a ring floats up before it falls
	static constexpr Float RisePortion = 0.3f;			// BURST: the share of its flight spent floating up
	static constexpr Float FadeInTime = 0.15f;
	static constexpr Float BurstTime = 0.7f;			// BURST: the fire wall's rise and fade
	static constexpr Float BurstHitWindow = 0.3f;
	static constexpr Float BurstWallHeight = 2.6f;
	static constexpr Float BurstVolume = 0.3f;			// BURST: burstSound, as Bullet's ARC bursts
	static constexpr Float BurstSoundNear = 10.f;
	static constexpr Float BurstSoundFar = 80.f;
	static constexpr Float GlitchTime = 0.3f;
	static constexpr Float BurstRippleSpread = 3.f;
	static constexpr Float BurstRippleWidth = 1.6f;
	static constexpr Float BurstRippleStrength = 0.8f;
	static constexpr Float GroundWallHeight = 0.7f;
	static constexpr Float GroundFadeTime = 0.4f;
	static constexpr Float GroundStartRadius = 1.f;
	static constexpr Float AreaHitTime = 3.f / 60.f;	// AREA: 0500 seq f135-137
	static constexpr Float AreaFadeTime = 0.5f;		// AREA: the lit disc's fade once its rim is out
	static constexpr Float RoarFadeInTime = 0.05f;
	static constexpr Float RoarStartWidth = 0.3f;	// ROAR: its width at birth, a share of bandWidth
	static constexpr Float DiscBrightness = 1.2f;
	static constexpr Float FlameTime = 0.6f;
	static constexpr uint32 PuffCount = 9;
	static constexpr Float PuffDelay = 0.1f;
	static constexpr Float PuffSpread = 1.2f;
	static constexpr Float PuffMinRise = 4.f;
	static constexpr Float PuffMaxRise = 10.f;
	static constexpr Float PuffMinSize = 1.2f;
	static constexpr Float PuffMaxSize = 2.4f;
	static inline const Vector3 FlameTint{ 1.2f, 1.2f, 2.2f };
	static constexpr Float FlashTime = 0.3f;
	static constexpr Float FlashPop = 0.12f;
	static constexpr Float FlashHeight = 2.f;
	static constexpr Float FlashBrightness = 2.5f;	// times the ring's tint (Em8000's: the stomp rings' orange)

	static constexpr Float BandWidth = 0.6f;			// the glowing band's width across the ring
	static constexpr Float GlowWidth = 2.2f;			// GROUND: its soft glow
	static constexpr Float GroundHazeSpread = 1.5f;
	static constexpr Float GroundHazeHeight = 2.f;		// GROUND, AREA: and up off the band, fading upward
	static constexpr Float FloorLift = 0.05f;
	static constexpr Float PlayerRadius = 0.4f;
	static constexpr Float JumpClearance = 0.9f;

	static constexpr uint32 GlowImage = 1;
	static constexpr uint32 FireImage = 5;			// 389/1
	static constexpr uint32 LightningFirst = 7;		// 036/0..5, swapped in turn as on the bullets
	static constexpr uint32 LightningImages = 6;
	static constexpr uint32 HazeImage = 13;			// TSN 004/2
	static constexpr uint32 RippleImage = 14;		// coreeff 007/1: the ripples' ring ("RoarRing" pass)
	static constexpr Float BandBrightness = 4.f;
	static constexpr Float GlowBrightness = 0.8f;
	static constexpr Float FireBrightness = 3.f;

	static constexpr Float RingGlowWidth = 1.f;
	static constexpr Float RingBandWidth = 0.4f;
	static constexpr Float RingCoreWidth = 0.14f;
	static inline const Vector3 RingGlowTint{ 0.75f, 0.03f, 0.08f };	// blended: a colour, not a brightness
	static inline const Vector3 RingBandTint{ 2.4f, 0.2f, 0.3f };
	static inline const Vector3 RingCoreTint{ 6.f, 2.f, 2.2f };
	static constexpr Float HazeWidth = 2.4f;
	static constexpr Float HazeStrength = 1.f;
	static constexpr Float HazeTiling = 0.5f;			// noise repeats per metre along the ring
	static constexpr Float LightningRate = 12.f;		// image swaps per second
	static constexpr Float LightningSize = 1.f;			// one bolt image's square on the ring
	static inline const Vector3 LightningTint{ 1.8f, 0.35f, 0.45f };
	static constexpr Float BirthFlash = 2.f;			// extra lightning as a ring is born, dying away
	static constexpr uint32 MaxLightningTiles = 160;

	static constexpr uint32 Segments = 72;
	static constexpr uint32 VerticesPerLayer = Segments * 6;
	static constexpr uint32 VerticesPerRing = VerticesPerLayer * 10 + MaxLightningTiles * 2 * 6;

public:
	static Shared<EmRing> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	Shared<GameObject> Clone(void* arg) override;
};

NS_END
