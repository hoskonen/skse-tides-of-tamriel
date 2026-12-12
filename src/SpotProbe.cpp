#include "SpotProbe.h"

#include <atomic>
#include <cmath>
#include <mutex>
#include <numbers>

namespace SpotProbe
{
	namespace
	{
		std::mutex        lock;
		Result            latest;
		std::uint32_t     counter = 0;
		std::atomic<bool> pending{ false };

		constexpr std::array kRingRadii{ 256.0f, 512.0f, 1024.0f, 2048.0f };
		constexpr int        kRingDirections = 8;
		constexpr float      kRefRadius = 1500.0f;

		// Model path keywords per feature (lower case). A first guess: the probe shows the
		// model paths, so this list is refined from what we see in game.
		// A flat table: MSVC leaves a constexpr array of initializer_lists with null storage.
		struct Keyword
		{
			std::string_view text;
			Feature          feature;
			std::string_view unless{};  // no match when the path also contains this
		};
		constexpr std::array kKeywords{
			Keyword{ "waterfall", Feature::Waterfall },
			Keyword{ "fallstop", Feature::Waterfall },
			Keyword{ "rapids", Feature::FlowingWater },
			Keyword{ "foam", Feature::FlowingWater },
			Keyword{ "splash", Feature::FlowingWater, "drips" },  // ceiling drips are not current
			Keyword{ "fxwater", Feature::FlowingWater },
			Keyword{ "rock", Feature::Rock },
			Keyword{ "boulder", Feature::Rock },
			Keyword{ "cliff", Feature::Rock },
			Keyword{ "\\pillars\\", Feature::Rock },  // cave rock columns
			Keyword{ "log", Feature::Wood },
			Keyword{ "stump", Feature::Wood },
			Keyword{ "driftwood", Feature::Wood },
			Keyword{ "roots", Feature::Wood },  // not "root": Nirnroot
			Keyword{ "fallentree", Feature::Wood },
			Keyword{ "reed", Feature::Plants },
			Keyword{ "lily", Feature::Plants },
			Keyword{ "kelp", Feature::Plants },
			Keyword{ "cattail", Feature::Plants },
			Keyword{ "seaweed", Feature::Plants },
			Keyword{ "nirnroot", Feature::Plants },  // grows at the water's edge
			Keyword{ "dock", Feature::Structure },
			Keyword{ "pier", Feature::Structure },
			Keyword{ "bridge", Feature::Structure },
			Keyword{ "mill", Feature::Structure },
			Keyword{ "boat", Feature::Structure },
			Keyword{ "jetty", Feature::Structure },
			Keyword{ "pillar", Feature::Structure, "\\pillars\\" },
			Keyword{ "fishbucket", Feature::Fish },         // CC harvestable shoals
			Keyword{ "critters\\fish", Feature::Fish },
			Keyword{ "pondfish", Feature::Fish },
			Keyword{ "critterpondmarker", Feature::Fish },  // pond fish spawners
			Keyword{ "fishinggear", Feature::FishingSpot },  // CC fishing supplies
			Keyword{ "fishingeffectmarker", Feature::FishingSpot },
		};

		std::string Lower(std::string_view a_text)
		{
			std::string out{ a_text };
			std::ranges::transform(out, out.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
			return out;
		}

		std::string FormLabel(const RE::TESForm* a_form)
		{
			if (!a_form) {
				return "none";
			}
			std::string_view name = a_form->GetName();
			if (name.empty()) {
				name = a_form->GetFormEditorID();
			}
			return name.empty() ? std::format("{:08X}", a_form->GetFormID()) : std::format("{} ({:08X})", name, a_form->GetFormID());
		}

		std::string WaterLabel(const RE::TESWaterForm* a_water, bool& a_flowmap)
		{
			a_flowmap = a_water && a_water->flags.any(RE::TESWaterForm::Flag::kEnableFlowmap);
			return FormLabel(a_water);
		}

		struct Hit
		{
			bool                     hit{ false };
			float                    z{ 0.0f };
			const RE::hkpCollidable* collidable{ nullptr };
		};

		// Straight-down Havok ray against line-of-sight collision (ground, statics, not water).
		// Unverified on VR (see CLAUDE.md).
		Hit PickDown(float a_x, float a_y, float a_fromZ, float a_toZ, RE::COL_LAYER a_layer = RE::COL_LAYER::kLOS)
		{
			const auto tes = RE::TES::GetSingleton();
			if (!tes) {
				return {};
			}
			const float     scale = RE::bhkWorld::GetWorldScale();
			RE::bhkPickData pick;
			pick.rayInput.from = RE::hkVector4(a_x * scale, a_y * scale, a_fromZ * scale, 0.0f);
			pick.rayInput.to = RE::hkVector4(a_x * scale, a_y * scale, a_toZ * scale, 0.0f);
			if (const auto filter = RE::bhkCollisionFilter::GetSingleton()) {
				pick.rayInput.filterInfo.SetSystemGroup(filter->GetNewSystemGroup());
			}
			pick.rayInput.filterInfo.SetCollisionLayer(a_layer);
			tes->Pick(pick);
			if (!pick.rayOutput.HasHit()) {
				return {};
			}
			return { true, a_fromZ + (a_toZ - a_fromZ) * pick.rayOutput.hitFraction, pick.rayOutput.rootCollidable };
		}

		std::string Describe(const Hit& a_hit)
		{
			if (!a_hit.collidable) {
				return "nothing";
			}
			auto text = std::string{ RE::CollisionLayerToString(a_hit.collidable->GetCollisionLayer()) };
			if (const auto ref = RE::TESHavokUtilities::FindCollidableRef(*a_hit.collidable)) {
				const auto base = ref->GetBaseObject();
				text += std::format(" {:08X} {}", ref->GetFormID(), FormLabel(base));
				if (const auto model = base ? base->As<RE::TESModel>() : nullptr; model && model->GetModel()) {
					text += std::format(" [{}]", model->GetModel());
				}
			}
			return text;
		}

		// Whether an object stands in the water: outdoors the terrain under it is below the
		// surface; in caves (no terrain) its origin is below the surface.
		bool InWater(RE::TESObjectREFR* a_ref, const Result& a_result)
		{
			const auto position = a_ref->GetPosition();
			if (!a_result.interior) {
				float land = 0.0f;
				if (RE::TES::GetSingleton()->GetLandHeight(position, land)) {
					return land < a_result.point.z - 10.0f;
				}
			}
			return position.z < a_result.point.z;
		}

		void ScanRefs(RE::TESObjectREFR* a_origin, Result& a_result)
		{
			a_result.refRadius = kRefRadius;
			a_result.featureNearest.fill(0.0f);
			const auto  tes = RE::TES::GetSingleton();
			const auto  player = RE::PlayerCharacter::GetSingleton();
			const float reach = a_origin->GetPosition().GetDistance(a_result.point) + kRefRadius;
			tes->ForEachReferenceInRange(a_origin, reach, [&](RE::TESObjectREFR* a_ref) {
				if (!a_ref || a_ref->IsDisabled() || a_ref->IsDeleted() || a_ref == player) {
					return RE::BSContainer::ForEachResult::kContinue;
				}
				const float distance = a_ref->GetPosition().GetDistance(a_result.point);
				if (distance > kRefRadius) {
					return RE::BSContainer::ForEachResult::kContinue;
				}
				const auto base = a_ref->GetBaseObject();
				if (!base) {
					return RE::BSContainer::ForEachResult::kContinue;
				}
				++a_result.refsScanned;

				std::string features;
				const auto  add = [&](std::string_view a_name) {
					features += features.empty() ? "" : ", ";
					features += a_name;
				};

				if (const auto water = base->GetWaterType()) {
					++a_result.waterPlanes;
					bool flowmap = false;
					add(std::format("water plane {}{}", WaterLabel(water, flowmap), flowmap ? " (flow map)" : ""));
				}

				const auto  modelForm = base->As<RE::TESModel>();
				const char* modelPath = modelForm ? modelForm->GetModel() : nullptr;
				const auto  model = modelPath ? Lower(modelPath) : std::string{};
				std::array<bool, static_cast<std::size_t>(Feature::kCount)> matched{};
				if (!model.empty()) {
					for (const auto& keyword : kKeywords) {
						if (model.find(keyword.text) != std::string::npos &&
							(keyword.unless.empty() || model.find(keyword.unless) == std::string::npos)) {
							matched[static_cast<std::size_t>(keyword.feature)] = true;
						}
					}
				}
				std::uint32_t mask = 0;
				for (std::size_t i = 0; i < matched.size(); ++i) {
					if (!matched[i]) {
						continue;
					}
					mask |= 1u << i;
					++a_result.featureCounts[i];
					auto& nearest = a_result.featureNearest[i];
					if (nearest == 0.0f || distance < nearest) {
						nearest = (std::max)(distance, 1.0f);
					}
					add(kFeatureNames[i]);
				}

				if (!features.empty()) {
					a_result.refs.push_back({ a_ref->GetFormID(),
						std::string{ RE::FormTypeToString(base->GetFormType()) },
						FormLabel(base),
						modelPath ? modelPath : "",
						distance,
						a_ref->GetPosition().z - a_result.point.z,
						InWater(a_ref, a_result),
						mask,
						std::move(features) });
				}
				return RE::BSContainer::ForEachResult::kContinue;
			});

			// All of them: spot scoring counts features out to 1000 units, and a rocky bank can
			// hold more than a screenful of rocks nearer than that.
			std::ranges::sort(a_result.refs, {}, &Ref::distance);
		}

		Result Measure(float a_distance)
		{
			const auto player = RE::PlayerCharacter::GetSingleton();
			if (!player || !player->GetParentCell()) {
				Result result;
				result.error = "No player cell yet: load a game first.";
				return result;
			}
			const float heading = player->GetAngleZ();
			const auto  position = player->GetPosition();
			const RE::NiPoint3 point{ position.x + std::sin(heading) * a_distance, position.y + std::cos(heading) * a_distance, position.z };
			auto result = MeasureAt(player, point, heading);
			result.distance = a_distance;
			return result;
		}

		void Log(const Result& a_result);
	}

	Result MeasureAt(RE::TESObjectREFR* a_origin, const RE::NiPoint3& a_point, float a_heading, bool a_stopIfDry)
	{
		Result result;
		const auto tes = RE::TES::GetSingleton();
		if (!a_origin || !tes || !a_origin->GetParentCell()) {
			result.error = "No cell yet: load a game first.";
			return result;
		}

		const float heading = a_heading;
		result.player = a_origin->GetPosition();
		result.distance = result.player.GetDistance(a_point);
		result.point = a_point;

		auto cell = tes->GetCell(result.point);
		if (!cell) {
			cell = a_origin->GetParentCell();
		}
		result.interior = cell->IsInteriorCell();
		result.cell = FormLabel(cell);
		if (const auto location = cell->GetLocation()) {
			result.location = FormLabel(location);
		}
		const auto worldspace = cell->GetRuntimeData().worldSpace;
		if (worldspace) {
			result.worldspace = FormLabel(worldspace);
		}

		// Water surface
		result.cellWater = cell->GetWaterHeight(result.point, result.cellWaterHeight);
		result.tesWaterHeight = tes->GetWaterHeight(result.point, cell);
		const RE::TESWaterForm* water = nullptr;
		if (const auto extra = cell->extraList.GetByType<RE::ExtraCellWaterType>()) {
			water = extra->water;
		}
		if (!water && worldspace && !result.interior) {
			water = worldspace->worldWater;
		}
		result.waterForm = WaterLabel(water, result.flowmap);

		// Plausible surface: the cell's, else TES's, else the player's feet.
		float surface = result.player.z;
		if (result.cellWater && result.cellWaterHeight > -1.0e6f && result.cellWaterHeight < 1.0e6f) {
			surface = result.cellWaterHeight;
		} else if (result.tesWaterHeight > -1.0e6f && result.tesWaterHeight < 1.0e6f) {
			surface = result.tesWaterHeight;
		}
		result.point.z = surface;

		// Ground under the point
		result.land = tes->GetLandHeight(result.point, result.landHeight);
		if (result.land) {
			result.depthLand = surface - result.landHeight;
		}
		const auto centre = PickDown(result.point.x, result.point.y, surface + 1.0f, surface - 10000.0f);
		result.pickHit = centre.hit;
		result.pickHeight = centre.z;
		result.pickWhat = Describe(centre);
		if (centre.hit) {
			result.depthPick = surface - centre.z;
		}
		// A miss is not depth 0: Purewater Run has holes in its collision, where every pick
		// layer finds nothing. Scoring falls back to the rings and water plants.
		result.dry = result.pickHit ? result.depthPick <= 0.0f : (result.land && result.depthLand <= 0.0f);
		if (a_stopIfDry && result.dry) {
			result.partial = true;
			return result;
		}

		// Rings: from a little above the surface, so rocks and banks count as dry.
		for (const float radius : kRingRadii) {
			for (int i = 0; i < kRingDirections; ++i) {
				const float angle = 360.0f * static_cast<float>(i) / kRingDirections;
				const float a = heading + angle * std::numbers::pi_v<float> / 180.0f;
				const float x = result.point.x + std::sin(a) * radius;
				const float y = result.point.y + std::cos(a) * radius;
				const auto  hit = PickDown(x, y, surface + 200.0f, surface - 4000.0f);
				result.samples.push_back({ radius, angle, hit.hit, hit.hit ? surface - hit.z : 0.0f });
			}
		}

		ScanRefs(a_origin, result);
		return result;
	}

	namespace
	{
		void Log(const Result& a_result)
		{
			if (!a_result.error.empty()) {
				logs::info("Spot probe #{}: {}", a_result.number, a_result.error);
				return;
			}
			logs::info("Spot probe #{} at ({:.0f}, {:.0f}, {:.0f}), {:.0f} units ahead; cell {}, worldspace {}, location {}{}",
				a_result.number, a_result.point.x, a_result.point.y, a_result.point.z, a_result.distance, a_result.cell,
				a_result.worldspace.empty() ? "-" : a_result.worldspace, a_result.location.empty() ? "-" : a_result.location,
				a_result.interior ? " (interior)" : "");
			logs::info("  water: cell {} {:.1f}, TES {:.1f}, form {}{}", a_result.cellWater ? "yes" : "no", a_result.cellWaterHeight,
				a_result.tesWaterHeight, a_result.waterForm, a_result.flowmap ? " (flow map)" : "");
			logs::info("  ground: land {} -> depth {:.0f}; ray {} -> depth {:.0f}; hit {}",
				a_result.land ? std::format("{:.1f}", a_result.landHeight) : "none"s, a_result.depthLand,
				a_result.pickHit ? std::format("{:.1f}", a_result.pickHeight) : "none"s, a_result.depthPick, a_result.pickWhat);
			for (const float radius : kRingRadii) {
				std::string line;
				for (const auto& sample : a_result.samples) {
					if (sample.radius == radius) {
						line += sample.hit ? std::format(" {:6.0f}", sample.depth) : "      -"s;
					}
				}
				logs::info("  depth ring {:4.0f}:{}", radius, line);
			}
			std::string counts;
			for (std::size_t i = 0; i < kFeatureNames.size(); ++i) {
				if (a_result.featureCounts[i] > 0) {
					counts += std::format(" {} {} (nearest {:.0f})", kFeatureNames[i], a_result.featureCounts[i], a_result.featureNearest[i]);
				}
			}
			logs::info("  {} refs within {:.0f}, {} water planes;{}", a_result.refsScanned, a_result.refRadius, a_result.waterPlanes,
				counts.empty() ? " no features"s : counts);
			for (const auto& ref : a_result.refs) {
				logs::info("    {:5.0f} z{:+5.0f} {} {:08X} {} {} [{}]: {}", ref.distance, ref.height, ref.inWater ? "wet" : "dry",
					ref.formID, ref.type, ref.name, ref.model, ref.features);
			}
		}
	}

	void Request(float a_distance, bool a_log)
	{
		if (pending.exchange(true)) {
			return;
		}
		const auto tasks = SKSE::GetTaskInterface();
		if (!tasks) {
			pending = false;
			return;
		}
		tasks->AddTask([a_distance, a_log]() {
			auto result = Measure(a_distance);
			if (result.refs.size() > kMaxShown) {
				result.refs.resize(kMaxShown);
			}
			{
				std::scoped_lock guard{ lock };
				result.number = ++counter;
				latest = result;
			}
			pending = false;
			if (a_log) {
				Log(result);
			}
		});
	}

	Result Latest()
	{
		std::scoped_lock guard{ lock };
		return latest;
	}

	bool Pending()
	{
		return pending;
	}
}
