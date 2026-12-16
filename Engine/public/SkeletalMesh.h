#pragma once
#include "Mesh.h"

NS_BEGIN(Engine)

class Bone;

// 본 스키닝 메시. 정점은 bind space로 남고 pre-transform은 본을 통해 적용된다.
class SkeletalMesh final : public Mesh
{
public:
	explicit SkeletalMesh();
	explicit SkeletalMesh(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	explicit SkeletalMesh(const SkeletalMesh& rhs);
	~SkeletalMesh() override = default;

public:
	void Fill_BoneMatrices(const vector<Shared<Bone>>& bones, Matrix* out) const;
	uint32 Get_NumMeshBones() const { return m_NumBones; }
	const vector<pair<uint32, BoundingBox>>& Get_DominantBoneBounds() const { return m_DominantBoneBounds; }

protected:
	HRESULT Ready_VertexBuffer(const MODEL_MESH& meshData, const Matrix& preTransformMatrix) override;

private:
	uint32				m_NumBones{};
	vector<uint32>		m_BoneIndices;
	vector<Matrix>		m_OffsetMatrices;
	vector<pair<uint32, BoundingBox>> m_DominantBoneBounds;

public:
	Shared<Component> Clone(void* arg = nullptr) override { return nullptr; };
};

NS_END
