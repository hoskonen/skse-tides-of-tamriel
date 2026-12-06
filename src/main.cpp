#include "FishingEnv.h"
#include "Species.h"

namespace
{
	std::string_view RuntimeName()
	{
		if (REL::Module::IsVR()) {
			return "Skyrim VR"sv;
		}
		return REL::Module::IsAE() ? "Skyrim SE (AE build)"sv : "Skyrim SE"sv;
	}

	void OnMessage(SKSE::MessagingInterface::Message* a_msg)
	{
		switch (a_msg->type) {
		case SKSE::MessagingInterface::kDataLoaded:
			logs::info("Data loaded");
			Species::Registry::Get().Load();
			break;
		default:
			break;
		}
	}
}

SKSE_PLUGIN_LOAD(const SKSE::LoadInterface* a_skse)
{
	SKSE::Init(a_skse);

	const auto* plugin = SKSE::PluginDeclaration::GetSingleton();
	logs::info("{} v{} loading", plugin->GetName(), plugin->GetVersion().string("."sv));
	logs::info("Runtime: {} {}", RuntimeName(), a_skse->RuntimeVersion().string("."sv));

	if (!SKSE::GetPapyrusInterface()->Register(FishingEnv::RegisterFunctions)) {
		logs::error("Papyrus registration failed");
		return false;
	}

	if (!SKSE::GetMessagingInterface()->RegisterListener(OnMessage)) {
		logs::error("Messaging listener registration failed");
		return false;
	}

	logs::info("Loaded");
	return true;
}
