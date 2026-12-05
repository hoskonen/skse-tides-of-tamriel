#pragma once

// FishingEnv: native functions for the Tides of Tamriel Papyrus scripts.
// Planned API (see docs/): GetBiteRates(spot) reading water type, depth (raycast),
// weather history, wind, season, moon and the per-cell fish population grid.
namespace FishingEnv
{
	inline constexpr auto ScriptName = "FishingEnv"sv;

	// Registered through SKSE::GetPapyrusInterface().
	bool RegisterFunctions(RE::BSScript::IVirtualMachine* a_vm);
}
