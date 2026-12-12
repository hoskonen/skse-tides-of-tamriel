#pragma once

// Weather and moon factors of the bite-rate model (milestone M3).
//
//   W = pressure x sky x wind      clamped 0.3-2.0
//   M = moon phase                 0.85-1.2
//
//   pressure: the trend, from the weather history. A front coming in (pleasant or cloudy to
//             rain or snow) makes fish feed hard for the first hours; the clear day after it
//             is slow.
//   sky:      cloud and precipitation now. Overcast beats bright sun, light rain washes food
//             in, thunderstorms and blizzards shut fish down.
//   wind:     lakes only. A breeze ripples the surface and helps, a gale hurts.
//   moon:     a small solunar effect: full and new moon help, the quarters are slow.
//
// Caves feel only half of the pressure trend and the moon, and no sky or wind.
//
// The weather history is sampled on the main thread every few seconds outdoors and kept in
// the co-save, because the pressure trend needs the hours before the cast.
namespace Weather
{
	enum class Kind : std::int8_t
	{
		Unknown = -1,
		Pleasant = 0,
		Cloudy = 1,
		Rainy = 2,
		Snow = 3
	};

	struct Reading
	{
		bool        known{ false };     // false: no sky to read (factors stay 1.0)
		bool        cave{ false };      // biome cave: sky and wind left out
		RE::FormID  record{ 0 };        // current weather record
		Kind        kind{ Kind::Unknown };
		float       wind{ 0.0f };       // 0-1, blended between last and current weather
		bool        thunder{ false };
		float       blend{ 1.0f };      // how far the change to the current weather has gone
		Kind        before{ Kind::Unknown };
		float       hoursSince{ -1.0f };  // game hours since the class last changed, -1 unknown
		std::int32_t moonPhase{ -1 };   // RE::Moon::Phase, -1 without moons
		float       sunUp{ 0.0f };      // Sky::GetSunriseEnd, game hour
		float       sunDown{ 0.0f };    // Sky::GetSunsetBegin

		float pressure{ 1.0f };
		float sky{ 1.0f };
		float windFactor{ 1.0f };
		float weather{ 1.0f };          // W, clamped
		float moon{ 1.0f };             // M
		float total{ 1.0f };            // W x M

		std::string pressureWhy;        // "front coming in", "clearing after rain", ...
		std::string skyWhy;
		std::string windWhy;
	};

	// Conditions for a cast in a_biome (Cast::Biome values). Main thread.
	[[nodiscard]] Reading ForCast(std::int32_t a_biome);

	// The log and menu lines for a reading.
	[[nodiscard]] std::vector<std::string> Describe(const Reading& a_reading);

	// When the weather is the main reason for a slow cast: its factor and the words for it.
	struct Cause
	{
		float       factor{ 1.0f };
		std::string text;
	};
	[[nodiscard]] Cause WeakestPart(const Reading& a_reading);

	[[nodiscard]] std::string_view KindName(Kind a_kind);

	// Starts sampling the weather history. Call at kDataLoaded.
	void Start();

	// Co-save (called by Cosave).
	inline constexpr std::uint32_t kRecord = 'WTHR';
	void Save(SKSE::SerializationInterface* a_intfc);
	void Load(SKSE::SerializationInterface* a_intfc, std::uint32_t a_version);
	void Revert();
}
