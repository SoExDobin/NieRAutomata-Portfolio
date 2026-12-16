#pragma once
#include "UIPanel.h"

NS_BEGIN(Engine)
class UIImage;
class TextUI;
NS_END

NS_BEGIN(Client)

class HpBarWorldUI;
class Monster;

class CLIENT_DLL BossAlert final : public UIPanel
{
public:
	typedef struct tagBossAlertDesc : public UI_DESC
	{
		Shared<Monster> boss{ nullptr };
	} BOSS_ALERT_DESC;

public:
	// Hides the boss's bar until the band lands in it.
	static void Play(const Shared<Monster>& boss);

public:
	BossAlert() = default;
	BossAlert(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	BossAlert(const BossAlert& rhs);
	HRESULT Initialize(void* arg) override;
	void Late_Update(Float timeDelta) override;

private:
	HRESULT Ready_Layout(const wstring& name);
	void Land();

private:
	Weak<Monster> m_Boss{};
	Weak<HpBarWorldUI> m_HpBar{};
	Float m_Time{ 0.f };
	Vector2 m_RiseFrom{};		// the streak's spot when it starts to rise

	vector<Weak<UIImage>> m_BandTiles{};
	Weak<UIImage> m_Streak{};	// what the band folds into; becomes the bar's fill
	Weak<TextUI> m_Heading{};
	Weak<UIImage> m_Line{};
	Weak<UIImage> m_LineDotL{};
	Weak<UIImage> m_LineDotR{};
	Weak<TextUI> m_Name{};

public:
	static Shared<BossAlert> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	Shared<GameObject> Clone(void* arg = nullptr) override;
};

NS_END
