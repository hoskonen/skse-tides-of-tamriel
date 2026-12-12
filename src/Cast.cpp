#include "Cast.h"

#include "Settings.h"
#include "Species.h"
#include "Spot.h"
#include "Stock.h"
#include "Weather.h"

#include <cmath>
#include <limits>
#include <mutex>
#include <random>

namespace Cast
{
	namespace
	{
		// Pace: profile weights in one habitat sum to about 1, so an average spot with all
		// factors at 1.0 gives one bite per 30 real seconds. Tuned in the M5 pass.
		constexpr float kFishPerSecond = 1.0f / 30.0f;

		// Junk: about 5% of bites at an average full spot (vanilla: 10%), never changed by stock,
		// spot or weather. That also caps the mean wait at about 10 minutes in the worst conditions.
		// Junk is where the five artifact rings come from (rare junk), and the Dwarven rod's x4
		// keeps it the rod for treasure hunting (about 20% junk).
		constexpr float kJunkShare = 0.05f;
		constexpr float kDwarvenJunk = 4.0f;  // vanilla GetFishCatchThresholdModifier

		// Vanilla small-fish chance 0.5 x 0.4 (Alik'ri) or x 1.6 (Argonian).
		constexpr float kFavouredSize = 1.6f;
		constexpr float kOtherSize = 0.4f;
		// Alik'ri and Argonian rods raise vanilla's rare chance from 3% to 10%.
		constexpr float kSpecialRodRare = 10.0f / 3.0f;

		// The cast animation takes a moment; no bite before this.
		constexpr float kMinWait = 2.0f;


		std::mutex         lock;
		std::mt19937       rng{ std::random_device{}() };
		Result             last;
		Report             lastReport;

		std::string_view BiomeName(Biome a_biome)
		{
			switch (a_biome) {
			case Biome::Stream:
				return "stream"sv;
			case Biome::Lake:
				return "lake"sv;
			case Biome::Arctic:
				return "arctic"sv;
			case Biome::Cave:
				return "cave"sv;
			default:
				return "unknown"sv;
			}
		}

		std::string_view RodName(Rod a_rod)
		{
			switch (a_rod) {
			case Rod::None:
				return "none"sv;
			case Rod::Imperial:
				return "Imperial"sv;
			case Rod::Alikri:
				return "Alik'ri"sv;
			case Rod::Argonian:
				return "Argonian"sv;
			case Rod::Dwarven:
				return "Dwarven"sv;
			default:
				return "other"sv;
			}
		}

		Species::Habitat ToHabitat(Biome a_biome, bool a_raining)
		{
			switch (a_biome) {
			case Biome::Lake:
				return a_raining ? Species::Habitat::LakeRain : Species::Habitat::LakeClear;
			case Biome::Arctic:
				return Species::Habitat::Arctic;
			case Biome::Cave:
				return Species::Habitat::Cave;
			case Biome::Stream:
			default:
				return a_raining ? Species::Habitat::StreamRain : Species::Habitat::StreamClear;
			}
		}

		// Light multiplier at a fractional game hour, interpolated between whole hours.
		float LightAt(const Species::HourCurve& a_curve, float a_hour)
		{
			const auto hour = std::fmod((std::max)(a_hour, 0.0f), 24.0f);
			const auto index = static_cast<std::size_t>(hour) % 24;
			const auto next = (index + 1) % 24;
			const auto t = hour - std::floor(hour);
			return a_curve[index] + (a_curve[next] - a_curve[index]) * t;
		}

		float SizeFactor(Rod a_rod, Species::Size a_size)
		{
			if (a_rod == Rod::Alikri) {
				return a_size == Species::Size::Small ? kFavouredSize : kOtherSize;
			}
			if (a_rod == Rod::Argonian) {
				return a_size == Species::Size::Large ? kFavouredSize : kOtherSize;
			}
			return 1.0f;
		}

		float RareFactor(Rod a_rod, bool a_rare)
		{
			return a_rare && (a_rod == Rod::Alikri || a_rod == Rod::Argonian) ? kSpecialRodRare : 1.0f;
		}

		struct Candidate
		{
			const Species::Profile* profile{ nullptr };  // nullptr = junk
			float                   rate{ 0.0f };
			float                   light{ 1.0f };
			float                   month{ 1.0f };
			float                   rod{ 1.0f };
		};

		// What a long wait says about this cast, in words: the weakest of stock, spot, hidden
		// richness and light. Shown by the fishing script after a minute without a bite.
		std::string Hint(float a_stock, const Spot::Score& a_spot, const Weather::Reading& a_weather, const std::vector<Candidate>& a_candidates)
		{
			float weightSum = 0.0f;
			float lightSum = 0.0f;
			for (const auto& candidate : a_candidates) {
				if (candidate.profile && candidate.rate > 0.0f) {
					weightSum += candidate.rate / candidate.light;
					lightSum += candidate.rate;
				}
			}
			const float light = weightSum > 0.0f ? lightSum / weightSum : 1.0f;

			enum class Cause { None, Stock, Shallow, Spot, Scarce, Light, Weather };
			Cause cause = Cause::None;
			float lowest = 0.85f;  // above this nothing stands out
			const auto consider = [&](Cause a_cause, float a_factor) {
				if (a_factor < lowest) {
					lowest = a_factor;
					cause = a_cause;
				}
			};
			consider(Cause::Stock, a_stock);
			if (a_spot.measured) {
				consider(a_spot.depthFactor < 0.8f ? Cause::Shallow : Cause::Spot, a_spot.quality);
				consider(Cause::Scarce, a_spot.richness);
			}
			consider(Cause::Light, light);
			const auto weather = Weather::WeakestPart(a_weather);
			consider(Cause::Weather, weather.factor);

			switch (cause) {
			case Cause::Stock:
				return "The fish here seem wary. This spot may need a rest.";
			case Cause::Shallow:
				return "The water here seems too shallow for many fish.";
			case Cause::Spot:
				return "This doesn't look like a spot fish favour.";
			case Cause::Scarce:
				return "Fish seem scarce in these waters.";
			case Cause::Light:
				return "The fish don't seem to feed at this hour.";
			case Cause::Weather:
				return weather.text;
			default:
				return "It looks like the fish here are passive today.";
			}
		}
	}

	Result Start(const Input& a_input)
	{
		const auto biome = static_cast<Biome>(a_input.biome);
		const auto rod = static_cast<Rod>(a_input.rod);
		if (a_input.biome < 0 || a_input.biome > 3) {
			logs::warn("Cast: unknown biome {}, using stream", a_input.biome);
		}
		const auto habitat = ToHabitat(biome, a_input.raining);

		const auto* calendar = RE::Calendar::GetSingleton();
		const auto  hour = calendar ? calendar->GetHour() : 12.0f;
		const auto  month = calendar ? (std::min<std::uint32_t>)(calendar->GetMonth(), 11) : 0u;

		// Density D: the area's stock in the co-save (vanilla's population is only logged).
		const auto density = Stock::Get(a_input.spot);
		const auto stock = density.factor;
		const auto spot = Spot::ForCast(a_input.spot);
		const auto weather = Weather::ForCast(a_input.biome);
		const auto settings = Settings::Get();
		const auto waitLimit = settings.waitLimit;

		// Hold this table for the whole cast: a reload from the menu cannot pull it away.
		const auto table = Species::Registry::Get().Snapshot();

		// Every species living here, then junk.
		std::vector<Candidate> candidates;
		float                  fishTotal = 0.0f;
		for (const auto& profile : table->profiles) {
			const auto weight = profile.Weight(habitat);
			if (weight <= 0.0f) {
				continue;
			}
			Candidate candidate;
			candidate.profile = std::addressof(profile);
			candidate.light = LightAt(profile.light, hour);
			candidate.month = profile.months[month];
			candidate.rod = SizeFactor(rod, profile.size) * RareFactor(rod, profile.rare);
			candidate.rate = kFishPerSecond * weight * stock * spot.total * weather.total * candidate.light * candidate.month *
			                 candidate.rod;
			fishTotal += candidate.rate;
			candidates.push_back(candidate);
		}

		Candidate junk;
		junk.rod = rod == Rod::Dwarven ? kDwarvenJunk : 1.0f;
		junk.rate = kFishPerSecond * kJunkShare * junk.rod;
		candidates.push_back(junk);

		const auto total = fishTotal + junk.rate;

		// The report for the debug menu and the log.
		Report report;
		report.spot = a_input.spot ? a_input.spot->GetFormID() : 0;
		report.conditions = std::format("{} {}, hour {:.1f}, month {}, rod {}, stock {:.2f} x drift {:.2f} = x{:.2f} (vanilla population {})",
			BiomeName(biome), a_input.raining ? "rain" : "clear", hour, month, RodName(rod), density.stock, density.drift, stock,
			a_input.population);
		report.total = total;
		report.spotFactor = spot.total;
		report.weatherFactor = weather.total;
		report.weatherLines = Weather::Describe(weather);
		report.hint = Hint(density.stock, spot, weather, candidates);  // a low drift day reads as "passive today"
		report.spotLines = Spot::Describe(spot);
		report.waitLimit = waitLimit;
		for (const auto& candidate : candidates) {
			Report::Entry entry;
			entry.name = candidate.profile ? candidate.profile->name : "junk"s;
			entry.share = candidate.rate / total;
			entry.weight = candidate.profile ? candidate.profile->Weight(habitat) : kJunkShare;
			entry.light = candidate.light;
			entry.month = candidate.month;
			entry.rod = candidate.rod;
			report.entries.push_back(std::move(entry));
		}

		Result result;
		{
			std::scoped_lock guard{ lock };

			std::uniform_real_distribution<float> uniform{ (std::numeric_limits<float>::min)(), 1.0f };
			const auto drawn = -std::log(uniform(rng)) / total;
			const auto wait = (std::max)(drawn, kMinWait);

			const Candidate* chosen = nullptr;
			if (waitLimit > 0.0f && wait > waitLimit) {
				result.bite = false;
			} else {
				result.bite = true;
				result.wait = wait;

				// Which one bites: weighted by rate.
				auto pick = std::uniform_real_distribution<float>{ 0.0f, total }(rng);
				chosen = std::addressof(candidates.back());
				for (const auto& candidate : candidates) {
					if (pick < candidate.rate) {
						chosen = std::addressof(candidate);
						break;
					}
					pick -= candidate.rate;
				}
				result.catchData = chosen->profile ? chosen->profile->catchData : nullptr;
				result.rare = chosen->profile && chosen->profile->rare;
			}
			last = result;

			report.bite = result.bite;
			report.wait = result.wait;
			report.caught = chosen ? (chosen->profile ? chosen->profile->name : "junk"s) : ""s;
			report.number = lastReport.number + 1;
			lastReport = report;
		}

		if (!settings.logCasts) {
			return result;
		}

		// Debug trace: every factor of this cast.
		logs::info("Cast #{} at spot {:08X}: {}", report.number, report.spot, report.conditions);
		for (const auto& line : report.spotLines) {
			logs::info("  {}", line);
		}
		for (const auto& line : report.weatherLines) {
			logs::info("  {}", line);
		}
		logs::info("  total {:.4f}/s (fish {:.4f}, junk {:.4f}): mean wait {:.1f} s, limit {}",
			total, fishTotal, junk.rate, 1.0f / total,
			waitLimit > 0.0f ? std::format("{:.0f} s", waitLimit) : "none"s);
		for (const auto& entry : report.entries) {
			if (entry.name == "junk"sv) {
				logs::info("    {:<20} {:5.1f}%  rod {:.2f}", entry.name, 100.0f * entry.share, entry.rod);
			} else {
				logs::info("    {:<20} {:5.1f}%  weight {:.4f} x light {:.2f} x month {:.2f} x rod {:.2f}",
					entry.name, 100.0f * entry.share, entry.weight, entry.light, entry.month, entry.rod);
			}
		}
		logs::info("  hint after a minute: {}", report.hint);
		if (result.bite) {
			logs::info("  -> bite after {:.1f} s: {}", result.wait, report.caught);
		} else {
			logs::info("  -> no bite within {:.0f} s", waitLimit);
		}

		return result;
	}

	Result LastResult()
	{
		std::scoped_lock guard{ lock };
		return last;
	}

	Report LastReport()
	{
		std::scoped_lock guard{ lock };
		return lastReport;
	}
}