#include "FishingEnv.h"

namespace FishingEnv
{
	namespace
	{
		// Lets the Papyrus side check that the plugin is installed and which version
		// it is: major * 10000 + minor * 100 + patch.
		std::int32_t GetPluginVersion(RE::StaticFunctionTag*)
		{
			const auto version = SKSE::PluginDeclaration::GetSingleton()->GetVersion();
			return static_cast<std::int32_t>(version.major() * 10000 + version.minor() * 100 + version.patch());
		}
	}

	bool RegisterFunctions(RE::BSScript::IVirtualMachine* a_vm)
	{
		a_vm->RegisterFunction("GetPluginVersion"sv, ScriptName, GetPluginVersion, true);
		logs::info("Registered Papyrus natives for {}", ScriptName);
		return true;
	}
}
