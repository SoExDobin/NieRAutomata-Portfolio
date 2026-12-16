#pragma once
#include "EngineManager.h"

NS_BEGIN(Engine)

	class Shader;
class RenderTarget;

class RenderTargetManager final : public EngineManager
{
    friend class Game;
	NO_COPY(RenderTargetManager)
public:
	explicit RenderTargetManager() = default;
	explicit RenderTargetManager(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	~RenderTargetManager() override;

public:
	HRESULT Add_RenderTarget(const wstring& rtTag, uint32 sizeX, uint32 sizeY, DXGI_FORMAT pixelFormat, const Color& clearColor);
	HRESULT Bind_ShaderResource(const Shared<Shader>& shader, const Char* constantName, const wstring& rtTag);
	// Copies the render target currently bound to the output merger (back buffer or view texture) into rtTag.
	HRESULT Copy_BoundTarget(const wstring& rtTag);
	// The lit scene target: clears rtTag and binds it with the view's depth buffer until End_SceneTarget puts the view
	// target back. Multi render targets opened in between save and restore rtTag like any bound target.
	HRESULT Begin_SceneTarget(const wstring& rtTag);
	HRESULT End_SceneTarget();

public:
	HRESULT Add_MultiRenderTarget(const wstring& mrtTag, const wstring& rtTag);
	HRESULT Begin_MultiRenderTarget(const wstring& mrtTag);
	HRESULT End_MultiRenderTarget();
	HRESULT Prepare_View(uint32 screenIndex, uint32 width, uint32 height);

private:
	HRESULT Resize_View(uint32 screenIndex, uint32 width, uint32 height);
#ifdef _DEBUG
	Bool m_FailNextViewCreation = false;
#endif
	ComPtr<ID3D11Device> m_Device = { nullptr };
	ComPtr<ID3D11DeviceContext> m_Context = { nullptr };

	map<const wstring, Shared<RenderTarget>>			m_RenderTargets;
	map<const wstring, list<wstring>> m_MultiRenderTargets;
	map<uint32, map<const wstring, Shared<RenderTarget>>> m_ViewRenderTargets;
	uint32 m_ActiveScreen = UINT_MAX;

	ComPtr<ID3D11RenderTargetView> m_BackBuffer{ nullptr };
	ComPtr<ID3D11DepthStencilView> m_OriginalDepthStencil{ nullptr };
	// View target and depth saved by Begin_SceneTarget.
	ComPtr<ID3D11RenderTargetView> m_SceneOuter{ nullptr };
	ComPtr<ID3D11DepthStencilView> m_SceneOuterDepth{ nullptr };

private:
	Shared<RenderTarget> Find_RenderTarget(const wstring& rtTag);
	list<wstring>* Find_MultiRenderTarget(const wstring& mrtTag);

public:
	static Unique<RenderTargetManager> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
};

NS_END
