#include "Species.h"

#include <nlohmann/json.hpp>

namespace Species
{
	namespace
	{
		using json = nlohmann::json;

		constexpr auto kDirectory = "Data/SKSE/Plugins/TidesOfTamriel/species"sv;
		constexpr int  kFormatVersion = 1;

		// Named light curves, multiplier per game hour 0-23. Placeholders until the tuning
		// pass; a profile can also give its own 24 numbers.
		constexpr HourCurve kLightAny{
			1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f,
			1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f
		};
		// Feeds most around sunrise and sunset, slow at bright midday.
		constexpr HourCurve kLightDawnDusk{
			0.5f, 0.5f, 0.5f, 0.6f, 0.8f, 1.4f, 1.8f, 1.6f, 1.1f, 0.9f, 0.7f, 0.6f,
			0.6f, 0.6f, 0.7f, 0.8f, 1.0f, 1.3f, 1.7f, 1.8f, 1.4f, 0.9f, 0.6f, 0.5f
		};
		// Feeds in daylight.
		constexpr HourCurve kLightDay{
			0.3f, 0.3f, 0.3f, 0.3f, 0.4f, 0.6f, 0.9f, 1.1f, 1.2f, 1.2f, 1.2f, 1.2f,
			1.2f, 1.2f, 1.2f, 1.2f, 1.1f, 1.0f, 0.9f, 0.7f, 0.5f, 0.4f, 0.3f, 0.3f
		};
		// Feeds at night, peaking 22-03.
		constexpr HourCurve kLightNight{
			1.6f, 1.7f, 1.7f, 1.5f, 1.2f, 0.9f, 0.6f, 0.4f, 0.3f, 0.3f, 0.3f, 0.3f,
			0.3f, 0.3f, 0.3f, 0.3f, 0.4f, 0.5f, 0.7f, 1.0f, 1.3f, 1.5f, 1.6f, 1.6f
		};

		constexpr MonthCurve kMonthsFlat{ 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f };

		constexpr std::array kKnownProfileKeys{ "catchData"sv, "size"sv, "rare"sv, "habitat"sv, "light"sv, "months"sv };

		std::optional<HourCurve> NamedLightCurve(std::string_view a_name)
		{
			if (a_name == "any"sv) {
				return kLightAny;
			}
			if (a_name == "dawnDusk"sv) {
				return kLightDawnDusk;
			}
			if (a_name == "day"sv) {
				return kLightDay;
			}
			if (a_name == "night"sv) {
				return kLightNight;
			}
			return std::nullopt;
		}

		std::string_view Trim(std::string_view a_text)
		{
			const auto first = a_text.find_first_not_of(" \t"sv);
			if (first == std::string_view::npos) {
				return {};
			}
			const auto last = a_text.find_last_not_of(" \t"sv);
			return a_text.substr(first, last - first + 1);
		}

		// "Plugin.esp|0x123" -> the form. The ID is the plugin-local one; a load-order
		// prefix (0x05000872) is masked off, so both spellings work.
		std::expected<RE::TESForm*, std::string> ResolveForm(std::string_view a_ref)
		{
			const auto bar = a_ref.find('|');
			if (bar == std::string_view::npos) {
				return std::unexpected(std::format("\"{}\" is not \"Plugin.esp|0xID\"", a_ref));
			}

			const auto plugin = Trim(a_ref.substr(0, bar));
			auto       idText = Trim(a_ref.substr(bar + 1));
			if (idText.starts_with("0x"sv) || idText.starts_with("0X"sv)) {
				idText.remove_prefix(2);
			}

			RE::FormID id{};
			const auto [end, ec] = std::from_chars(idText.data(), idText.data() + idText.size(), id, 16);
			if (ec != std::errc{} || end != idText.data() + idText.size() || idText.empty()) {
				return std::unexpected(std::format("\"{}\" is not a hex form ID", idText));
			}

			auto* dataHandler = RE::TESDataHandler::GetSingleton();
			const auto* file = dataHandler ? dataHandler->LookupModByName(plugin) : nullptr;
			if (!file || file->compileIndex == 0xFF) {
				return std::unexpected(std::format("plugin \"{}\" is not loaded", plugin));
			}

			id &= file->IsLight() ? 0xFFFu : 0xFFFFFFu;
			auto* form = dataHandler->LookupForm(id, plugin);
			if (!form) {
				return std::unexpected(std::format("no form {:06X} in \"{}\"", id, plugin));
			}
			return form;
		}

		template <std::size_t N>
		std::expected<std::array<float, N>, std::string> ReadCurve(const json& a_value, std::string_view a_what)
		{
			if (!a_value.is_array() || a_value.size() != N) {
				return std::unexpected(std::format("{} must be an array of {} numbers", a_what, N));
			}
			std::array<float, N> curve{};
			for (std::size_t i = 0; i < N; ++i) {
				const auto& entry = a_value[i];
				if (!entry.is_number() || entry.get<double>() < 0.0) {
					return std::unexpected(std::format("{}[{}] must be a number of 0 or more", a_what, i));
				}
				curve[i] = entry.get<float>();
			}
			return curve;
		}

		std::expected<Profile, std::string> ParseProfile(std::string_view a_name, const json& a_value, std::string_view a_file)
		{
			if (!a_value.is_object()) {
				return std::unexpected("must be an object"s);
			}

			for (const auto& item : a_value.items()) {
				const auto& key = item.key();
				if (!key.starts_with('_') && std::ranges::find(kKnownProfileKeys, key) == kKnownProfileKeys.end()) {
					logs::warn("{}: {}: unknown key \"{}\" ignored", a_file, a_name, key);
				}
			}

			Profile profile;
			profile.name = a_name;
			profile.sourceFile = a_file;

			// catchData
			const auto catchData = a_value.find("catchData");
			if (catchData == a_value.end() || !catchData->is_string()) {
				return std::unexpected("catchData must be a string \"Plugin.esp|0xID\""s);
			}
			const auto form = ResolveForm(catchData->get_ref<const std::string&>());
			if (!form) {
				return std::unexpected("catchData: " + form.error());
			}
			profile.catchData = (*form)->As<RE::TESObjectACTI>();
			if (!profile.catchData) {
				return std::unexpected(std::format("catchData {:08X} is not an activator (catch-data records are)", (*form)->GetFormID()));
			}

			// size
			const auto size = a_value.find("size");
			if (size == a_value.end() || !size->is_string()) {
				return std::unexpected("size must be \"small\" or \"large\""s);
			}
			if (const auto& text = size->get_ref<const std::string&>(); text == "small") {
				profile.size = Size::Small;
			} else if (text == "large") {
				profile.size = Size::Large;
			} else {
				return std::unexpected(std::format("size \"{}\" must be \"small\" or \"large\"", text));
			}

			// rare (optional)
			if (const auto rare = a_value.find("rare"); rare != a_value.end()) {
				if (!rare->is_boolean()) {
					return std::unexpected("rare must be true or false"s);
				}
				profile.rare = rare->get<bool>();
			}

			// habitat
			const auto habitat = a_value.find("habitat");
			if (habitat == a_value.end() || !habitat->is_object()) {
				return std::unexpected("habitat must be an object of weights"s);
			}
			for (const auto& [key, weight] : habitat->items()) {
				const auto slot = std::ranges::find(kHabitatKeys, key);
				if (slot == kHabitatKeys.end()) {
					logs::warn("{}: {}: unknown habitat \"{}\" ignored", a_file, a_name, key);
					continue;
				}
				if (!weight.is_number() || weight.get<double>() < 0.0) {
					return std::unexpected(std::format("habitat.{} must be a number of 0 or more", key));
				}
				profile.habitat[static_cast<std::size_t>(slot - kHabitatKeys.begin())] = weight.get<float>();
			}
			if (std::ranges::all_of(profile.habitat, [](float a_weight) { return a_weight <= 0.0f; })) {
				return std::unexpected("habitat has no weight above 0, so it would never bite"s);
			}

			// light (optional): a curve name or 24 numbers
			profile.light = kLightAny;
			if (const auto light = a_value.find("light"); light != a_value.end()) {
				if (light->is_string()) {
					const auto& name = light->get_ref<const std::string&>();
					const auto  curve = NamedLightCurve(name);
					if (!curve) {
						return std::unexpected(std::format("light \"{}\" must be any, dawnDusk, day, night or 24 numbers", name));
					}
					profile.light = *curve;
				} else {
					const auto curve = ReadCurve<24>(*light, "light"sv);
					if (!curve) {
						return std::unexpected(curve.error());
					}
					profile.light = *curve;
				}
			}

			// months (optional)
			profile.months = kMonthsFlat;
			if (const auto months = a_value.find("months"); months != a_value.end()) {
				const auto curve = ReadCurve<12>(*months, "months"sv);
				if (!curve) {
					return std::unexpected(curve.error());
				}
				profile.months = *curve;
			}

			return profile;
		}

		std::string DescribeHabitat(const Profile& a_profile)
		{
			std::string text;
			for (std::size_t i = 0; i < kHabitatCount; ++i) {
				if (a_profile.habitat[i] > 0.0f) {
					text += std::format("{}{} {:.4g}", text.empty() ? "" : ", ", kHabitatKeys[i], a_profile.habitat[i]);
				}
			}
			return text;
		}
	}

	Registry& Registry::Get()
	{
		static Registry singleton;
		return singleton;
	}

	const Profile* Table::Find(RE::FormID a_catchData) const
	{
		const auto it = byCatchData.find(a_catchData);
		return it != byCatchData.end() ? std::addressof(profiles[it->second]) : nullptr;
	}

	std::shared_ptr<const Table> Registry::Snapshot() const
	{
		std::scoped_lock guard{ lock_ };
		return table_;
	}

	void Registry::Load()
	{
		auto  table = std::make_shared<Table>();
		auto& profiles = table->profiles;
		auto& byCatchData = table->byCatchData;
		const auto publish = [&]() {
			std::scoped_lock guard{ lock_ };
			table_ = std::move(table);
		};

		const std::filesystem::path directory{ kDirectory };
		std::error_code             ec;
		if (!std::filesystem::is_directory(directory, ec)) {
			logs::error("Species folder {} not found; no fish will bite", kDirectory);
			publish();
			return;
		}

		// Files load in name order; a later file's profile for the same catch-data record
		// replaces the earlier one, so patches can override vanilla profiles.
		std::vector<std::filesystem::path> files;
		for (const auto& entry : std::filesystem::directory_iterator(directory, ec)) {
			auto extension = entry.path().extension().string();
			std::ranges::transform(extension, extension.begin(), [](unsigned char a_ch) { return static_cast<char>(std::tolower(a_ch)); });
			if (entry.is_regular_file(ec) && extension == ".json") {
				files.push_back(entry.path());
			}
		}
		std::ranges::sort(files);

		std::size_t loadedFiles = 0;
		for (const auto& path : files) {
			const auto fileName = path.filename().string();

			std::ifstream stream{ path, std::ios::binary };
			if (!stream) {
				logs::error("{}: cannot open", fileName);
				continue;
			}
			// No exceptions; // and /* */ comments are allowed.
			const auto document = json::parse(stream, nullptr, false, true);
			if (document.is_discarded() || !document.is_object()) {
				logs::error("{}: not valid JSON, file skipped", fileName);
				continue;
			}

			if (const auto version = document.find("version"); version != document.end()) {
				if (!version->is_number_integer()) {
					logs::warn("{}: version should be a whole number", fileName);
				} else if (version->get<int>() > kFormatVersion) {
					logs::warn("{}: written for format version {}, this plugin reads {}; newer keys are ignored", fileName, version->get<int>(), kFormatVersion);
				}
			}

			const auto species = document.find("species");
			if (species == document.end() || !species->is_object()) {
				logs::error("{}: no \"species\" object, file skipped", fileName);
				continue;
			}

			++loadedFiles;
			for (const auto& [name, value] : species->items()) {
				auto profile = ParseProfile(name, value, fileName);
				if (!profile) {
					logs::error("{}: {}: {}; species skipped", fileName, name, profile.error());
					continue;
				}

				const auto formID = profile->catchData->GetFormID();
				if (const auto existing = byCatchData.find(formID); existing != byCatchData.end()) {
					auto& replaced = profiles[existing->second];
					logs::info("{}: {} replaces {} from {}", fileName, name, replaced.name, replaced.sourceFile);
					replaced = std::move(*profile);
				} else {
					byCatchData.emplace(formID, profiles.size());
					profiles.push_back(std::move(*profile));
				}
			}
		}

		table->files = loadedFiles;
		logs::info("Loaded {} species from {} file(s)", profiles.size(), loadedFiles);
		for (const auto& profile : profiles) {
			logs::info("  {} [{:08X}] {}{}: {}", profile.name, profile.catchData->GetFormID(),
				profile.size == Size::Small ? "small" : "large", profile.rare ? ", rare" : "", DescribeHabitat(profile));
		}
		publish();
	}
}
