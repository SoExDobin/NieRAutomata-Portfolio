#ifndef Engine_ModelStruc_h__
#define Engine_ModelStruct_h__

namespace Engine // For Converting
{
	constexpr char MODEL_MAGIC[4] = { 'N','M','D','L' };
	constexpr uint32 MODEL_VERSION = 3;
	constexpr uint32 MODEL_VERSION_STATIC_COLOR = 3;

	struct VTXMESH_V2
	{
		Vector3 position;
		Vector3 normal;
		Vector3 tangent;
		Vector2 texcoord;
	};
	static_assert(sizeof(VTXMESH_V2) == 44);
	constexpr char ANIMATION_MAGIC[4] = { 'N','A','N','M' };
	constexpr uint32 ANIMATION_VERSION = 1;
	constexpr uint32 MODEL_BONE_MAX = 512;

	typedef struct MatTexEntry
	{
		uint32_t typeIndex;
		std::string path;
	} MODEL_ENTRY;

	typedef struct ModelFileHeader
	{
		Char   magic[4];       // "NMDL"포멧
		uint32 version;        // 1
		Bool   isAnim;
		uint32 numBones;
		uint32 numMeshes;
		uint32 numMaterials;
		uint32 numAnimations;
	} MODEL_HEADER;

	typedef struct AnimationFileHeader
	{
		Char magic[4];       // "NANM"
		uint32 version;
		uint32 numChannels;
	} ANIMATION_HEADER;

	typedef struct BoneData
	{
		std::string name;
		int32_t parentIndex{ -1 };
		Matrix transform{};
	} MODEL_BONE;

	typedef struct MeshData
	{
		std::string name;
		int32 materialIndex{ 0 };
		std::vector<uint32> boneIndices;// 해당 메쉬가 사용하는 전역 본 인덱스 배열
		std::vector<Matrix> offsetMatrices; // 
		std::vector<VTXMESH> vertices;       // Non-Anim Vertices
		std::vector<VTXANIMMESH> animVertices; // Anim Vertices
		std::vector<uint32> indices;
	} MODEL_MESH;

	typedef struct MaterialData {
		std::string name;
		uint32 textureTypeMax;
		std::string directoryPath;
		std::vector<MODEL_ENTRY> textures;
	} MODEL_MATERIAL;

	typedef struct ChannelData
	{
		std::string name;
		int32 boneIndex;
		uint32 numKeyFrames;
		std::vector<KEYFRAME> keyFrames;
	} MODEL_CHANNEL;

	typedef struct AnimationData
	{
		std::string name;
		Float duration;
		Float tickPerSecond;
		uint32 numChannel;
		Vector3 rootTotalTranslation;
		Vector4 rootTotalRotation;
		std::vector<MODEL_CHANNEL> channels;
	} MODEL_ANIMATION;

}

namespace Engine
{
	typedef struct boneSnapShot
	{
		Matrix matrices[MODEL_BONE_MAX];
		uint32 numBones{ 0 };
	} BONE_SNAPSHOT;
}

#endif
