#pragma once

// Species profiles: when and where each fish bites. Loaded from
// Data/SKSE/Plugins/TidesOfTamriel/species/*.json once the game data is loaded.
// The catch-data records, fish items and nibble sequences stay vanilla; a profile only
// adds the bite-rate side.
namespace Species
{
	// The vanilla catch lists a species can appear in. Rain swaps stream and lake to their
	// rain lists; arctic and cave have one list each.
	enum class Habitat : std::uint8_t
	{
		StreamClear,
		StreamRain,
		LakeClear,
		LakeRain,
		Arctic,
		Cave,
		Count
	};
	inline constexpr std::size_t kHabitatCount = std::to_underlying(Habitat::Count);

	// JSON key for each habitat, in enum order.
	inline constexpr std::array<std::string_view, kHabitatCount> kHabitatKeys{
		"streamClear"sv, "streamRain"sv, "lakeClear"sv, "lakeRain"sv, "arctic"sv, "cave"sv
	};

	// Vanilla sorts fish into small and large lists; rods favour one or the other.
	enum class Size : std::uint8_t
	{
		Small,
		Large
	};

	using HourCurve = std::array<float, 24>;
	using MonthCurve = std::array<float, 12>;

	struct Profile
	{
		std::string           name;
		std::string           sourceFile;  // for log messages
		RE::TESObjectACTI*    catchData{ nullptr };
		Size                  size{ Size::Small };
		bool                  rare{ false };  // vanilla plays the rare-catch fanfare
		std::array<float, kHabitatCount> habitat{};  // relative bite weight; 0 = does not live there
		HourCurve             light{};   // multiplier per game hour (0-23)
		MonthCurve            months{};  // multiplier per game month; 1.0 unless seasons are supported

		[[nodiscard]] float Weight(Habitat a_habitat) const { return habitat[std::to_underlying(a_habitat)]; }
	};

	// One loaded set of profiles. Never changed after loading: a reload builds a new table.
	struct Table
	{
		std::vector<Profile>                        profiles;
		std::unordered_map<RE::FormID, std::size_t> byCatchData;
		std::size_t                                 files{ 0 };

		[[nodiscard]] const Profile* Find(RE::FormID a_catchData) const;
	};

	class Registry
	{
	public:
		[[nodiscard]] static Registry& Get();

		// Reads every profile file. Call after kDataLoaded, when forms can be resolved.
		// Calling it again reloads from scratch (the debug menu does); readers holding the
		// old table keep it until they let go.
		void Load();

		// The current table; hold the pointer for the whole computation. Never null.
		[[nodiscard]] std::shared_ptr<const Table> Snapshot() const;

	private:
		mutable std::mutex           lock_;
		std::shared_ptr<const Table> table_{ std::make_shared<const Table>() };
	};
}
