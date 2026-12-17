#pragma once

#include <type_traits>
#include <typeinfo>
#include <vector>

#pragma warning(push)
#pragma warning(disable : 26495)
#pragma warning(disable : 26439)
#pragma warning(disable : 26819)
#include <rttr/registration>
#pragma warning(pop)

#include "Engine_Reflection.h"
#include "Engine_ReflectionRegistration.h"

#define RTTR_REGISTRATION_NAMED(NAME)                                          \
static void rttr_auto_register_##NAME();                                       \
namespace {                                                                    \
    struct rttr_reg_##NAME {                                                   \
        rttr_reg_##NAME() { rttr_auto_register_##NAME(); }                     \
    };                                                                         \
}                                                                              \
static const rttr_reg_##NAME global_reg_##NAME;                                \
static void rttr_auto_register_##NAME()

namespace Engine
{
	class Object;
	class GameObject;
	class Component;

	struct RTTRClassRecord final
	{
		const Char* registeredName;
		const Char* baseRegisteredName;		// 가장 가까운 등록 조상, Object만 비어 있다.
		rttr::type reflectedType;
		const std::type_info* cppType;
		RuntimeTypeId runtimeTypeId;
		REFLECTED_OBJECT_KIND objectKind;
		Bool(*isInstance)(const Object&);
		rttr::instance(*toInstance)(Object&);
	};

	// Engine 모듈 하나에만 있는 목록(정적 초기화 순서와 무관하게 첫 사용 때 생긴다).
	inline std::vector<RTTRClassRecord>& Get_RTTRClassRecords()
	{
		static std::vector<RTTRClassRecord> records;
		return records;
	}

	template <typename T>
	rttr::registration::class_<T> RTTR_Class(const Char* registeredName, const Char* baseRegisteredName)
	{
		constexpr REFLECTED_OBJECT_KIND objectKind = std::is_base_of_v<GameObject, T>
			? REFLECTED_OBJECT_KIND::GAMEOBJECT
			: std::is_base_of_v<Component, T>
				? REFLECTED_OBJECT_KIND::COMPONENT
				: REFLECTED_OBJECT_KIND::OBJECT;

		Get_RTTRClassRecords().push_back(RTTRClassRecord{
			registeredName,
			baseRegisteredName,
			rttr::type::get<T>(),
			&typeid(T),
			Make_RuntimeTypeId<T>(),
			objectKind,
			[](const Object& object) -> Bool { return dynamic_cast<const T*>(&object) != nullptr; },
			[](Object& object) -> rttr::instance {
				T* typed = dynamic_cast<T*>(&object);
				return typed ? rttr::instance{ *typed } : rttr::instance{};
			} });
		return rttr::registration::class_<T>(registeredName);
	}

	struct RTTRDescriptorProperty final
	{
		const std::type_info* cppType;
		ReflectedPropertyDescriptor property;
	};

	inline std::vector<RTTRDescriptorProperty>& Get_RTTRDescriptorProperties()
	{
		static std::vector<RTTRDescriptorProperty> properties;
		return properties;
	}

	class RTTRDescriptorPropertyBuilder final
	{
	public:
		explicit RTTRDescriptorPropertyBuilder(size_t index) : m_Index{ index } {}

		template <typename Value>
		RTTRDescriptorPropertyBuilder& Meta(MetadataKeyType key, Value value)
		{
			Get_RTTRDescriptorProperties()[m_Index].property.metadata.emplace_back(key, Make_MetadataValue(value));
			return *this;
		}

	private:
		size_t m_Index{};
	};

	template <typename T, typename Getter, typename Setter>
	RTTRDescriptorPropertyBuilder RTTR_Property(const Char* name, Getter getter, Setter setter)
	{
		std::vector<RTTRDescriptorProperty>& properties = Get_RTTRDescriptorProperties();
		properties.push_back({ &typeid(T), Make_ReflectedProperty<T>(name, getter, setter) });
		return RTTRDescriptorPropertyBuilder{ properties.size() - 1 };
	}
}
