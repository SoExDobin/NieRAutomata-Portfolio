#pragma once
#include "GameObject.h"

NS_BEGIN(Engine)
	class Light;
NS_END

NS_BEGIN(Client)

class CLIENT_DLL DirectionalLight final : public GameObject
{
public:
	explicit DirectionalLight();
	explicit DirectionalLight(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	explicit DirectionalLight(const DirectionalLight& rhs);
	virtual ~DirectionalLight() override = default;

public:
	HRESULT Initialize_Prototype() override;
	HRESULT Initialize(void* arg) override;
	void On_Destroy() override;
	void On_Enable() override;
	void On_Disable() override;

public:
	void Priority_Update(Float timeDelta) override {}
	void Update(Float timeDelta) override;
	void Late_Update(Float timeDelta) override {}
	void Fixed_Update(Float fixedDelta) override {}
	HRESULT Render() override { return S_OK; }
	void Submit_RenderGroup() override;

public:
	const Color& Get_Color() const { return m_Color; }
	void Set_Color(const Color& color) { m_Color = color; }
	const Color& Get_Ambient() const { return m_Ambient; }
	void Set_Ambient(const Color& ambient) { m_Ambient = ambient; }
	Float Get_Exposure() const { return m_Exposure; }
	void Set_Exposure(Float exposure) { m_Exposure = exposure; }
	Float Get_Contrast() const { return m_Contrast; }
	void Set_Contrast(Float contrast) { m_Contrast = contrast; }
	Float Get_Saturation() const { return m_Saturation; }
	void Set_Saturation(Float saturation) { m_Saturation = saturation; }
	const Color& Get_Tint() const { return m_Tint; }
	void Set_Tint(const Color& tint) { m_Tint = tint; }
	const Color& Get_FogColor() const { return m_FogColor; }
	void Set_FogColor(const Color& color) { m_FogColor = color; }
	Float Get_FogDistance() const { return m_FogDistance; }
	void Set_FogDistance(Float distance) { m_FogDistance = distance; }
	Float Get_FogOpacity() const { return m_FogOpacity; }
	void Set_FogOpacity(Float opacity) { m_FogOpacity = opacity; }
	const Color& Get_FogSunColor() const { return m_FogSunColor; }
	void Set_FogSunColor(const Color& color) { m_FogSunColor = color; }
	Float Get_Bloom() const { return m_Bloom; }
	void Set_Bloom(Float bloom) { m_Bloom = bloom; }

	void Enter_AreaLight() { ++m_AreaCount; }
	void Set_AreaLight(const Color& color, const Color& ambient, Float exposure, Float fogOpacity);
	void Clear_AreaLight() { m_AreaCount = m_AreaCount > 0 ? m_AreaCount - 1 : 0; }

private:
	Shared<Light> m_Light{ nullptr };
	Color m_Color{ 1.f, 1.f, 1.f, 1.f };
	Color m_Ambient{ 0.2f, 0.2f, 0.2f, 1.f };
	Float m_Exposure{ 1.f };
	Float m_Contrast{ 1.f };
	Float m_Saturation{ 1.f };
	Color m_Tint{ 1.f, 1.f, 1.f, 1.f };
	Color m_FogColor{ 1.f, 1.f, 1.f, 1.f };
	Float m_FogDistance{ 0.f };
	Float m_FogOpacity{ 0.f };
	Color m_FogSunColor{ 0.f, 0.f, 0.f, 1.f };
	Float m_Bloom{ 0.f };
	Color m_AreaColor{};
	Color m_AreaAmbient{};
	Float m_AreaExposure{ 1.f };
	Float m_AreaFogOpacity{ 0.f };
	uint32 m_AreaCount{ 0 };
	Float m_AreaWeight{ 0.f };

public:
	static Shared<DirectionalLight> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	Shared<GameObject> Clone(void* arg) override;
};

NS_END
