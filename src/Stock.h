#pragma once

// Fish stock per area, kept in the SKSE co-save. Replaces vanilla's population (4 fish per
// spot, refilled every morning) as the density factor D of the bite-rate model.
//
//   D = stock x drift
//   stock: 1.0 = carrying capacity. A landed fish takes kCatchCost, a lost one half that (it
//          spooks the rest). Never below kMinStock: fish drift in from elsewhere. Regrows
//          logistically, about half the way back in 3-4 game days.
//   drift: 0.8-1.2, changes smoothly from day to day per area: fish follow their food, so a
//          good place still has off days.
//
// An area is one exterior cell (4096 units, about 58 m) of the worldspace, or a whole interior
// cell. Only depleted areas are stored; an area back at full stock is dropped on save.
namespace Stock
{
	struct Area
	{
		RE::FormID   space{ 0 };  // worldspace, or the interior cell
		std::int32_t x{ 0 };
		std::int32_t y{ 0 };

		auto operator<=>(const Area&) const = default;
	};

	struct Reading
	{
		bool  known{ false };  // false: the spot has no cell (neutral reading)
		Area  area;
		float stock{ 1.0f };
		float drift{ 1.0f };
		float factor{ 1.0f };  // stock x drift
	};

	// The stock where a_spot stands, regrown to now. Any thread.
	[[nodiscard]] Reading Get(RE::TESObjectREFR* a_spot);

	// A fish was landed (a_landed) or got away at a_spot. Any thread.
	void Catch(RE::TESObjectREFR* a_spot, bool a_landed);

	// Co-save (called by Cosave).
	inline constexpr std::uint32_t kRecord = 'STCK';
	void Save(SKSE::SerializationInterface* a_intfc);
	void Load(SKSE::SerializationInterface* a_intfc, std::uint32_t a_version);
	void Revert();
}
