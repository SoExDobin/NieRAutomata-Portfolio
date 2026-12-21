#pragma once
#include "StaticMesh.h"

NS_BEGIN(Engine)

class InstanceMesh final : public StaticMesh
{
public:
	explicit InstanceMesh();
	explicit InstanceMesh(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	explicit InstanceMesh(const InstanceMesh& rhs);
	// 공유 StaticMesh의 버퍼·인덱스 수·재질 인덱스·로컬 경계를 그대로 쓰는 인스턴스 사본. 인스턴스 버퍼는 비어 있다.
	explicit InstanceMesh(const StaticMesh& source);
	~InstanceMesh() override = default;

public:
	// 이번에 그릴 인스턴스들. 개수가 용량을 넘으면 버퍼를 다시 만들고, 아니면 덮어쓴다.
	HRESULT Set_Instances(const vector<INSTANCE_DATA>& instances);
	uint32 Get_NumInstances() const { return m_NumInstances; }

public:
	HRESULT Bind_Resources() override;
	HRESULT Render() override;
	void On_Destroy() override;

private:
	ComPtr<ID3D11Buffer> m_VBInstance{ nullptr };
	uint32 m_InstanceStride{ sizeof(INSTANCE_DATA) };
	uint32 m_NumInstances{};
	uint32 m_InstanceCapacity{};
	// F7 끔 경로: 인스턴스 하나만 담는 동적 버퍼와, 그 버퍼에 매 draw 올릴 인스턴스 원본.
	ComPtr<ID3D11Buffer> m_VBSingle{ nullptr };
	vector<INSTANCE_DATA> m_Instances;

public:
	Shared<Component> Clone(void* arg = nullptr) override { return nullptr; };
};

NS_END
