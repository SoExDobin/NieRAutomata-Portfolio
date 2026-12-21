#include "pch.h"
#include "Client_Function.h"

#include "Game.h"
#include "Engine_ReflectionRegistration.h"

HRESULT Client::Register_Client_Reflection()
{
	static Bool registered = false;
	if (registered)
		return S_OK;

	ReflectionDescriptorBatch batch;
	Collect_ModuleReflection(batch);

	const HRESULT result = GAME_INSTANCE->Register_ReflectionDescriptors(batch);
	if (SUCCEEDED(result))
		registered = true;
	return result;
}