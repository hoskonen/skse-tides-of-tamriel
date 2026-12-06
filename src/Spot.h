#pragma once

// M2 spot quality: what the water at the cast point looks like, turned into one multiplier on
// every fish's bite rate.
//
//   spot = quality x richness
//   quality  = depth x shore x current x waterfall x cover x fish signs x hand-placed spot,
//              clamped to 0.3-2.0
//   richness = hidden, fixed per place, 0.6-1.5 from a noise field over the world
//
// Features are measured once per 512-unit square (about 7 m) and kept for the session, so a
// place scores the same however the cast lands. Measuring raycasts and walks the cell's
// references, which belongs on the main thread: Prepare() queues it when fishing starts, and
// the cast, which runs on a Papyrus thread, reads the result. A cast that comes before its
// measurement counts as an average spot and queues one for the next cast.
//
// First pass: one quality for every species. Species depth bands and liking for current come
// with the tuning pass; conditions (hour, weather) per feature come with M3.
namespace Spot
{
	struct Score
	{
		bool        measured{ false };  // false: neutral, nothing measured yet for this spot
		std::string place;              // location name, else the cell or worldspace
		std::string where;              // cell or worldspace, square and point, for the log

		// Features
		bool          depthKnown{ false };
		float         depth{ 0.0f };          // units, 70 = about 1 m
		std::string   depthSource;            // "ray", "rings", "plants"
		float         shore{ 0.0f };          // share of the near depth samples on dry ground, 0-1
		std::uint32_t current{ 0 };           // rapids, foam and splash effects within 600
		float         waterfall{ 0.0f };      // distance to the nearest waterfall within 800, 0 = none
		std::uint32_t cover{ 0 };             // rocks, wood, structures and plants in the water within 512
		std::uint32_t fishSigns{ 0 };         // fish, shoals and pond fish spawners within 1000
		bool          handPlaced{ false };    // one of the fishing ESM's own spots
		std::vector<std::string> fishSeen;    // names of live fish nearby, for later species hints

		// Factors
		float depthFactor{ 1.0f };
		float shoreFactor{ 1.0f };
		float currentFactor{ 1.0f };
		float waterfallFactor{ 1.0f };
		float coverFactor{ 1.0f };
		float fishFactor{ 1.0f };
		float handPlacedFactor{ 1.0f };
		float quality{ 1.0f };
		float richness{ 1.0f };
		float total{ 1.0f };  // quality x richness: the multiplier on every fish's rate
	};

	// Queues a measurement of a_spot (the fishing supplies) on the main thread. Any thread.
	void Prepare(RE::TESObjectREFR* a_spot);

	// The score for a cast at a_spot. Any thread. Neutral, and queues a measurement, if the
	// spot has not been measured where it stands now.
	[[nodiscard]] Score ForCast(RE::TESObjectREFR* a_spot);

	// Debug, for the cast distance: 3, 6 and 10 s after a cast, logs the parts of the player's
	// 3D (the rod, drawn by Immersive Equipment Displays, with its line) that reach farthest out,
	// and how far ahead of the player they are. Any thread.
	void TraceLine();

	// The spot fished most recently (measured or cast at), for the menu. spot 0 = none yet.
	struct Current
	{
		RE::FormID spot{ 0 };
		Score      score;
	};
	[[nodiscard]] Current Latest();

	// One word for a spot multiplier: poor, below average, average, good, excellent.
	[[nodiscard]] std::string_view Rating(float a_total);

	// Human-readable lines for the log and the menu.
	[[nodiscard]] std::vector<std::string> Describe(const Score& a_score);
}
