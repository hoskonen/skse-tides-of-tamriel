#pragma once

// One fishing cast: every species' bite rate under the current conditions, then a random
// wait and catch drawn from them.
//
//   rate_s = base x habitat weight x stock x drift x spot x weather x moon x light(hour) x month x rod
//   wait   = -ln(U) / sum(rate_s)        (real seconds)
//
// Rates are per real second, so a cast feels the same at any timescale. Junk has its own
// small rate that does not depend on stock.
namespace Cast
{
	// Vanilla biome values on ccBGSSSE001_FishingActScript.BiomeType.
	enum class Biome : std::int32_t
	{
		Stream = 0,
		Lake = 1,
		Arctic = 2,
		Cave = 3
	};

	// Vanilla ccBGSSSE001_FishingSystemScript rod types. Values 4 and up come from
	// Fishing Extension Framework and count as neutral.
	enum class Rod : std::int32_t
	{
		None = -1,
		Imperial = 0,
		Alikri = 1,
		Argonian = 2,
		Dwarven = 3
	};

	struct Input
	{
		RE::TESObjectREFR* spot{ nullptr };    // the fishing supplies: hand-placed check, log
		std::int32_t       biome{ 0 };         // Biome
		bool               raining{ false };   // the vanilla script's GetInRain()
		std::int32_t       rod{ 0 };           // Rod
		std::int32_t       population{ 4 };    // the spot's vanilla fish population; logged only (stock comes from Stock)
	};

	struct Result
	{
		bool         bite{ false };           // false: nothing bites within the wait limit
		float        wait{ -1.0f };           // real seconds until the bite, -1 without one
		RE::TESForm* catchData{ nullptr };    // drawn species; nullptr = junk (or no bite)
		bool         rare{ false };           // the drawn species plays the rare-catch fanfare
	};

	// Everything that went into the last cast, for the debug menu.
	struct Report
	{
		struct Entry
		{
			std::string name;  // "junk" for the junk rate
			float       share{ 0.0f };
			float       weight{ 0.0f };
			float       light{ 1.0f };
			float       month{ 1.0f };
			float       rod{ 1.0f };
		};

		std::uint32_t      number{ 0 };  // 0 = no cast yet this session
		RE::FormID         spot{ 0 };
		std::string        conditions;  // "stream clear, hour 9.5, month 7, rod Imperial, stock 0.85 x drift 0.84 = x0.71 ..."
		float              total{ 0.0f };
		float              spotFactor{ 1.0f };  // Spot::Score::total, on every fish's rate
		std::vector<std::string> spotLines;     // Spot::Describe
		float              weatherFactor{ 1.0f };  // Weather::Reading::total (W x M), on every fish's rate
		std::vector<std::string> weatherLines;  // Weather::Describe
		std::string        hint;  // what a long wait means, in words; shown after a minute without a bite
		float              waitLimit{ 0.0f };
		std::vector<Entry> entries;
		bool               bite{ false };
		float              wait{ -1.0f };
		std::string        caught;  // species name, "junk", or empty without a bite
	};

	// Draws a cast and remembers it for LastResult(). The wait limit comes from Settings.
	Result Start(const Input& a_input);

	[[nodiscard]] Result LastResult();
	[[nodiscard]] Report LastReport();
}
