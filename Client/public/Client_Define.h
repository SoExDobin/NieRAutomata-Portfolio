#pragma once
#include <windows.h>

#ifdef CLIENT_EXPORTS
#define CLIENT_DLL __declspec(dllexport)
#else
#define CLIENT_DLL __declspec(dllimport)
#endif

namespace Client
{
	enum class LEVEL { STATIC, LOADING, TITLE, GAMEPLAY, AMUSEMENT_PARK, LEVEL_END };
	enum class CAMERA_EVENT { CITY_ARRIVAL, PARK_ARRIVAL, END };
	enum class ATK_TYPE { LIGHT, HEAVY, POD, END };

	inline constexpr const Char* CameraPosition = "g_CameraPosition";

	inline constexpr const wchar_t* WeaponShaderTag = L"VTX_Animation_Mesh_Weapon";
	inline constexpr const wchar_t* MapShaderTag = L"VTX_Mesh_Map";
	inline constexpr const wchar_t* MapInstanceShaderTag = L"VTX_Mesh_Instance_Map";

	// 특수 값
	inline constexpr const Char* HpRatio = "g_HpRatio"; // Tex Pass1
}

using namespace Client;
