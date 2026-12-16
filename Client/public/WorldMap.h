#pragma once
#include "GameObject.h"

NS_BEGIN(Engine)
	class Shader;
	class Model;
	class Navigation;
	class WorldCollider;
NS_END

NS_BEGIN(Client)

class CLIENT_DLL WorldMap final : public GameObject
{
public:
	explicit WorldMap();
	explicit WorldMap(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	explicit WorldMap(const WorldMap& rhs);
	virtual ~WorldMap() override = default;

public:
	HRESULT Initialize_Prototype() override;
	HRESULT Initialize(void* arg) override;
	void On_Destroy() override;
	void On_Enable() override;
	void On_Disable() override;

public:
	void Priority_Update(Float timeDelta) override {}
	void Update(Float timeDelta) override {}
	void Late_Update(Float timeDelta) override {}
	void Fixed_Update(Float fixedDelta) override {}
	HRESULT Render() override;
	void Submit_RenderGroup() override;
	// Uses original water geometry regardless of render culling or LOD.
	enum class FOOTSTEP_WATER { NONE, SHALLOW, SEWER };
	Bool Has_Water() const;
	FOOTSTEP_WATER Get_FootstepWaterAt(const Vector3& footPosition) const;

protected:
	HRESULT Ready_Components();
	HRESULT Bind_ShaderResources();
	/// 이번 프레임에 그릴 모델을 고른다. 거리에 따라 원본 / LOD1 / LOD2다.
	const Shared<Model>& Select_Model();
	/// <ModelTag>_LOD를 잡고 그 안에 섞여 있는 LOD1·LOD2를 밴드별 인덱스로 나눈다. 최초 1회만 돈다.
	void Ready_LodBands();
	/// <ModelTag>_Props.json(타일 폴더, make_props.py 생성)의 소품을 인스턴스로 준비한다. 최초 1회만 돈다.
	void Ready_Props();

private:
	Shared<Shader> m_Shader{ nullptr };
	Shared<Model> m_Model{ nullptr };
	// <ModelTag>_LOD 프로토타입. 등록돼 있지 않으면 nullptr로 남고 LOD는 그냥 꺼진다.
	Shared<Model> m_LodModel{ nullptr };
	Bool m_LodResolved{ false };
	// 두 모델의 로컬 상자. m_LodResolved에서 한 번 구한다. m_LodBounds는 m_LodModel이 있을 때만 유효하다.
	BoundingBox m_ModelBounds{};
	BoundingBox m_LodBounds{};
	Bool m_HasModelBounds{ false };
	// 원본이나 LOD 모델에 DECAL·BLEND 재질 메시가 있으면 true. m_LodResolved에서 한 번 구하고, 그때부터 그 그룹에도 들어간다.
	Bool m_HasDecals{ false };
	Bool m_HasBlend{ false };
	vector<uint32> m_LodBand0;
	vector<uint32> m_LodBand1;   // LOD1 메시
	vector<uint32> m_LodBand2;   // LOD2 메시 + LOD2가 없는 그룹의 LOD1 메시
	vector<uint32> m_LodlessMeshes;
	// 이번 View에서 컬링을 통과한 메시. 할당을 재사용하려고 멤버로 둔다.
	vector<uint32> m_DrawMeshes;
	// renderMeshes 한 번 안의 묶음별 판정 대상 수와 판정 결과(0 = 아직, 1 = 보임, 2 = 안 보임). 할당 재사용.
	vector<uint32> m_ClusterCandidates;
	vector<uint8> m_ClusterVisibility;
	struct MESH_WORLD_BOUNDS
	{
		const Model* model{ nullptr };
		vector<BoundingBox> bounds;
		vector<Float> halfDiagonals;	// 경계가 없는 메시는 -1 (컬링하지 않음)
		vector<uint32> clusterOf;			// 메시 → 칸, 경계가 없는 메시는 UINT32_MAX
		vector<BoundingBox> clusterBounds;
	};
	array<MESH_WORLD_BOUNDS, 2> m_MeshWorldBounds{};
	Matrix m_MeshBoundsWorldMatrix{};
	/// model의 메시 월드 경계. 타일 월드 행렬이 바뀔 때만 다시 만든다.
	const MESH_WORLD_BOUNDS& Get_MeshWorldBounds(const Shared<Model>& model, const Matrix& worldMatrix);
	uint32 m_LodBand{ 0 };       // 0 = 원본, 1 = LOD1, 2 = LOD2
	const class Camera* m_LodBandCamera{ nullptr };
	Shared<Navigation> m_Navigation{ nullptr };
	Shared<WorldCollider> m_WorldCollider{ nullptr };

	struct PROP_BATCH
	{
		Shared<Model> model;
		Shared<Model> lodModel;		// <소품>_LOD 클론. 없으면 늘 원본
		BoundingBox localBounds;	// 모든 인스턴스를 담는 타일 로컬 상자
		Float halfDiagonal{};		// 그 상자의 반 대각선 (그림자 최소 캐스터 판정)
		vector<INSTANCE_DATA> instances;
		vector<Vector4> spheres;	// 인스턴스마다 타일 로컬 중심(xyz)과 반지름(w)
		Float leaveLod0{};			// 겉보기 크기(반지름 / 거리)가 이보다 작으면 LOD1, leaveLod1보다 작으면 LOD2
		Float leaveLod1{};
		// 메시마다 그리는 레벨의 비트(1 = 원본, 2 = LOD1, 4 = LOD2). LOD가 없는 원본 메시는 모든 레벨에서 그린다.
		vector<uint8> modelLevels;
		vector<uint8> lodLevels;
	};
	vector<PROP_BATCH> m_Props;
	Shared<Shader> m_PropShader{ nullptr };
	void Update_PropLods(const Matrix& worldMatrix, Bool full, Bool cull);
	// 마지막으로 올린 판정. Render는 그룹(STATIC·DECAL·BLEND)과 View마다 불리므로 같은 View 안에서는 다시 나누지 않는다.
	const class Camera* m_PropLodCamera{ nullptr };
	Matrix m_PropLodViewProj{};
	Matrix m_PropLodOcclusion{};	// 판정에 쓴 가림 깊이의 VIEW×PROJ. 카메라가 멈추면 곧 같아져 다시 건너뛴다.
	Bool m_PropLodFull{ false };
	Bool m_PropLodCull{ false };
	Bool m_PropLodValid{ false };
	array<vector<INSTANCE_DATA>, 8> m_PropLevelLists;	// 레벨 비트 조합마다 모은 인스턴스(재사용)

public:
	static Shared<WorldMap> Create(const ComPtr<ID3D11Device>& device, const ComPtr<ID3D11DeviceContext>& context);
	Shared<GameObject> Clone(void* arg) override;
};

NS_END
