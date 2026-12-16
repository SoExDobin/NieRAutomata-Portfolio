#pragma once

NS_BEGIN(Engine)
class Model;
class Shader;
NS_END

NS_BEGIN(Client)

class CLIENT_DLL BoneShatter final
{
public:
	// center: the blast, 1 m above the floor the pieces land on.
	void Begin(const Shared<Model>& model, const Vector3& center);
	void Update(Float timeDelta) { if (Is_Running()) m_Time += timeDelta; }
	Bool Is_Running() const { return m_Time >= 0.f; }
	Bool Is_Gone() const { return m_Time >= Duration; }
	HRESULT Bind(const Shared<Shader>& shader) const;
	HRESULT Begin_Mesh(const Shared<Shader>& shader, uint32 meshIndex) const;

private:
	Float m_Time{ -1.f };
	Vector3 m_Center{};
	vector<vector<Vector4>> m_PartCenters;

	static constexpr Float Duration = 3.f;
};

NS_END
