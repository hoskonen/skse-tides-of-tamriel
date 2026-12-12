#include "FishingEnv.h"

#include "Cast.h"
#include "Settings.h"
#include "Spot.h"
#include "Stock.h"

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

		// Draws a cast. Returns the wait in real seconds until the bite, or -1 if nothing
		// bites within the wait limit. GetCastCatch() then gives what bit.
		float StartCast(RE::StaticFunctionTag*, RE::TESObjectREFR* a_spot, std::int32_t a_biome, bool a_raining,
			std::int32_t a_rod, std::int32_t a_population)
		{
			Cast::Input input;
			input.spot = a_spot;
			input.biome = a_biome;
			input.raining = a_raining;
			input.rod = a_rod;
			input.population = a_population;

			const auto result = Cast::Start(input);
			return result.bite ? result.wait : -1.0f;
		}

		// Measures the water where a cast at this spot will land, ahead of the cast: the
		// measurement runs on the main thread, and StartCast only reads it.
		void PrepareSpot(RE::StaticFunctionTag*, RE::TESObjectREFR* a_spot)
		{
			Spot::Prepare(a_spot);
		}

		// The catch-data record drawn by the last StartCast, or None for junk or no bite.
		RE::TESForm* GetCastCatch(RE::StaticFunctionTag*)
		{
			const auto result = Cast::LastResult();
			return result.bite ? result.catchData : nullptr;
		}

		// Whether the last StartCast drew a rare species (rare-catch fanfare).
		bool IsCastRare(RE::StaticFunctionTag*)
		{
			const auto result = Cast::LastResult();
			return result.bite && result.rare;
		}

		// A fish was landed (a_landed) or got away at this spot: lowers the area's stock.
		// Not callable from tasklets: it reads where the player stands, on the main thread.
		void ReportCatch(RE::StaticFunctionTag*, RE::TESObjectREFR* a_spot, bool a_landed)
		{
			Stock::Catch(a_spot, a_landed);
		}

		// Why the last cast is slow, in words, for a notification while the player waits.
		RE::BSFixedString GetCastHint(RE::StaticFunctionTag*)
		{
			return Cast::LastReport().hint;
		}

		// Real seconds a cast waits at most; 0 = until a bite.
		float GetWaitLimit(RE::StaticFunctionTag*)
		{
			return Settings::Get().waitLimit;
		}

		void SetWaitLimit(RE::StaticFunctionTag*, float a_seconds)
		{
			auto values = Settings::Get();
			values.waitLimit = a_seconds;
			Settings::Set(values);
		}

		// Whether the fishing script should write its [TidesOfTamriel] trace lines.
		bool IsPapyrusTrace(RE::StaticFunctionTag*)
		{
			return Settings::Get().papyrusTrace;
		}
	}

	bool RegisterFunctions(RE::BSScript::IVirtualMachine* a_vm)
	{
		a_vm->RegisterFunction("GetPluginVersion"sv, ScriptName, GetPluginVersion, true);
		a_vm->RegisterFunction("StartCast"sv, ScriptName, StartCast);
		a_vm->RegisterFunction("PrepareSpot"sv, ScriptName, PrepareSpot, true);
		a_vm->RegisterFunction("GetCastCatch"sv, ScriptName, GetCastCatch, true);
		a_vm->RegisterFunction("IsCastRare"sv, ScriptName, IsCastRare, true);
		a_vm->RegisterFunction("GetCastHint"sv, ScriptName, GetCastHint, true);
		a_vm->RegisterFunction("ReportCatch"sv, ScriptName, ReportCatch);
		a_vm->RegisterFunction("GetWaitLimit"sv, ScriptName, GetWaitLimit, true);
		a_vm->RegisterFunction("SetWaitLimit"sv, ScriptName, SetWaitLimit, true);
		a_vm->RegisterFunction("IsPapyrusTrace"sv, ScriptName, IsPapyrusTrace, true);
		logs::info("Registered Papyrus natives for {}", ScriptName);
		return true;
	}
}
