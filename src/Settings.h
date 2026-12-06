#pragma once

// Player settings, read when the game data has loaded:
//   Data/SKSE/Plugins/TidesOfTamriel/settings.json       shipped defaults, with comments
//   Data/SKSE/Plugins/TidesOfTamriel/settings.user.json  written by the in-game menu; its keys
//                                                        override the defaults
// Under MO2 the user file lands in the overwrite folder.
namespace Settings
{
	struct Values
	{
		// Real seconds a cast waits at most before "Fish seem to not be biting at this spot".
		// 0 waits until a bite.
		float waitLimit{ 0.0f };

		// Debug: every factor of every cast in TidesOfTamriel.log.
		bool logCasts{ false };

		// Debug: [TidesOfTamriel] lines from the fishing script in the Papyrus log.
		bool papyrusTrace{ false };
	};

	void Load();

	[[nodiscard]] Values Get();
	void                 Set(const Values& a_values);

	// Writes the current values to settings.user.json. Returns an error message on failure.
	[[nodiscard]] std::optional<std::string> Save();

	// Deletes settings.user.json and reloads the shipped defaults.
	void ResetToDefaults();
}
