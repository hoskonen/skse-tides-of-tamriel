#pragma once

// M2 research tool: measures the water around a point in front of the player, so we can see
// which features the game exposes before deciding how spots are scored. Shown on the
// "Spot probe" page of the debug menu; a manual measurement is also written to the log.
//
// Measurements run on the game's main thread (SKSE task queue); the menu reads the last result.
namespace SpotProbe
{
	// Kinds of nearby objects, matched on the base object's model path.
	enum class Feature : std::uint32_t
	{
		Waterfall,
		FlowingWater,  // river and rapids effects, water planes with a flow map
		Rock,
		Wood,          // logs, stumps, driftwood, roots
		Plants,        // reeds, lily pads, kelp
		Structure,     // docks, piers, bridges, mills, boats
		Fish,          // CC fish shoals, pond fish and their spawners
		FishingSpot,   // CC fishing supplies and their effect markers
		kCount
	};
	inline constexpr std::array<std::string_view, static_cast<std::size_t>(Feature::kCount)> kFeatureNames{
		"waterfall", "flowing water", "rock", "wood", "plants", "structure", "fish", "fishing spot"
	};

	struct Sample
	{
		float radius{ 0.0f };
		float angle{ 0.0f };     // degrees, 0 = straight ahead
		bool  hit{ false };      // the ray found ground
		float depth{ 0.0f };     // water height - ground height; negative = dry land
	};

	struct Ref
	{
		RE::FormID  formID{ 0 };
		std::string type;      // base form type, e.g. STAT, ACTI
		std::string name;      // base name, or editor ID if the game kept one
		std::string model;
		float       distance{ 0.0f };
		float       height{ 0.0f };  // reference z - water surface
		bool          inWater{ false };  // outdoors: terrain under it below the surface; caves: origin below it
		std::uint32_t featureMask{ 0 };  // bit per Feature
		std::string   features;  // matched features, comma separated; "water plane" for water activators
	};

	struct Result
	{
		std::uint32_t number{ 0 };  // 0 = nothing measured yet
		std::string   error;        // set instead of the measurements when the probe cannot run

		// Where
		std::string  cell;
		std::string  worldspace;
		std::string  location;
		bool         interior{ false };
		RE::NiPoint3 player;
		RE::NiPoint3 point;
		float        distance{ 0.0f };

		// Water
		bool        cellWater{ false };    // TESObjectCELL::GetWaterHeight found water here
		float       cellWaterHeight{ 0.0f };
		float       tesWaterHeight{ 0.0f };  // TES::GetWaterHeight, which also sees placed water planes
		std::string waterForm;             // cell water type (XCWT) or the worldspace default
		bool        flowmap{ false };      // that water form has a flow map (rivers)

		// Ground under the point
		bool        land{ false };
		float       landHeight{ 0.0f };
		bool        pickHit{ false };
		float       pickHeight{ 0.0f };
		std::string pickWhat;  // collision layer and reference the ray hit
		float       depthLand{ 0.0f };
		float       depthPick{ 0.0f };
		bool        dry{ false };      // the point itself is on dry ground (by the ray, else the land)
		bool        partial{ false };  // stopped after the centre: dry, rings and references skipped

		// Rings of depth samples around the point
		std::vector<Sample> samples;

		// Nearby objects
		float                                                                 refRadius{ 0.0f };
		std::uint32_t                                                         refsScanned{ 0 };
		std::array<std::uint32_t, static_cast<std::size_t>(Feature::kCount)> featureCounts{};
		std::array<float, static_cast<std::size_t>(Feature::kCount)>         featureNearest{};  // 0 = none
		std::uint32_t                                                         waterPlanes{ 0 };
		std::vector<Ref>                                                      refs;  // every matched one, nearest first (the menu shows the first kMaxShown)
	};

	// Measures at a_point (its z is replaced by the water surface), looking along a_heading
	// (radians, the game's angle Z). a_origin is where the reference scan starts from, the
	// player or the fishing marker. Main thread only: it raycasts and walks the cell's references.
	// a_stopIfDry: when the point is on dry ground, return after the centre ray (partial).
	[[nodiscard]] Result MeasureAt(RE::TESObjectREFR* a_origin, const RE::NiPoint3& a_point, float a_heading, bool a_stopIfDry = false);

	// References kept in a menu or log probe result.
	inline constexpr std::size_t kMaxShown = 60;

	// Queues a measurement at a_distance units in front of the player. a_log also writes the
	// result to TidesOfTamriel.log. Ignored while an earlier request is still queued.
	void Request(float a_distance, bool a_log);

	[[nodiscard]] Result Latest();
	[[nodiscard]] bool   Pending();
}
