#include "Weather.h"

#include "Settings.h"

#include <array>
#include <chrono>
#include <cmath>
#include <mutex>
#include <thread>

namespace Weather
{
	namespace
	{
		// Biome values (Cast::Biome).
		constexpr std::int32_t kStream = 0;
		constexpr std::int32_t kLake = 1;
		constexpr std::int32_t kCave = 3;

		// ---- pressure trend: factor, held this many game hours, back to 1.0 at the end ----
		struct Trend
		{
			float factor;
			float hold;
			float end;
		};
		constexpr Trend kFrontComing{ 1.8f, 3.0f, 6.0f };     // pleasant or cloudy -> rain or snow
		constexpr Trend kClouding{ 1.3f, 3.0f, 6.0f };        // pleasant -> cloudy
		constexpr Trend kClearing{ 0.6f, 12.0f, 18.0f };      // rain or snow -> pleasant
		constexpr Trend kBreakingUp{ 0.85f, 6.0f, 12.0f };    // rain or snow -> cloudy

		// ---- sky ----
		constexpr float kBrightSun = 0.8f;     // pleasant, sun well up
		constexpr float kOvercast = 1.2f;
		constexpr float kLightRainStream = 1.4f;
		constexpr float kLightRainLake = 1.2f;
		constexpr float kLightRainOther = 1.1f;
		constexpr float kHeavyRain = 1.0f;
		constexpr float kThunderstorm = 0.4f;
		constexpr float kSnow = 0.9f;
		constexpr float kSnowstorm = 0.5f;
		// Wind speed (0-1, the record's byte / 255) from which rain or snow counts as heavy.
		// Vanilla and NAT: clear 0.04, cloudy 0.10, rain 0.29, storms 0.59.
		constexpr float kHeavyWind = 0.4f;

		// ---- weather clamp, cave share ----
		constexpr float kWeatherMin = 0.3f;
		constexpr float kWeatherMax = 2.0f;
		constexpr float kCaveShare = 0.5f;  // of the pressure trend and the moon

		// ---- moon, by RE::Moon::Phase ----
		constexpr std::array kMoonFactors{ 1.2f, 1.0f, 0.85f, 1.0f, 1.2f, 1.0f, 0.85f, 1.0f };
		constexpr std::array kMoonNames{ "full"sv, "waning gibbous"sv, "waning quarter"sv, "waning crescent"sv, "new"sv,
			"waxing crescent"sv, "waxing quarter"sv, "waxing gibbous"sv };

		constexpr std::uint32_t kVersion = 1;
		constexpr auto          kSampleEvery = std::chrono::seconds{ 2 };

		// The weather history: the class now, the class before it and when it changed.
		struct History
		{
			RE::FormID weather{ 0 };
			Kind       current{ Kind::Unknown };
			Kind       before{ Kind::Unknown };
			float      changed{ -1.0f };  // game hours passed at the change, -1 unknown
		};

		std::mutex lock;
		History    history;

		float HoursPassed()
		{
			const auto calendar = RE::Calendar::GetSingleton();
			return calendar ? calendar->GetDaysPassed() * 24.0f : 0.0f;
		}

		bool Wet(Kind a_kind)
		{
			return a_kind == Kind::Rainy || a_kind == Kind::Snow;
		}

		// Snow and rain win over the cloud flags: precipitation matters most to fish.
		Kind KindOf(const RE::TESWeather* a_weather)
		{
			if (!a_weather) {
				return Kind::Unknown;
			}
			using Flag = RE::TESWeather::WeatherDataFlag;
			const auto flags = a_weather->data.flags;
			if (flags.any(Flag::kSnow)) {
				return Kind::Snow;
			}
			if (flags.any(Flag::kRainy)) {
				return Kind::Rainy;
			}
			if (flags.any(Flag::kCloudy)) {
				return Kind::Cloudy;
			}
			if (flags.any(Flag::kPleasant)) {
				return Kind::Pleasant;
			}
			return Kind::Unknown;
		}

		float WindOf(const RE::TESWeather* a_weather)
		{
			return a_weather ? static_cast<float>(a_weather->data.windSpeed) / 255.0f : 0.0f;
		}

		// Thunder: the weather plays thunder sounds (vanilla storms, NAT's thundersnow).
		bool HasThunder(RE::TESWeather* a_weather)
		{
			if (!a_weather) {
				return false;
			}
			for (const auto* sound : a_weather->sounds) {
				if (sound && sound->type == RE::TESWeather::SoundType::kThunder) {
					return true;
				}
			}
			return false;
		}

		// A weather record that is really one (guards against a misread Sky).
		RE::TESWeather* Valid(RE::TESWeather* a_weather)
		{
			return a_weather && a_weather->GetFormType() == RE::FormType::Weather ? a_weather : nullptr;
		}

		float Fade(const Trend& a_trend, float a_hours)
		{
			if (a_hours <= a_trend.hold) {
				return a_trend.factor;
			}
			if (a_hours >= a_trend.end) {
				return 1.0f;
			}
			const float t = (a_hours - a_trend.hold) / (a_trend.end - a_trend.hold);
			return std::lerp(a_trend.factor, 1.0f, t);
		}

		void Pressure(Reading& a_reading)
		{
			if (a_reading.hoursSince < 0.0f || a_reading.before == Kind::Unknown || a_reading.kind == Kind::Unknown) {
				a_reading.pressureWhy = "no change seen yet";
				return;
			}
			const auto before = a_reading.before;
			const auto now = a_reading.kind;
			const Trend* trend = nullptr;
			if (!Wet(before) && Wet(now)) {
				trend = &kFrontComing;
				a_reading.pressureWhy = "front coming in";
			} else if (before == Kind::Pleasant && now == Kind::Cloudy) {
				trend = &kClouding;
				a_reading.pressureWhy = "clouding over";
			} else if (Wet(before) && now == Kind::Pleasant) {
				trend = &kClearing;
				a_reading.pressureWhy = std::format("clearing after {}", before == Kind::Snow ? "snow" : "rain");
			} else if (Wet(before) && now == Kind::Cloudy) {
				trend = &kBreakingUp;
				a_reading.pressureWhy = std::format("breaking up after {}", before == Kind::Snow ? "snow" : "rain");
			}
			if (!trend) {
				a_reading.pressureWhy = "steady";
				return;
			}
			a_reading.pressure = Fade(*trend, a_reading.hoursSince);
			if (a_reading.pressure == 1.0f) {
				a_reading.pressureWhy = "settled";
			}
		}

		// 0 at night and in the low sun of morning and evening, 1 with the sun well up.
		float Brightness(float a_hour)
		{
			const auto sky = RE::Sky::GetSingleton();
			float      up = sky ? sky->GetSunriseEnd() : 7.0f;
			float      down = sky ? sky->GetSunsetBegin() : 18.0f;
			if (!(up > 0.0f && up < 12.0f) || !(down > 12.0f && down < 24.0f)) {
				up = 7.0f;
				down = 18.0f;
			}
			const float morning = std::clamp(a_hour - (up + 1.0f), 0.0f, 1.0f);
			const float evening = std::clamp((down - 1.0f) - a_hour, 0.0f, 1.0f);
			return (std::min)(morning, evening);
		}

		struct SkyPart
		{
			float            factor{ 1.0f };
			std::string_view why;
		};

		SkyPart SkyOf(RE::TESWeather* a_weather, std::int32_t a_biome, float a_hour)
		{
			const auto  kind = KindOf(a_weather);
			const float wind = WindOf(a_weather);
			const bool  thunder = HasThunder(a_weather);
			switch (kind) {
			case Kind::Pleasant:
				{
					const float bright = Brightness(a_hour);
					return { std::lerp(1.0f, kBrightSun, bright), bright > 0.5f ? "bright sun"sv : "clear"sv };
				}
			case Kind::Cloudy:
				return { kOvercast, "overcast"sv };
			case Kind::Rainy:
				if (thunder) {
					return { kThunderstorm, "thunderstorm"sv };
				}
				if (wind >= kHeavyWind) {
					return { kHeavyRain, "heavy rain"sv };
				}
				return { a_biome == kStream ? kLightRainStream : a_biome == kLake ? kLightRainLake : kLightRainOther, "light rain"sv };
			case Kind::Snow:
				if (thunder || wind >= kHeavyWind) {
					return { kSnowstorm, "snowstorm"sv };
				}
				return { kSnow, "snow"sv };
			default:
				return { 1.0f, "unclassified weather"sv };
			}
		}

		// Lakes: calm 1.0, a breeze 1.2, a gale 0.7.
		float WindFactor(float a_wind)
		{
			if (a_wind <= 0.08f) {
				return 1.0f;
			}
			if (a_wind <= 0.15f) {
				return std::lerp(1.0f, 1.2f, (a_wind - 0.08f) / 0.07f);
			}
			if (a_wind <= 0.4f) {
				return 1.2f;
			}
			if (a_wind <= 0.55f) {
				return std::lerp(1.2f, 0.7f, (a_wind - 0.4f) / 0.15f);
			}
			return 0.7f;
		}

		std::string_view WindWords(float a_wind)
		{
			if (a_wind <= 0.08f) {
				return "calm"sv;
			}
			if (a_wind <= 0.4f) {
				return "breeze"sv;
			}
			if (a_wind <= 0.55f) {
				return "strong wind"sv;
			}
			return "gale"sv;
		}

		std::int32_t MoonPhase()
		{
			const auto sky = RE::Sky::GetSingleton();
			const auto calendar = RE::Calendar::GetSingleton();
			if (!sky || !calendar) {
				return -1;
			}
			std::uint32_t length = 3;
			if (const auto climate = sky->currentClimate) {
				if (!climate->timing.IncludesMasser() && !climate->timing.IncludesSecunda()) {
					return -1;
				}
				if (const auto days = climate->timing.GetPhaseLength(); days > 0) {
					length = days;
				}
			}
			const auto cycle = static_cast<std::int64_t>(std::floor(calendar->GetDaysPassed() / static_cast<float>(length)));
			return static_cast<std::int32_t>(cycle % 8);
		}

		// Main thread. Records a change of weather class.
		void Sample()
		{
			const auto sky = RE::Sky::GetSingleton();
			if (!sky || sky->mode.get() != RE::Sky::Mode::kFull) {
				return;  // inside, or no sky yet: nothing to see
			}
			const auto weather = Valid(sky->currentWeather);
			if (!weather) {
				return;
			}
			const auto id = weather->GetFormID();
			const auto kind = KindOf(weather);
			const float now = HoursPassed();

			Kind before = Kind::Unknown;
			{
				std::scoped_lock guard{ lock };
				if (history.weather == id) {
					return;
				}
				history.weather = id;
				if (kind == history.current) {
					return;
				}
				before = history.current;
				if (before != Kind::Unknown) {
					history.before = before;
					history.changed = now;
				}
				history.current = kind;
			}
			if (Settings::Get().logCasts) {
				if (before == Kind::Unknown) {
					logs::info("Weather: {} ({:08X}), start not known", KindName(kind), id);
				} else {
					logs::info("Weather: {} -> {} ({:08X})", KindName(before), KindName(kind), id);
				}
			}
		}
	}

	std::string_view KindName(Kind a_kind)
	{
		switch (a_kind) {
		case Kind::Pleasant:
			return "pleasant"sv;
		case Kind::Cloudy:
			return "cloudy"sv;
		case Kind::Rainy:
			return "rainy"sv;
		case Kind::Snow:
			return "snow"sv;
		default:
			return "unknown"sv;
		}
	}

	Reading ForCast(std::int32_t a_biome)
	{
		Sample();

		Reading reading;
		reading.cave = a_biome == kCave;
		const auto sky = RE::Sky::GetSingleton();
		const auto calendar = RE::Calendar::GetSingleton();
		// Outside only: under a roof the sky may still hold the weather outdoors.
		const auto current = sky && sky->mode.get() == RE::Sky::Mode::kFull ? Valid(sky->currentWeather) : nullptr;
		const float hour = calendar ? calendar->GetHour() : 12.0f;

		{
			std::scoped_lock guard{ lock };
			reading.before = history.before;
			reading.hoursSince = history.changed >= 0.0f ? (std::max)(HoursPassed() - history.changed, 0.0f) : -1.0f;
			if (!current) {
				// Inside: the last weather seen outside stands in for the trend.
				reading.kind = history.current;
				reading.record = history.weather;
			}
		}

		if (current) {
			reading.known = true;
			reading.record = current->GetFormID();
			reading.kind = KindOf(current);
			reading.thunder = HasThunder(current);
			const auto last = Valid(sky->lastWeather);
			reading.blend = last ? std::clamp(sky->currentWeatherPct, 0.0f, 1.0f) : 1.0f;
			reading.wind = last ? std::lerp(WindOf(last), WindOf(current), reading.blend) : WindOf(current);

			if (!reading.cave) {
				const auto now = SkyOf(current, a_biome, hour);
				reading.sky = now.factor;
				reading.skyWhy = now.why;
				if (last && reading.blend < 1.0f) {
					const auto was = SkyOf(last, a_biome, hour);
					reading.sky = std::lerp(was.factor, now.factor, reading.blend);
					reading.skyWhy = std::format("{} turning to {}", was.why, now.why);
				}
				if (a_biome == kLake) {
					reading.windFactor = WindFactor(reading.wind);
					reading.windWhy = std::format("{} on the lake", WindWords(reading.wind));
				} else {
					reading.windWhy = "no effect here";
				}
			}
		} else {
			reading.known = reading.kind != Kind::Unknown;
		}
		if (reading.cave) {
			reading.skyWhy = "no sky in a cave";
			reading.windWhy = "no wind in a cave";
		}

		Pressure(reading);
		if (reading.cave) {
			reading.pressure = 1.0f + (reading.pressure - 1.0f) * kCaveShare;
		}
		reading.moonPhase = MoonPhase();
		if (sky) {
			reading.sunUp = sky->GetSunriseEnd();
			reading.sunDown = sky->GetSunsetBegin();
		}
		if (reading.moonPhase >= 0) {
			reading.moon = kMoonFactors[reading.moonPhase];
			if (reading.cave) {
				reading.moon = 1.0f + (reading.moon - 1.0f) * kCaveShare;
			}
		}

		const float w = reading.pressure * reading.sky * reading.windFactor;
		reading.weather = std::clamp(w, kWeatherMin, kWeatherMax);
		reading.total = reading.weather * reading.moon;
		return reading;
	}

	std::vector<std::string> Describe(const Reading& a_reading)
	{
		std::vector<std::string> lines;
		if (!a_reading.known) {
			lines.push_back("weather not known yet: counted as neutral (x1.00)");
			return lines;
		}
		std::string since = "start not seen";
		if (a_reading.hoursSince >= 0.0f && a_reading.before != Kind::Unknown) {
			since = std::format("was {} until {:.1f} h ago", KindName(a_reading.before), a_reading.hoursSince);
		}
		lines.push_back(std::format("{} {:08X}{}, wind {:.2f}{}; {}", KindName(a_reading.kind), a_reading.record,
			a_reading.blend < 1.0f ? std::format(" ({:.0f}% in)", 100.0f * a_reading.blend) : ""s, a_reading.wind,
			a_reading.thunder ? ", thunder" : "", since));
		lines.back() += std::format("; sun up {:.2f}, down {:.2f}", a_reading.sunUp, a_reading.sunDown);
		lines.push_back(std::format("pressure x{:.2f} ({}); sky x{:.2f} ({}); wind x{:.2f} ({}) = weather x{:.2f}", a_reading.pressure,
			a_reading.pressureWhy, a_reading.sky, a_reading.skyWhy, a_reading.windFactor, a_reading.windWhy, a_reading.weather));
		lines.push_back(std::format("moon {} x{:.2f} -> weather and moon x{:.2f}",
			a_reading.moonPhase >= 0 ? kMoonNames[a_reading.moonPhase] : "not in this sky"sv, a_reading.moon, a_reading.total));
		return lines;
	}

	Cause WeakestPart(const Reading& a_reading)
	{
		Cause cause;
		if (!a_reading.known) {
			return cause;
		}
		const auto consider = [&](float a_factor, std::string a_text) {
			if (a_factor < cause.factor) {
				cause = { a_factor, std::move(a_text) };
			}
		};
		if (a_reading.pressure < 1.0f) {
			consider(a_reading.pressure, a_reading.cave ? "The fish seem unsettled by the change in the weather." :
				                                          "The fish went quiet when the weather cleared.");
		}
		if (a_reading.sky < 1.0f) {
			std::string text = "The fish seem shy under the bright sun.";
			if (a_reading.thunder) {
				text = "The fish have gone deep to wait out the storm.";
			} else if (a_reading.kind == Kind::Snow) {
				text = "The fish are sluggish in this snow.";
			}
			consider(a_reading.sky, std::move(text));
		}
		if (a_reading.windFactor < 1.0f) {
			consider(a_reading.windFactor, "The wind is churning the water too much.");
		}
		if (a_reading.moon < 1.0f) {
			consider(a_reading.moon, "The fish seem listless under this moon.");
		}
		return cause;
	}

	void Start()
	{
		static std::once_flag started;
		std::call_once(started, [] {
			std::thread([] {
				for (;;) {
					std::this_thread::sleep_for(kSampleEvery);
					if (const auto tasks = SKSE::GetTaskInterface()) {
						tasks->AddTask(Sample);
					}
				}
			}).detach();
		});
	}

	void Save(SKSE::SerializationInterface* a_intfc)
	{
		History saved;
		{
			std::scoped_lock guard{ lock };
			saved = history;
		}
		if (!a_intfc->OpenRecord(kRecord, kVersion)) {
			logs::error("Co-save: could not open the weather record");
			return;
		}
		a_intfc->WriteRecordData(saved.weather);
		a_intfc->WriteRecordData(static_cast<std::int8_t>(saved.current));
		a_intfc->WriteRecordData(static_cast<std::int8_t>(saved.before));
		a_intfc->WriteRecordData(saved.changed);
	}

	void Load(SKSE::SerializationInterface* a_intfc, std::uint32_t a_version)
	{
		if (a_version != kVersion) {
			logs::warn("Co-save: weather record version {} unknown, skipped", a_version);
			return;
		}
		History     loaded;
		std::int8_t current = -1;
		std::int8_t before = -1;
		if (a_intfc->ReadRecordData(loaded.weather) != sizeof(loaded.weather) || a_intfc->ReadRecordData(current) != sizeof(current) ||
			a_intfc->ReadRecordData(before) != sizeof(before) || a_intfc->ReadRecordData(loaded.changed) != sizeof(loaded.changed)) {
			logs::warn("Co-save: weather record cut short, skipped");
			return;
		}
		RE::FormID resolved = 0;
		loaded.weather = a_intfc->ResolveFormID(loaded.weather, resolved) ? resolved : 0;
		const auto toKind = [](std::int8_t a_value) {
			return a_value >= 0 && a_value <= 3 ? static_cast<Kind>(a_value) : Kind::Unknown;
		};
		loaded.current = toKind(current);
		loaded.before = toKind(before);
		{
			std::scoped_lock guard{ lock };
			history = loaded;
		}
		logs::info("Co-save: loaded weather history ({}, was {}, changed at hour {:.1f})", KindName(loaded.current),
			KindName(loaded.before), loaded.changed);
	}

	void Revert()
	{
		std::scoped_lock guard{ lock };
		history = {};
	}
}
