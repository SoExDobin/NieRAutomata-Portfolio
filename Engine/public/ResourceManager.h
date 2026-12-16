#pragma once
#include "EngineManager.h"
#include "Texture.h"
#include "Shader.h"
#include "Model.h"

NS_BEGIN(Engine)

class ResourceManager final : public EngineManager
{
public:
	ResourceManager(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	~ResourceManager() override;

public:
	HRESULT Initialize_Prototype(uint32 levCount) ;
	HRESULT Initialize(void* arg) override { return S_OK; }
	void On_Destroy() override;
	void On_Disable() override {};
	void On_Enable() override {};
	void Set_Active(Bool isActive) override {};

public:
	HRESULT Load_Texture(uint32 levIndex, const tChar* texturePath, uint32 numSRVs, const wstring& descriptionTag, Bool allowMissing = false);
	const Texture::TEXTURE_DESC* Get_TextureDescByTag(uint32 levIndex, const wstring& descriptionTag);
	vector<wstring> Get_TextureTags(uint32 levIndex);
	const ComPtr<ID3D11ShaderResourceView>& Get_Texture(uint32 levIndex, const tChar* texturePath);

public:
	HRESULT Load_Shader(uint32 levIndex, const tChar* shaderPath, const D3D11_INPUT_ELEMENT_DESC* elements, uint32 numElements, const wstring& descriptionTag);
	// Shader_<VtxLayout>[_<Variant>].hlsl: the file name picks the input layout and the tag.
	HRESULT Load_Shader(uint32 levIndex, const tChar* shaderPath);
	// Binds the noise textures the shader declares (Load_Shader, and Renderer for its own shaders). A shader without them is left as it is.
	HRESULT Bind_NoiseTextures(const Shared<Shader>& shader) const;
	Shared<Shader> Get_Shader(uint32 levIndex, const tChar* vertexTag);
	vector<wstring> Get_ShaderTags(uint32 levIndex) const;

public:
	HRESULT Load_Model(uint32 levIndex, const tChar* modelPath, const wstring& descriptionTag,
		const Matrix& preTransformMatrix, const tChar* materialSettingsPath = nullptr,
		const wstring& replacedTag = {});
	HRESULT Load_ModelAnimations(uint32 levIndex, const wstring& modelTag, const vector<wstring>& animationFilePaths);
	Shared<Model> Get_Model(uint32 levIndex, const tChar* modelTag);
	int32 Get_ContainLevelByModelTag(const wstring& tag);
	vector<Shared<Model>> Get_Models(uint32 levIndex);

public:
	HRESULT Clear_AllResources();
	HRESULT Clear_Resource(uint32 levIndex);

private:
	uint32 m_LevelCount{};
	ComPtr<ID3D11Device> m_Device{nullptr};
	ComPtr<ID3D11DeviceContext> m_Context{ nullptr };

	vector<unordered_map<wstring, Shared<Shader>>> m_Shaders;

	vector<unordered_map<wstring, Shared<Model>>> m_Models;
	unordered_map<wstring, uint32> m_StaticModelContainLev;
	unordered_map<wstring, uint32> m_ModelContainLev;

	vector<unordered_map<wstring, Texture::TEXTURE_DESC>> m_TextureDescTags;
	vector<unordered_map<wstring, ComPtr<ID3D11ShaderResourceView>>> m_SRVs;
	mutable std::recursive_mutex m_ResourceMutex;

	/* Engine noise textures, made once in Initialize_Prototype with the PCG hash of EngineShaderNoise.hlsli and kept for
	   the engine's life (level clears leave them). Load_Shader binds them into every shader that declares them (Renderer into
	   its own); the Effect keeps the binding for all clones, so draw code never binds them.
	   2D 256x256 RGBA8, tiles: r value noise (16 cells), g fbm (5 octaves from 8 cells), b Worley F1 (8 cells), a white.
	   3D 64x64x64 R8, tiles: fbm (4 octaves from 4 cells). */
	ComPtr<ID3D11ShaderResourceView> m_NoiseTexture2D{ nullptr };
	ComPtr<ID3D11ShaderResourceView> m_NoiseTexture3D{ nullptr };
	HRESULT Create_NoiseTextures();
	
public:
	static Unique<ResourceManager> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context, uint32 levCount);
};

NS_END
