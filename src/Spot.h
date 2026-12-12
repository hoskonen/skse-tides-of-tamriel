#pragma once

// M2 spot quality: what the water at the cast point looks like, turned into one multiplier on
// every fish's bite rate.
//
//   spot = quality x richness
//   quality  = depth x shore x current x waterfall x cover x fish signs x hand-placed spot,
//              clamped to 0.3-2.0
//   richness = hidden, fixed per place, 0.6-1.5 from a noise field over the world
//
// Features are measured where the line lands (640 units in front of the player) and kept per
// 512-unit landing square (about 7 m) until the next game load. Measuring raycasts and walks the
// cell's references, on the main thread: Prepare() queues a measurement when fishing starts, and
// ForCast() (StartCast runs at the frame's sync point) measures itself if nothing is cached.
//
// First pass: one quality for every species. Species depth bands and liking for current come
// with the tuning pass; features matched to conditions (hour, weather) come later.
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

		float measureMs{ 0.0f };  // how long the measurement took, for the log
	};

	// Queues a measurement from a_spot's fishing marker (a_spot is the fishing supplies). Any
	// thread: the game is only read inside the queued task.
	void Prepare(RE::TESObjectREFR* a_spot);

	// The score for a cast at a_spot, measured from where the player stands. Main thread (or the
	// frame's sync point): measures there and then if nothing is cached. Neutral if it cannot.
	[[nodiscard]] Score ForCast(RE::TESObjectREFR* a_spot);

	// Forgets every measurement: on game load, since fish, shoals and disabled objects differ
	// between saves.
	void Clear();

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
