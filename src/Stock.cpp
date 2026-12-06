#include "Stock.h"

#include "Settings.h"

#include <cmath>
#include <map>
#include <mutex>

namespace Stock
{
	namespace
	{
		constexpr float kAreaSize = 4096.0f;
		constexpr float kCatchCost = 0.15f;  // a landed fish
		constexpr float kLostCost = 0.075f;  // a fish that got away
		constexpr float kMinStock = 0.1f;
		constexpr float kFullStock = 0.995f;  // counts as full, dropped from the save
		constexpr float kRegrowth = 0.36f;    // logistic rate per game day: 0.4 -> 0.7 in about 3.5 days
		constexpr float kDriftMin = 0.8f;
		constexpr float kDriftMax = 1.2f;
		constexpr std::uint64_t kDriftSeed = 0x6472696674ull;  // "drift"; the shared-world seed

		// Co-save: one unique ID for the whole plugin, one record type per kind of data.
		constexpr std::uint32_t kUniqueID = 'TIDE';
		constexpr std::uint32_t kStockRecord = 'STCK';
		constexpr std::uint32_t kStockVersion = 1;

		struct Entry
		{
			float stock{ 1.0f };
			float day{ 0.0f };  // game days passed when stock was last set
		};

		std::mutex            lock;
		std::map<Area, Entry> areas;

		float DaysPassed()
		{
			const auto calendar = RE::Calendar::GetSingleton();
			return calendar ? calendar->GetDaysPassed() : 0.0f;
		}

		// Logistic regrowth from a_entry.stock over the days since a_entry.day.
		float Regrown(const Entry& a_entry, float a_now)
		{
			const float days = a_now - a_entry.day;
			if (days <= 0.0f) {
				return a_entry.stock;
			}
			const float s0 = std::clamp(a_entry.stock, kMinStock, 1.0f);
			const float s = 1.0f / (1.0f + ((1.0f - s0) / s0) * std::exp(-kRegrowth * days));
			return std::clamp(s, kMinStock, 1.0f);
		}

		std::uint64_t Mix(std::uint64_t a_value)
		{
			a_value += 0x9E3779B97F4A7C15ull;
			a_value = (a_value ^ (a_value >> 30)) * 0xBF58476D1CE4E5B9ull;
			a_value = (a_value ^ (a_value >> 27)) * 0x94D049BB133111EBull;
			return a_value ^ (a_value >> 31);
		}

		float DayValue(const Area& a_area, std::int64_t a_day)
		{
			auto h = Mix(kDriftSeed ^ a_area.space);
			h = Mix(h ^ static_cast<std::uint64_t>(static_cast<std::int64_t>(a_area.x)));
			h = Mix(h ^ static_cast<std::uint64_t>(static_cast<std::int64_t>(a_area.y)));
			h = Mix(h ^ static_cast<std::uint64_t>(a_day));
			return static_cast<float>(h >> 40) / static_cast<float>(1ull << 24);
		}

		// Smooth from one day's value to the next, so the drift does not jump at midnight.
		float Drift(const Area& a_area, float a_now)
		{
			const float floor = std::floor(a_now);
			const auto  day = static_cast<std::int64_t>(floor);
			const float t = a_now - floor;
			const float v = std::lerp(DayValue(a_area, day), DayValue(a_area, day + 1), t * t * (3.0f - 2.0f * t));
			return kDriftMin + (kDriftMax - kDriftMin) * v;
		}

		std::optional<Area> AreaOf(RE::TESObjectREFR* a_spot)
		{
			if (!a_spot) {
				return std::nullopt;
			}
			const auto cell = a_spot->GetParentCell();
			if (!cell) {
				return std::nullopt;
			}
			if (cell->IsInteriorCell()) {
				return Area{ cell->GetFormID(), 0, 0 };
			}
			const auto worldspace = cell->GetRuntimeData().worldSpace;
			if (!worldspace) {
				return std::nullopt;
			}
			const auto position = a_spot->GetPosition();
			return Area{ worldspace->GetFormID(), static_cast<std::int32_t>(std::floor(position.x / kAreaSize)),
				static_cast<std::int32_t>(std::floor(position.y / kAreaSize)) };
		}

		// ---- co-save ----

		void OnSave(SKSE::SerializationInterface* a_intfc)
		{
			std::scoped_lock guard{ lock };
			const float now = DaysPassed();
			// Regrow everything to now and drop what is full again.
			for (auto it = areas.begin(); it != areas.end();) {
				it->second = { Regrown(it->second, now), now };
				it = it->second.stock >= kFullStock ? areas.erase(it) : std::next(it);
			}
			if (!a_intfc->OpenRecord(kStockRecord, kStockVersion)) {
				logs::error("Co-save: could not open the stock record");
				return;
			}
			const auto count = static_cast<std::uint32_t>(areas.size());
			a_intfc->WriteRecordData(count);
			for (const auto& [area, entry] : areas) {
				a_intfc->WriteRecordData(area.space);
				a_intfc->WriteRecordData(area.x);
				a_intfc->WriteRecordData(area.y);
				a_intfc->WriteRecordData(entry.stock);
				a_intfc->WriteRecordData(entry.day);
			}
			logs::info("Co-save: saved stock for {} depleted area(s)", count);
		}

		void ReadStock(SKSE::SerializationInterface* a_intfc, std::uint32_t a_version)
		{
			if (a_version != kStockVersion) {
				logs::warn("Co-save: stock record version {} unknown, skipped", a_version);
				return;
			}
			std::uint32_t count = 0;
			if (a_intfc->ReadRecordData(count) != sizeof(count)) {
				return;
			}
			std::uint32_t kept = 0;
			for (std::uint32_t i = 0; i < count; ++i) {
				Area  area;
				Entry entry;
				if (a_intfc->ReadRecordData(area.space) != sizeof(area.space) || a_intfc->ReadRecordData(area.x) != sizeof(area.x) ||
					a_intfc->ReadRecordData(area.y) != sizeof(area.y) || a_intfc->ReadRecordData(entry.stock) != sizeof(entry.stock) ||
					a_intfc->ReadRecordData(entry.day) != sizeof(entry.day)) {
					logs::warn("Co-save: stock record cut short after {} area(s)", i);
					break;
				}
				// The load order may have changed since the save: worldspaces and cells from
				// plugins get new form IDs. One that no longer exists is dropped.
				RE::FormID resolved = 0;
				if (!a_intfc->ResolveFormID(area.space, resolved)) {
					continue;
				}
				area.space = resolved;
				areas[area] = entry;
				++kept;
			}
			logs::info("Co-save: loaded stock for {} depleted area(s)", kept);
		}

		void OnLoad(SKSE::SerializationInterface* a_intfc)
		{
			std::scoped_lock guard{ lock };
			areas.clear();
			std::uint32_t type = 0;
			std::uint32_t version = 0;
			std::uint32_t length = 0;
			while (a_intfc->GetNextRecordInfo(type, version, length)) {
				switch (type) {
				case kStockRecord:
					ReadStock(a_intfc, version);
					break;
				default:
					// A record from a newer version of the plugin: skip it.
					logs::warn("Co-save: unknown record {:08X}, skipped", type);
					break;
				}
			}
		}

		void OnRevert(SKSE::SerializationInterface*)
		{
			std::scoped_lock guard{ lock };
			areas.clear();
		}
	}

	Reading Get(RE::TESObjectREFR* a_spot)
	{
		Reading reading;
		const auto area = AreaOf(a_spot);
		if (!area) {
			return reading;
		}
		const float now = DaysPassed();
		reading.known = true;
		reading.area = *area;
		{
			std::scoped_lock guard{ lock };
			if (const auto it = areas.find(*area); it != areas.end()) {
				reading.stock = Regrown(it->second, now);
			}
		}
		reading.drift = Drift(*area, now);
		reading.factor = reading.stock * reading.drift;
		return reading;
	}

	void Catch(RE::TESObjectREFR* a_spot, bool a_landed)
	{
		const auto area = AreaOf(a_spot);
		if (!area) {
			return;
		}
		const float now = DaysPassed();
		float       before = 1.0f;
		float       after = 1.0f;
		{
			std::scoped_lock guard{ lock };
			auto& entry = areas[*area];
			if (entry.day == 0.0f && entry.stock == 1.0f) {
				entry.day = now;  // new entry: full until now
			}
			before = Regrown(entry, now);
			after = (std::max)(before - (a_landed ? kCatchCost : kLostCost), kMinStock);
			entry = { after, now };
		}
		if (Settings::Get().logCasts) {
			logs::info("Stock {:08X} ({}, {}): fish {}, {:.2f} -> {:.2f}", area->space, area->x, area->y, a_landed ? "landed" : "lost",
				before, after);
		}
	}

	void Install()
	{
		const auto serialization = SKSE::GetSerializationInterface();
		serialization->SetUniqueID(kUniqueID);
		serialization->SetSaveCallback(OnSave);
		serialization->SetLoadCallback(OnLoad);
		serialization->SetRevertCallback(OnRevert);
	}
}
