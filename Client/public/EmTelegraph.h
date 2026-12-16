#pragma once
#include "ParticleEffect.h"

NS_BEGIN(Engine)
class Model;
class PartObject;
class Shader;
class Texture;
class VIBuffer_Particle_Point;
NS_END

NS_BEGIN(Client)

class CLIENT_DLL EmTelegraph final : public ParticleEffect
{
public:
	typedef struct tagEmTelegraphDesc : public PARTICLE_EFFECT_DESC
	{
		Weak<PartObject> body{};
		Weak<Model> model{};
		int32 eyeBone{ -1 };
		int32 headBone{ -1 };
		Float eyeReach{};
		Float size{ 1.f };
	} EM_TELEGRAPH_DESC;

public:
	explicit EmTelegraph() = default;
	explicit EmTelegraph(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	explicit EmTelegraph(const EmTelegraph& rhs);
	~EmTelegraph() override = default;

public:
	static void Play(const Shared<PartObject>& body, const Shared<Model>& model, Float size = 1.f,
		const wstring& soundTag = L"Em_Tele", Float eyeReach = 0.f);
	static Vector4 Eye_Color(Float tellAge);
	static HRESULT Render_Eyes(const Shared<Model>& model, const Shared<Shader>& shader, Float tellAge);
	// Advances a body's tell age by timeDelta; back to -1 once the tell is over.
	static void Advance_Tell(Float& tellAge, Float timeDelta);

	static constexpr Float TellTime = 0.35f;

public:
	HRESULT Initialize_Prototype() override;
	HRESULT Initialize(void* arg) override;
	void Update(Float timeDelta) override;
	void Submit_RenderGroup() override;
	HRESULT Render() override;

private:
	HRESULT Ready_Components();

private:
	Shared<Shader> m_Shader{ nullptr };
	Shared<Texture> m_Texture{ nullptr };
	Shared<VIBuffer_Particle_Point> m_Buffer{ nullptr };
	EM_TELEGRAPH_DESC m_Desc{};
	Float m_Age{};

	static constexpr Float StreakWidth = 4.4f;
	static constexpr Float StreakHeight = 0.05f;	// screen heights; the streak frame fades out well inside it
	static constexpr Float CameraLift = 0.6f;
	static inline const Vector4 StreakTint{ 4.f, 0.3f, 0.18f, 2.f };
	static inline const Vector4 EyeGlow{ 3.f, 0.3f, 0.15f, 1.f };
	static constexpr Float EyeFlare = 3.f;

public:
	static Shared<EmTelegraph> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	Shared<GameObject> Clone(void* arg) override;
};

NS_END
