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
		constexpr std::size_t kMaxRefs = 60;

		// Model path keywords per feature (lower case). A first guess: the probe shows the
		// model paths, so this list is refined from what we see in game.
		constexpr std::array<std::initializer_list<std::string_view>, static_cast<std::size_t>(Feature::kCount)> kKeywords{ {
			{ "waterfall" },
			{ "rapids", "foam", "splash", "fxwater", "river" },
			{ "rock", "boulder", "cliff" },
			{ "log", "stump", "driftwood", "root", "fallentree" },
			{ "reed", "lily", "kelp", "cattail", "seaweed" },
			{ "dock", "pier", "bridge", "mill", "boat", "jetty", "pillar" },
			{ "fish", "critter" },
		} };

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
		Hit PickDown(float a_x, float a_y, float a_fromZ, float a_toZ)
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
			pick.rayInput.filterInfo.SetCollisionLayer(RE::COL_LAYER::kLOS);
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

		void ScanRefs(RE::PlayerCharacter* a_player, Result& a_result)
		{
			a_result.refRadius = kRefRadius;
			a_result.featureNearest.fill(0.0f);
			const auto tes = RE::TES::GetSingleton();
			const float reach = a_result.distance + kRefRadius;
			tes->ForEachReferenceInRange(a_player, reach, [&](RE::TESObjectREFR* a_ref) {
				if (!a_ref || a_ref->IsDisabled() || a_ref->IsDeleted() || a_ref == a_player) {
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
				for (std::size_t i = 0; i < kKeywords.size(); ++i) {
					const bool match = !model.empty() && std::ranges::any_of(kKeywords[i], [&](std::string_view a_key) { return model.find(a_key) != std::string::npos; });
					if (!match) {
						continue;
					}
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
						std::move(features) });
				}
				return RE::BSContainer::ForEachResult::kContinue;
			});

			std::ranges::sort(a_result.refs, {}, &Ref::distance);
			if (a_result.refs.size() > kMaxRefs) {
				a_result.refs.resize(kMaxRefs);
			}
		}

		Result Measure(float a_distance)
		{
			Result result;
			const auto player = RE::PlayerCharacter::GetSingleton();
			const auto tes = RE::TES::GetSingleton();
			if (!player || !tes || !player->GetParentCell()) {
				result.error = "No player cell yet: load a game first.";
				return result;
			}

			const float heading = player->GetAngleZ();
			result.player = player->GetPosition();
			result.distance = a_distance;
			result.point = { result.player.x + std::sin(heading) * a_distance,
				result.player.y + std::cos(heading) * a_distance,
				result.player.z };

			auto cell = tes->GetCell(result.point);
			if (!cell) {
				cell = player->GetParentCell();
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

			ScanRefs(player, result);
			return result;
		}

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
				logs::info("    {:5.0f} {:08X} {} {} [{}]: {}", ref.distance, ref.formID, ref.type, ref.name, ref.model, ref.features);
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
