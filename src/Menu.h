#pragma once

// In-game menu through SKSE Menu Framework (Mod Control Panel > Tides of Tamriel): settings,
// the last cast's factors and the loaded species. Optional: without the framework installed
// nothing is registered and settings.json still applies.
namespace Menu
{
	// Call at kPostLoad, once every SKSE plugin (and so the framework's DLL) is loaded.
	void Register();
}
