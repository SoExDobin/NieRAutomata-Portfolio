#pragma once
#include "GameObject.h"
#include <chrono>

NS_BEGIN(Engine)
	class Shader;
	class VIBuffer_Particle_Point;
NS_END

NS_BEGIN(Client)

class CLIENT_DLL Firework final : public GameObject
{
public:
	explicit Firework();
	explicit Firework(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	explicit Firework(const Firework& rhs);
	virtual ~Firework() override = default;

public:
	HRESULT Initialize_Prototype() override;
	HRESULT Initialize(void* arg) override;

public:
	void Priority_Update(Float timeDelta) override {}
	void Update(Float timeDelta) override {}
	void Late_Update(Float timeDelta) override {}
	void Fixed_Update(Float fixedDelta) override {}
	HRESULT Render() override;
	void Submit_RenderGroup() override;

public:
	Float Get_Interval() const { return m_Interval; }
	void Set_Interval(Float interval) { m_Interval = interval; }
	Float Get_Radius() const { return m_Radius; }
	void Set_Radius(Float radius) { m_Radius = radius; }
	Float Get_Area() const { return m_Area; }
	void Set_Area(Float area) { m_Area = area; }

	void Launch(const Vector3& muzzle, const Vector3& way);
	void Set_Muted(Bool muted);

private:
	static constexpr uint32 MaxStars = 160;
	static constexpr uint32 BallStars = 30;
	static constexpr Float ShellRise = 0.9f;
	static constexpr Float ShellRadius = 7.f;

	struct SHELL
	{
		Vector3 muzzle;
		Vector3 way;
		Float launched;		// seconds since m_Start
		int32 seed;
	};
	HRESULT Render_Shell(const SHELL& shell, Float now);
	HRESULT Render_Burst(const Vector4& burst, const Vector4& shape, const Vector4& tint, uint32 stars);

	Shared<Shader> m_Shader{ nullptr };
	Shared<VIBuffer_Particle_Point> m_Buffer{ nullptr };
	Float m_Interval{ 1.2f };
	Float m_Radius{ 30.f };
	Float m_Area{ 40.f };
	std::chrono::steady_clock::time_point m_Start{};
	vector<SHELL> m_Shells;
	Float m_UnmutedVolume{ -1.f };	// the SoundEmitter's Volume while muted, -1 = not muted

public:
	static Shared<Firework> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	Shared<GameObject> Clone(void* arg) override;
};

NS_END
