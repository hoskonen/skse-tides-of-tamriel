#include "Spot.h"

#include "Settings.h"
#include "SpotProbe.h"

#include <cmath>
#include <map>
#include <chrono>
#include <mutex>
#include <thread>
#include <unordered_map>
#include <unordered_set>

namespace Spot
{
	namespace
	{
		using SpotProbe::Feature;

		// Where the line lands: this far in front of the fishing marker, in the direction the
		// marker faces. Measured in game (line trace, Riverwood, Immersive Fishing's cast): the
		// line ends 617-632 units ahead. When that point is dry (a narrow stream's far bank), the
		// next shorter distance is tried.
		constexpr std::array kCastDistances{ 620.0f, 500.0f, 400.0f, 300.0f, 200.0f };

		constexpr float kSquare = 512.0f;            // features are cached per square
		constexpr float kCurrentRadius = 600.0f;
		constexpr float kWaterfallRadius = 800.0f;
		constexpr float kCoverRadius = 512.0f;
		constexpr float kFishRadius = 1000.0f;
		constexpr float kPlantDepthRadius = 512.0f;

		// Hidden richness: value noise over a 4096-unit lattice (about 58 m, one exterior
		// cell), 0.6-1.5. One fixed seed for now: the "shared world" setting.
		constexpr float         kRichnessCell = 4096.0f;
		constexpr float         kRichnessMin = 0.6f;
		constexpr float         kRichnessMax = 1.5f;
		constexpr std::uint64_t kSharedSeed = 0x7469646573ull;  // "tides"

		constexpr float kQualityMin = 0.3f;
		constexpr float kQualityMax = 2.0f;

		struct Key
		{
			RE::FormID   space{ 0 };  // worldspace, or the cell indoors
			std::int32_t x{ 0 };
			std::int32_t y{ 0 };

			auto operator<=>(const Key&) const = default;
		};

		struct Placed
		{
			RE::NiPoint3 position;  // where the spot stood when it was measured
			Score        score;
		};

		std::mutex                               lock;
		std::map<Key, Score>                     squares;  // measured features per square, this session
		std::unordered_map<RE::FormID, Placed>   spots;    // last measurement per fishing spot
		std::unordered_set<RE::FormID>           queued;
		Current                                  latest;

		bool SameSpot(const RE::NiPoint3& a_left, const RE::NiPoint3& a_right)
		{
			return a_left.GetDistance(a_right) < 16.0f;
		}

		// ---- hidden richness ----

		std::uint64_t Mix(std::uint64_t a_value)
		{
			// splitmix64
			a_value += 0x9E3779B97F4A7C15ull;
			a_value = (a_value ^ (a_value >> 30)) * 0xBF58476D1CE4E5B9ull;
			a_value = (a_value ^ (a_value >> 27)) * 0x94D049BB133111EBull;
			return a_value ^ (a_value >> 31);
		}

		float LatticeValue(RE::FormID a_space, std::int64_t a_x, std::int64_t a_y)
		{
			auto h = Mix(kSharedSeed ^ a_space);
			h = Mix(h ^ static_cast<std::uint64_t>(a_x));
			h = Mix(h ^ static_cast<std::uint64_t>(a_y));
			return static_cast<float>(h >> 40) / static_cast<float>(1ull << 24);
		}

		float Richness(RE::FormID a_space, float a_x, float a_y)
		{
			const float fx = a_x / kRichnessCell;
			const float fy = a_y / kRichnessCell;
			const auto  ix = static_cast<std::int64_t>(std::floor(fx));
			const auto  iy = static_cast<std::int64_t>(std::floor(fy));
			const auto  smooth = [](float t) { return t * t * (3.0f - 2.0f * t); };
			const float tx = smooth(fx - static_cast<float>(ix));
			const float ty = smooth(fy - static_cast<float>(iy));
			const float a = LatticeValue(a_space, ix, iy);
			const float b = LatticeValue(a_space, ix + 1, iy);
			const float c = LatticeValue(a_space, ix, iy + 1);
			const float d = LatticeValue(a_space, ix + 1, iy + 1);
			const float v = std::lerp(std::lerp(a, b, tx), std::lerp(c, d, tx), ty);
			// Geometric, so the middle of the range is about x0.95, not x1.05.
			return kRichnessMin * std::pow(kRichnessMax / kRichnessMin, v);
		}

		// ---- features to factors ----

		// Piecewise linear through (depth, factor) points. 70 units is about 1 m.
		float DepthFactor(float a_depth)
		{
			constexpr std::array<std::pair<float, float>, 7> kPoints{ {
				{ 0.0f, 0.3f },     // a puddle
				{ 35.0f, 0.3f },    // under half a metre
				{ 70.0f, 0.7f },
				{ 140.0f, 1.0f },
				{ 210.0f, 1.15f },  // 3-6 m: the best water
				{ 420.0f, 1.15f },
				{ 700.0f, 1.05f },  // deep open water
			} };
			if (a_depth <= kPoints.front().first) {
				return kPoints.front().second;
			}
			for (std::size_t i = 1; i < kPoints.size(); ++i) {
				if (a_depth <= kPoints[i].first) {
					const auto [x0, y0] = kPoints[i - 1];
					const auto [x1, y1] = kPoints[i];
					return y0 + (y1 - y0) * (a_depth - x0) / (x1 - x0);
				}
			}
			return kPoints.back().second;
		}

		float ShoreFactor(float a_shore)
		{
			if (a_shore < 0.05f) {
				return 1.0f;   // open water
			}
			if (a_shore <= 0.6f) {
				return 1.1f;   // along a bank, a bay or a point
			}
			if (a_shore <= 0.85f) {
				return 1.0f;
			}
			return 0.8f;       // a pocket of water with land almost all round
		}

		void Finish(Score& a_score)
		{
			a_score.depthFactor = a_score.depthKnown ? DepthFactor(a_score.depth) : 1.0f;
			a_score.shoreFactor = ShoreFactor(a_score.shore);
			a_score.currentFactor = a_score.current > 0 ? 1.15f : 1.0f;
			a_score.waterfallFactor = a_score.waterfall > 0.0f ? 1.3f - 0.3f * (a_score.waterfall / kWaterfallRadius) : 1.0f;
			a_score.coverFactor = (std::min)(1.0f + 0.08f * static_cast<float>(a_score.cover), 1.3f);
			a_score.fishFactor = a_score.fishSigns >= 3 ? 1.25f : a_score.fishSigns > 0 ? 1.15f : 1.0f;
			a_score.handPlacedFactor = a_score.handPlaced ? 1.2f : 1.0f;
			const float product = a_score.depthFactor * a_score.shoreFactor * a_score.currentFactor * a_score.waterfallFactor *
			                      a_score.coverFactor * a_score.fishFactor * a_score.handPlacedFactor;
			a_score.quality = std::clamp(product, kQualityMin, kQualityMax);
			a_score.total = a_score.quality * a_score.richness;
		}

		bool Has(const SpotProbe::Ref& a_ref, Feature a_feature)
		{
			return (a_ref.featureMask & (1u << static_cast<std::uint32_t>(a_feature))) != 0;
		}

		// The base name of a live fish: "Salmon (000AD0CC)" -> "Salmon". Spawners have no name.
		std::string FishName(const SpotProbe::Ref& a_ref)
		{
			if (a_ref.type != "ACTI"sv || a_ref.name.empty()) {
				return {};
			}
			const auto cut = a_ref.name.find(" (");
			auto       name = a_ref.name.substr(0, cut);
			// A bare form ID means no name.
			if (name.size() == 8 && std::ranges::all_of(name, [](char c) { return std::isxdigit(static_cast<unsigned char>(c)); })) {
				return {};
			}
			return name;
		}

		Score Compute(const SpotProbe::Result& a_probe, RE::FormID a_space, const Key& a_key, std::string_view a_anchor)
		{
			Score score;
			score.measured = true;
			score.place = a_probe.location.empty() ? (a_probe.interior ? a_probe.cell : a_probe.worldspace) : a_probe.location;
			score.where = std::format("{}{} square ({}, {}) at ({:.0f}, {:.0f}, {:.0f}), {}",
				a_probe.interior ? a_probe.cell : (a_probe.worldspace.empty() ? a_probe.cell : a_probe.worldspace),
				a_probe.location.empty() ? ""s : std::format(", {}", a_probe.location),
				a_key.x, a_key.y, a_probe.point.x, a_probe.point.y, a_probe.point.z, a_anchor);

			// Depth: the ray, else the nearest ring, else how deep the water plants grow.
			if (a_probe.pickHit) {
				score.depthKnown = true;
				score.depth = (std::max)(a_probe.depthPick, 0.0f);
				score.depthSource = "ray";
			} else {
				std::vector<float> closest;
				for (const auto& sample : a_probe.samples) {
					if (sample.radius <= 256.0f && sample.hit && sample.depth > 0.0f) {
						closest.push_back(sample.depth);
					}
				}
				if (!closest.empty()) {
					std::ranges::sort(closest);
					score.depthKnown = true;
					score.depth = closest[closest.size() / 2];
					score.depthSource = "rings";
				} else {
					float deepest = 0.0f;
					for (const auto& ref : a_probe.refs) {
						if (ref.distance <= kPlantDepthRadius && Has(ref, Feature::Plants) && ref.height < deepest) {
							deepest = ref.height;
						}
					}
					if (deepest < 0.0f) {
						score.depthKnown = true;
						score.depth = -deepest;
						score.depthSource = "plants";
					}
				}
			}

			// Shore: how much of the ground within 512 is dry. A miss (a hole, the void outside
			// a cave, a ray starting inside rock) counts for neither.
			std::uint32_t hits = 0;
			std::uint32_t dry = 0;
			for (const auto& sample : a_probe.samples) {
				if (sample.radius <= 512.0f && sample.hit) {
					++hits;
					dry += sample.depth <= 0.0f ? 1 : 0;
				}
			}
			score.shore = hits > 0 ? static_cast<float>(dry) / static_cast<float>(hits) : 0.0f;

			std::unordered_set<std::string> seen;
			for (const auto& ref : a_probe.refs) {
				if (Has(ref, Feature::Waterfall)) {
					if (ref.distance <= kWaterfallRadius && (score.waterfall == 0.0f || ref.distance < score.waterfall)) {
						score.waterfall = (std::max)(ref.distance, 1.0f);
					}
				} else if (Has(ref, Feature::FlowingWater) && ref.distance <= kCurrentRadius) {
					++score.current;
				}
				if (ref.inWater && ref.distance <= kCoverRadius &&
					(Has(ref, Feature::Rock) || Has(ref, Feature::Wood) || Has(ref, Feature::Structure) || Has(ref, Feature::Plants))) {
					++score.cover;
				}
				if (Has(ref, Feature::Fish) && ref.distance <= kFishRadius) {
					++score.fishSigns;
				}
				if (Has(ref, Feature::Fish)) {
					if (auto name = FishName(ref); !name.empty() && seen.insert(name).second) {
						score.fishSeen.push_back(std::move(name));
					}
				}
			}

			score.richness = Richness(a_space, a_probe.point.x, a_probe.point.y);
			return score;
		}

		bool IsHandPlaced(RE::TESObjectREFR* a_spot)
		{
			const auto file = a_spot->GetFile(0);
			if (!file || _stricmp(file->GetFilename().data(), "ccBGSSSE001-Fish.esm") != 0) {
				return false;
			}
			// Fish Anywhere also moves the ESM's own supplies to wherever the player fishes: only
			// one still standing where the ESM placed it is a hand-placed spot.
			RE::NiPoint3 editorPosition;
			RE::NiPoint3 editorRotation;
			RE::TESForm* editorSpace = nullptr;
			if (!a_spot->GetEditorLocation(editorPosition, editorRotation, editorSpace, nullptr)) {
				return false;
			}
			return editorPosition.GetDistance(a_spot->GetPosition()) < 200.0f;
		}

		// Main thread.
		void Measure(RE::ObjectRefHandle a_handle)
		{
			const auto spot = a_handle.get();
			const auto release = [&]() {
				if (spot) {
					std::scoped_lock guard{ lock };
					queued.erase(spot->GetFormID());
				}
			};
			if (!spot || !spot->GetParentCell()) {
				release();
				return;
			}

			const auto marker = spot->GetLinkedRef(nullptr);
			const auto origin = marker ? marker : spot.get();
			const auto from = origin->GetPosition();
			const auto heading = origin->GetAngleZ();
			const auto cell = origin->GetParentCell();
			const auto worldspace = cell->IsInteriorCell() ? nullptr : cell->GetRuntimeData().worldSpace;
			const auto space = worldspace ? worldspace->GetFormID() : cell->GetFormID();

			// Where the line lands: fixed distances ahead of the marker.
			struct Candidate
			{
				RE::NiPoint3 point;
				std::string  anchor;
			};
			std::vector<Candidate> candidates;
			for (const float distance : kCastDistances) {
				candidates.push_back({ { from.x + std::sin(heading) * distance, from.y + std::cos(heading) * distance, from.z },
					std::format("{:.0f} ahead of the marker", distance) });
			}

			Score score;
			bool  found = false;
			for (std::size_t i = 0; i < candidates.size(); ++i) {
				const auto& point = candidates[i].point;
				const Key key{ space, static_cast<std::int32_t>(std::floor(point.x / kSquare)),
					static_cast<std::int32_t>(std::floor(point.y / kSquare)) };
				{
					std::scoped_lock guard{ lock };
					if (const auto it = squares.find(key); it != squares.end()) {
						score = it->second;
						found = true;
						break;
					}
				}
				const auto probe = SpotProbe::MeasureAt(origin, point, heading);
				if (!probe.error.empty()) {
					break;
				}
				const bool dry = probe.pickHit ? probe.depthPick <= 0.0f : (probe.land && probe.depthLand <= 0.0f);
				if (dry && i + 1 < candidates.size()) {
					continue;
				}
				score = Compute(probe, space, key, candidates[i].anchor);
				{
					std::scoped_lock guard{ lock };
					squares[key] = score;
				}
				found = true;
				break;
			}
			if (!found) {
				release();
				return;
			}

			score.handPlaced = IsHandPlaced(spot.get());
			Finish(score);
			{
				std::scoped_lock guard{ lock };
				spots[spot->GetFormID()] = { spot->GetPosition(), score };
				latest = { spot->GetFormID(), score };
			}
			release();

			if (Settings::Get().logCasts) {
				logs::info("Spot {:08X} measured:", spot->GetFormID());
				for (const auto& line : Describe(score)) {
					logs::info("  {}", line);
				}
			}
		}
	}

	void Prepare(RE::TESObjectREFR* a_spot)
	{
		if (!a_spot) {
			return;
		}
		{
			std::scoped_lock guard{ lock };
			const auto it = spots.find(a_spot->GetFormID());
			if (it != spots.end() && SameSpot(it->second.position, a_spot->GetPosition())) {
				return;
			}
			if (!queued.insert(a_spot->GetFormID()).second) {
				return;
			}
		}
		const auto tasks = SKSE::GetTaskInterface();
		if (!tasks) {
			std::scoped_lock guard{ lock };
			queued.erase(a_spot->GetFormID());
			return;
		}
		tasks->AddTask([handle = a_spot->CreateRefHandle()]() { Measure(handle); });
	}

	Score ForCast(RE::TESObjectREFR* a_spot)
	{
		if (!a_spot) {
			return {};
		}
		{
			std::scoped_lock guard{ lock };
			const auto it = spots.find(a_spot->GetFormID());
			if (it != spots.end() && SameSpot(it->second.position, a_spot->GetPosition())) {
				latest = { a_spot->GetFormID(), it->second.score };
				return it->second.score;
			}
		}
		Prepare(a_spot);
		return {};
	}

	namespace
	{
		// Main thread. Logs the 3D nodes that reach farthest from the player.
		void SampleLine(int a_seconds)
		{
			const auto player = RE::PlayerCharacter::GetSingleton();
			const auto root = player ? player->Get3D(false) : nullptr;
			if (!root) {
				return;
			}
			const auto  from = player->GetPosition();
			const float heading = player->GetAngleZ();
			struct Node
			{
				std::string  name;
				RE::NiPoint3 at;
				float        distance;
				float        ahead;
			};
			std::vector<Node> nodes;
			RE::BSVisit::TraverseScenegraphObjects(root, [&](RE::NiAVObject* a_object) {
				const auto  at = a_object->world.translate;
				const float dx = at.x - from.x;
				const float dy = at.y - from.y;
				const float distance = std::hypot(dx, dy);
				if (distance > 100.0f) {
					nodes.push_back({ a_object->name.empty() ? "(unnamed)"s : std::string{ a_object->name.c_str() }, at, distance,
						dx * std::sin(heading) + dy * std::cos(heading) });
				}
				return RE::BSVisit::BSVisitControl::kContinue;
			});
			std::ranges::sort(nodes, std::ranges::greater{}, &Node::distance);
			if (nodes.empty()) {
				logs::info("Line trace +{} s: nothing in the player's 3D reaches past 100 units", a_seconds);
				return;
			}
			logs::info("Line trace +{} s: player at ({:.0f}, {:.0f}, {:.0f}), farthest parts:", a_seconds, from.x, from.y, from.z);
			for (std::size_t i = 0; i < (std::min)(nodes.size(), std::size_t{ 6 }); ++i) {
				const auto& node = nodes[i];
				logs::info("    {:4.0f} away, {:4.0f} ahead, z {:+5.0f}: {} at ({:.0f}, {:.0f})", node.distance, node.ahead,
					node.at.z - from.z, node.name, node.at.x, node.at.y);
			}
		}
	}

	void TraceLine()
	{
		std::thread([]() {
			int elapsed = 0;
			for (const int at : { 3, 6, 10 }) {
				std::this_thread::sleep_for(std::chrono::seconds(at - elapsed));
				elapsed = at;
				if (const auto tasks = SKSE::GetTaskInterface()) {
					tasks->AddTask([at]() { SampleLine(at); });
				}
			}
		}).detach();
	}

	Current Latest()
	{
		std::scoped_lock guard{ lock };
		return latest;
	}

	std::string_view Rating(float a_total)
	{
		if (a_total < 0.5f) {
			return "poor"sv;
		}
		if (a_total < 0.8f) {
			return "below average"sv;
		}
		if (a_total < 1.25f) {
			return "average"sv;
		}
		if (a_total < 1.7f) {
			return "good"sv;
		}
		return "excellent"sv;
	}

	std::vector<std::string> Describe(const Score& a_score)
	{
		std::vector<std::string> lines;
		if (!a_score.measured) {
			lines.push_back("spot not measured yet: counted as average (x1.00)");
			return lines;
		}
		lines.push_back(a_score.where);
		lines.push_back(std::format("depth {} x{:.2f}; shore {:.0f}% x{:.2f}; current {} x{:.2f}; waterfall {} x{:.2f}",
			a_score.depthKnown ? std::format("{:.0f} ({})", a_score.depth, a_score.depthSource) : "unknown"s, a_score.depthFactor,
			100.0f * a_score.shore, a_score.shoreFactor, a_score.current, a_score.currentFactor,
			a_score.waterfall > 0.0f ? std::format("{:.0f}", a_score.waterfall) : "none"s, a_score.waterfallFactor));
		lines.push_back(std::format("cover {} x{:.2f}; fish signs {} x{:.2f}; hand-placed {} x{:.2f}", a_score.cover, a_score.coverFactor,
			a_score.fishSigns, a_score.fishFactor, a_score.handPlaced ? "yes" : "no", a_score.handPlacedFactor));
		std::string fish;
		for (const auto& name : a_score.fishSeen) {
			fish += fish.empty() ? name : ", " + name;
		}
		lines.push_back(std::format("quality x{:.2f} x richness x{:.2f} = spot x{:.2f}{}", a_score.quality, a_score.richness, a_score.total,
			fish.empty() ? ""s : "; fish seen: " + fish));
		return lines;
	}
}
