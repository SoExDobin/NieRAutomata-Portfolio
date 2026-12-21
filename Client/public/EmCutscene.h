#pragma once
#include "Client_Define.h"

NS_BEGIN(Client)

class Monster;
class Pl0000Input;
class ThirdPersonCamera;

class CLIENT_DLL EmCutscene final
{
public:
	struct SHOT
	{
		Float start;
		Vector3 eyeFrom, eyeTo;
		Vector3 atFrom, atTo;
		Float fovFrom, fovTo;	// degrees
		Bool atHead;
	};

public:
	// origin and forward: the stage's frame on the floor.
	void Begin(const Shared<Monster>& boss, const Vector3& origin, const Vector3& forward, const Shared<GameObject>& hpBar);
	void Place_Camera(const SHOT* shots, size_t count, Float time, Float endTime, const Vector3& head, Bool pullBack = true) const;
	void End();
	Bool Is_Running() const { return m_Running; }
	// A point given in the stage's frame.
	Vector3 To_Stage(const Vector3& local) const;

public:
	Bool Load_Track(const filesystem::path& path);
	// Places the camera `time` seconds into the track (held on its last frame after the end).
	void Place_Camera(Float time) const;
	Float Get_TrackLength() const;
	void Place_Player() const;

private:
	struct TRACK_KEY
	{
		Vector3 eye;
		Vector3 at;
		Float fovY;
	};
	vector<TRACK_KEY> m_Track;
	Float m_TrackFps{ 60.f };
	Vector3 m_TrackPlayer{};

private:
	Bool m_Running{ false };
	Vector3 m_StageOrigin{};
	Vector3 m_StageRight{};
	Vector3 m_StageForward{};
	Weak<ThirdPersonCamera> m_Camera{};
	Float m_CameraFovY{};
	Weak<GameObject> m_Player{};
	Weak<Pl0000Input> m_PlayerInput{};
	Weak<GameObject> m_HpBar{};

	static constexpr Float PlayerCameraDistance = 7.f;	// ThirdPersonCamera's default distance and pivot height
	static constexpr Float PlayerCameraHeight = 1.f;
};

NS_END
