#pragma once
#include <string>
#include <vector>
#include <nlohmann/json_fwd.hpp>

NS_BEGIN(Tool)

enum class NIER_FBX_ROLE : uint32
{
	Mesh,		/* visual render geometry (also LOD0) */
	Lod,		/* reduced visual geometry, level >= 1 */
	Shadow,
	Col,		/* collision geometry */
	Instance,	/* placement / instance record, not render geometry */
	Count
};

class Nier_Fbx_Rule final
{
public:
	struct Classification
	{
		NIER_FBX_ROLE	role{ NIER_FBX_ROLE::Mesh };
		int32			lodLevel{ -1 };
		string			baseName;		/* mesh name with every matched role token removed */
		string			matchedToken;	/* the token that decided the role, for logging */
	};

public:
	static Classification	Classify(const string& meshName, const string& materialName = {});

	static const Char*		Get_RoleName(NIER_FBX_ROLE role);
	static const Char*		Get_RoleSuffix(NIER_FBX_ROLE role);

	static vector<MODEL_ENTRY>	Resolve_SourceTextures(const nlohmann::json& sourceMaterial);

private:
	static vector<string>	Tokenize(const string& meshName);
	static string			ToUpper(const string& value);
	static Bool				Contains_Fold(const string& haystack, const string& needle);
	static string			Strip_Tokens(const string& meshName, const vector<string>& tokens);
};

NS_END
