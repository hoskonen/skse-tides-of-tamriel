#include "Settings.h"

#include <mutex>
#include <nlohmann/json.hpp>

namespace Settings
{
	namespace
	{
		using json = nlohmann::json;

		constexpr auto kDefaultsPath = "Data/SKSE/Plugins/TidesOfTamriel/settings.json"sv;
		constexpr auto kUserPath = "Data/SKSE/Plugins/TidesOfTamriel/settings.user.json"sv;
		constexpr int  kFormatVersion = 1;
		constexpr std::array kKnownKeys{ "version"sv, "waitLimit"sv, "logCasts"sv, "papyrusTrace"sv };

		std::mutex lock;
		Values     values;

		Values Clamp(Values a_values)
		{
			a_values.waitLimit = a_values.waitLimit > 0.0f ? a_values.waitLimit : 0.0f;
			return a_values;
		}

		template <class T>
		void ReadKey(const json& a_document, std::string_view a_key, T& a_value, std::string_view a_file)
		{
			const auto it = a_document.find(a_key);
			if (it == a_document.end()) {
				return;
			}
			if constexpr (std::is_same_v<T, bool>) {
				if (it->is_boolean()) {
					a_value = it->get<bool>();
					return;
				}
				logs::warn("Settings: {}: {} must be true or false", a_file, a_key);
			} else {
				if (it->is_number()) {
					a_value = it->template get<T>();
					return;
				}
				logs::warn("Settings: {}: {} must be a number", a_file, a_key);
			}
		}

		// Applies the keys found in one file on top of a_values. A missing file is fine.
		void ReadFile(std::string_view a_path, Values& a_values)
		{
			std::ifstream stream{ std::filesystem::path{ a_path }, std::ios::binary };
			if (!stream) {
				return;
			}
			const auto document = json::parse(stream, nullptr, false, true);
			if (document.is_discarded() || !document.is_object()) {
				logs::error("Settings: {} is not valid JSON, ignored", a_path);
				return;
			}
			for (const auto& [key, value] : document.items()) {
				if (!key.starts_with('_') && std::ranges::find(kKnownKeys, key) == kKnownKeys.end()) {
					logs::warn("Settings: {}: unknown key \"{}\" ignored", a_path, key);
				}
			}
			ReadKey(document, "waitLimit", a_values.waitLimit, a_path);
			ReadKey(document, "logCasts", a_values.logCasts, a_path);
			ReadKey(document, "papyrusTrace", a_values.papyrusTrace, a_path);
		}

		void LogValues(const Values& a_values)
		{
			logs::info("Settings: wait limit {}, cast log {}, Papyrus trace {}",
				a_values.waitLimit > 0.0f ? std::format("{:.0f} s", a_values.waitLimit) : "none"s,
				a_values.logCasts ? "on" : "off", a_values.papyrusTrace ? "on" : "off");
		}
	}

	void Load()
	{
		Values loaded;
		if (!std::filesystem::exists(std::filesystem::path{ kDefaultsPath })) {
			logs::info("Settings: {} not found, using built-in defaults", kDefaultsPath);
		}
		ReadFile(kDefaultsPath, loaded);
		ReadFile(kUserPath, loaded);
		loaded = Clamp(loaded);

		{
			std::scoped_lock guard{ lock };
			values = loaded;
		}
		LogValues(loaded);
	}

	Values Get()
	{
		std::scoped_lock guard{ lock };
		return values;
	}

	void Set(const Values& a_values)
	{
		std::scoped_lock guard{ lock };
		values = Clamp(a_values);
	}

	std::optional<std::string> Save()
	{
		const auto current = Get();

		json document;
		document["version"] = kFormatVersion;
		document["waitLimit"] = current.waitLimit;
		document["logCasts"] = current.logCasts;
		document["papyrusTrace"] = current.papyrusTrace;

		const std::filesystem::path path{ kUserPath };
		std::error_code             ec;
		std::filesystem::create_directories(path.parent_path(), ec);

		std::ofstream stream{ path, std::ios::binary | std::ios::trunc };
		if (!stream) {
			logs::error("Settings: cannot write {}", kUserPath);
			return std::format("Cannot write {}", kUserPath);
		}
		stream << document.dump(2) << '\n';
		if (!stream) {
			logs::error("Settings: writing {} failed", kUserPath);
			return std::format("Writing {} failed", kUserPath);
		}

		logs::info("Settings: saved to {}", kUserPath);
		LogValues(current);
		return std::nullopt;
	}

	void ResetToDefaults()
	{
		std::error_code ec;
		std::filesystem::remove(std::filesystem::path{ kUserPath }, ec);
		logs::info("Settings: user settings removed, back to defaults");
		Load();
	}
}
