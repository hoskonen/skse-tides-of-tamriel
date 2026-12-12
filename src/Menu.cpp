#include "Menu.h"

#include "Cast.h"
#include "Settings.h"
#include "Species.h"
#include "Spot.h"
#include "SpotProbe.h"

#include <chrono>

// Third-party header: its warnings (deprecated <codecvt>, enum mixing) are not ours to fix.
#define _SILENCE_CXX17_CODECVT_HEADER_DEPRECATION_WARNING
#pragma warning(push, 0)
#pragma warning(disable: 4996 4099 5054)
#include "SKSEMenuFramework.h"
#pragma warning(pop)

namespace Menu
{
	namespace
	{
		namespace ImGui = ImGuiMCP;

		constexpr auto kSection = "Tides of Tamriel";

		// Settings being edited; copied from Settings when the page opens and applied live.
		Settings::Values editing;
		bool             editingLoaded = false;
		std::string      status;

		void SyncFromSettings()
		{
			editing = Settings::Get();
			editingLoaded = true;
		}

		// Section names are passed through printf-style calls: never as the format string.
		void Label(std::string_view a_text)
		{
			ImGui::TextUnformatted(a_text.data(), a_text.data() + a_text.size());
		}

		void __stdcall RenderSettings()
		{
			if (!editingLoaded) {
				SyncFromSettings();
			}

			ImGui::SeparatorText("Waiting for a bite");
			bool changed = ImGui::SliderFloat("Wait limit##TidesOfTamriel", &editing.waitLimit, 0.0f, 900.0f,
				editing.waitLimit > 0.0f ? "%.0f s" : "no limit");
			ImGui::SetItemTooltip("Real seconds a cast waits at most. When it runs out the line comes back with\n"
								  "\"Fish seem to not be biting at this spot\". 0 waits until something bites.");

			ImGui::SeparatorText("Debug");
			changed |= ImGui::Checkbox("Log every cast##TidesOfTamriel", &editing.logCasts);
			ImGui::SetItemTooltip("Every factor of every cast in SKSE\\TidesOfTamriel.log.");
			changed |= ImGui::Checkbox("Papyrus trace##TidesOfTamriel", &editing.papyrusTrace);
			ImGui::SetItemTooltip("[TidesOfTamriel] lines from the fishing script in the Papyrus log.");

			// Changes apply at once; Save keeps them for the next game. Only on a change, so a
			// value Papyrus set while the menu is open is not written over.
			if (changed) {
				Settings::Set(editing);
			}

			ImGui::Spacing();
			if (ImGui::Button("Save##TidesOfTamriel")) {
				const auto error = Settings::Save();
				status = error ? *error : "Saved to settings.user.json"s;
			}
			ImGui::SameLine();
			if (ImGui::Button("Reset to defaults##TidesOfTamriel")) {
				Settings::ResetToDefaults();
				SyncFromSettings();
				status = "Back to the defaults in settings.json";
			}
			if (!status.empty()) {
				ImGui::SameLine();
				Label(status);
			}
		}

		// Opening the panel starts from the live settings, in case Papyrus changed them.
		void __stdcall OnEvent(SKSEMenuFramework::Model::EventType a_event)
		{
			if (a_event == SKSEMenuFramework::Model::EventType::kOpenMenu) {
				editingLoaded = false;
				status.clear();
			}
		}

		void __stdcall RenderLastCast()
		{
			const auto report = Cast::LastReport();
			if (report.number == 0) {
				ImGui::TextWrapped("No cast yet this session. Cast at a spot where the plugin draws the bite (not the "
								   "first catch ever) and this page shows every factor.");
				return;
			}

			Label(std::format("Cast #{} at spot {:08X}", report.number, report.spot));
			Label(report.conditions);
			for (const auto& line : report.spotLines) {
				Label(std::format("Spot: {}", line));
			}
			for (const auto& line : report.weatherLines) {
				Label(std::format("Weather: {}", line));
			}
			Label(std::format("Total {:.4f} bites/s: mean wait {:.1f} s, limit {}", report.total,
				report.total > 0.0f ? 1.0f / report.total : 0.0f,
				report.waitLimit > 0.0f ? std::format("{:.0f} s", report.waitLimit) : "none"s));
			if (report.bite) {
				Label(std::format("Bite after {:.1f} s: {}", report.wait, report.caught));
			} else {
				Label(std::format("No bite within {:.0f} s", report.waitLimit));
			}

			ImGui::Spacing();
			constexpr auto flags = ImGui::ImGuiTableFlags_RowBg | ImGui::ImGuiTableFlags_Borders | ImGui::ImGuiTableFlags_SizingStretchProp;
			if (ImGui::BeginTable("LastCast##TidesOfTamriel", 6, flags)) {
				ImGui::TableSetupColumn("Species");
				ImGui::TableSetupColumn("Share");
				ImGui::TableSetupColumn("Weight");
				ImGui::TableSetupColumn("Light");
				ImGui::TableSetupColumn("Month");
				ImGui::TableSetupColumn("Rod");
				ImGui::TableHeadersRow();
				for (const auto& entry : report.entries) {
					ImGui::TableNextRow();
					ImGui::TableNextColumn();
					Label(entry.name == report.caught ? entry.name + "  <" : entry.name);
					ImGui::TableNextColumn();
					Label(std::format("{:.1f}%", 100.0f * entry.share));
					ImGui::TableNextColumn();
					Label(std::format("{:.4f}", entry.weight));
					ImGui::TableNextColumn();
					Label(std::format("{:.2f}", entry.light));
					ImGui::TableNextColumn();
					Label(std::format("{:.2f}", entry.month));
					ImGui::TableNextColumn();
					Label(std::format("{:.2f}", entry.rod));
				}
				ImGui::EndTable();
			}
		}

		void __stdcall RenderFishingSpot()
		{
			const auto current = Spot::Latest();
			if (current.spot == 0) {
				ImGui::TextWrapped("No fishing spot yet this session. Start fishing anywhere and this page shows what the "
								   "water there is like and how good the spot is.");
				return;
			}
			const auto& s = current.score;
			if (!s.measured) {
				Label(std::format("Spot {:08X}: not measured yet", current.spot));
				return;
			}

			Label(std::format("{}: {} spot (x{:.2f})", s.place, Spot::Rating(s.total), s.total));
			ImGui::Spacing();

			// What a player would notice, in words.
			if (s.depthKnown) {
				Label(std::format("- Water about {:.1f} m deep{}", s.depth / 70.0f,
					s.depth < 70.0f ? ": too shallow for most fish" : s.depth >= 210.0f ? ": deep enough to hold big fish" : ""));
			} else {
				Label("- Depth unknown: the line found no bottom");
			}
			if (s.shore >= 0.05f && s.shore <= 0.6f) {
				Label("- Along the bank, where fish come to feed");
			} else if (s.shore > 0.85f) {
				Label("- A small pocket of water with land almost all round");
			} else if (s.shore < 0.05f) {
				Label("- Open water");
			}
			if (s.waterfall > 0.0f) {
				Label(std::format("- A waterfall {:.0f} m away: a plunge pool", s.waterfall / 70.0f));
			}
			if (s.current > 0) {
				Label("- Fast water nearby: a current seam");
			}
			if (s.cover > 0) {
				Label(std::format("- Cover in the water: {} rock(s), log(s) or plant(s) nearby", s.cover));
			}
			if (!s.fishSeen.empty()) {
				std::string fish;
				for (const auto& name : s.fishSeen) {
					fish += fish.empty() ? name : ", " + name;
				}
				Label(std::format("- Fish seen nearby: {}", fish));
			} else if (s.fishSigns > 0) {
				Label("- Signs of fish nearby");
			}
			if (s.handPlaced) {
				Label("- A known fishing spot");
			}

			ImGui::Spacing();
			constexpr auto flags = ImGui::ImGuiTableFlags_RowBg | ImGui::ImGuiTableFlags_Borders | ImGui::ImGuiTableFlags_SizingStretchProp;
			if (ImGui::BeginTable("FishingSpot##TidesOfTamriel", 3, flags)) {
				ImGui::TableSetupColumn("Factor");
				ImGui::TableSetupColumn("Measured");
				ImGui::TableSetupColumn("Multiplier");
				ImGui::TableHeadersRow();
				const auto row = [](std::string_view a_name, const std::string& a_value, float a_factor) {
					ImGui::TableNextRow();
					ImGui::TableNextColumn();
					Label(std::string{ a_name });
					ImGui::TableNextColumn();
					Label(a_value);
					ImGui::TableNextColumn();
					Label(std::format("x{:.2f}", a_factor));
				};
				row("Depth", s.depthKnown ? std::format("{:.0f} units ({})", s.depth, s.depthSource) : "unknown"s, s.depthFactor);
				row("Shore", std::format("{:.0f}% dry within 512", 100.0f * s.shore), s.shoreFactor);
				row("Current", std::format("{} fast-water effect(s)", s.current), s.currentFactor);
				row("Waterfall", s.waterfall > 0.0f ? std::format("{:.0f} units", s.waterfall) : "none"s, s.waterfallFactor);
				row("Cover", std::format("{} in the water within 512", s.cover), s.coverFactor);
				row("Fish signs", std::format("{} within 1000", s.fishSigns), s.fishFactor);
				row("Hand-placed", s.handPlaced ? "yes"s : "no"s, s.handPlacedFactor);
				row("Quality", "product, 0.3-2.0"s, s.quality);
				row("Hidden richness", "hidden in play"s, s.richness);
				row("Spot", "quality x richness"s, s.total);
				ImGui::EndTable();
			}
			ImGui::Spacing();
			ImGui::TextWrapped("%s", std::format("Spot {:08X}, {}", current.spot, s.where).c_str());
		}

		void __stdcall RenderSpecies()
		{
			const auto table = Species::Registry::Get().Snapshot();
			Label(std::format("{} species from {} file(s)", table->profiles.size(), table->files));
			ImGui::SameLine();
			if (ImGui::Button("Reload from JSON##TidesOfTamriel")) {
				// Form lookups belong on the game's main thread.
				SKSE::GetTaskInterface()->AddTask([]() { Species::Registry::Get().Load(); });
			}
			ImGui::SetItemTooltip("Reads species/*.json again; the next cast uses the new values.");

			ImGui::Spacing();
			constexpr auto flags = ImGui::ImGuiTableFlags_RowBg | ImGui::ImGuiTableFlags_Borders | ImGui::ImGuiTableFlags_SizingStretchProp;
			if (ImGui::BeginTable("Species##TidesOfTamriel", 2 + static_cast<int>(Species::kHabitatCount), flags)) {
				ImGui::TableSetupColumn("Species");
				ImGui::TableSetupColumn("Size");
				for (const auto key : Species::kHabitatKeys) {
					ImGui::TableSetupColumn(std::string{ key }.c_str());
				}
				ImGui::TableHeadersRow();
				for (const auto& profile : table->profiles) {
					ImGui::TableNextRow();
					ImGui::TableNextColumn();
					Label(profile.name);
					ImGui::TableNextColumn();
					Label(std::format("{}{}", profile.size == Species::Size::Small ? "small" : "large", profile.rare ? ", rare" : ""));
					for (const auto weight : profile.habitat) {
						ImGui::TableNextColumn();
						if (weight > 0.0f) {
							Label(std::format("{:.4f}", weight));
						}
					}
				}
				ImGui::EndTable();
			}
		}

		float probeDistance = 600.0f;
		bool  probeAuto = false;
		auto  probeLast = std::chrono::steady_clock::time_point{};

		void __stdcall RenderSpotProbe()
		{
			ImGui::TextWrapped("Measures the water a set distance in front of the player. Face the water and press "
							   "Measure; the result also goes to TidesOfTamriel.log.");
			ImGui::SliderFloat("Distance ahead##TidesProbe", &probeDistance, 0.0f, 2000.0f, "%.0f units");
			if (ImGui::Button("Measure##TidesProbe")) {
				SpotProbe::Request(probeDistance, true);
			}
			ImGui::SameLine();
			ImGui::Checkbox("Refresh every second##TidesProbe", &probeAuto);
			ImGui::SetItemTooltip("Measures again while this page is open (not logged).");
			if (probeAuto) {
				const auto now = std::chrono::steady_clock::now();
				if (now - probeLast > 1s) {
					probeLast = now;
					SpotProbe::Request(probeDistance, false);
				}
			}

			const auto r = SpotProbe::Latest();
			if (r.number == 0) {
				return;
			}
			if (!r.error.empty()) {
				Label(r.error);
				return;
			}

			ImGui::SeparatorText(std::format("Probe #{}", r.number).c_str());
			Label(std::format("Cell {}{}", r.cell, r.interior ? " (interior)" : ""));
			Label(std::format("Worldspace {}, location {}", r.worldspace.empty() ? "-" : r.worldspace, r.location.empty() ? "-" : r.location));
			Label(std::format("Point ({:.0f}, {:.0f}, {:.0f}), player z {:.0f}", r.point.x, r.point.y, r.point.z, r.player.z));

			ImGui::SeparatorText("Water");
			Label(std::format("Cell water: {} {:.1f}   TES water height: {:.1f}", r.cellWater ? "yes" : "no", r.cellWaterHeight, r.tesWaterHeight));
			Label(std::format("Water form: {}{}", r.waterForm, r.flowmap ? "  (flow map)" : ""));

			ImGui::SeparatorText("Depth");
			Label(r.land ? std::format("Land height {:.1f}: depth {:.0f}", r.landHeight, r.depthLand) : "No land height here"s);
			Label(r.pickHit ? std::format("Ray hit {:.1f}: depth {:.0f}", r.pickHeight, r.depthPick) : "Ray hit nothing"s);
			Label(std::format("Hit: {}", r.pickWhat));

			// One row per ring, one column per direction (0 = ahead, clockwise); negative = dry.
			constexpr auto flags = ImGui::ImGuiTableFlags_RowBg | ImGui::ImGuiTableFlags_Borders | ImGui::ImGuiTableFlags_SizingStretchSame;
			if (ImGui::BeginTable("Rings##TidesProbe", 9, flags)) {
				ImGui::TableSetupColumn("Radius");
				for (const auto* heading : { "0", "45", "90", "135", "180", "225", "270", "315" }) {
					ImGui::TableSetupColumn(heading);
				}
				ImGui::TableHeadersRow();
				float radius = -1.0f;
				for (const auto& sample : r.samples) {
					if (sample.radius != radius) {
						radius = sample.radius;
						ImGui::TableNextRow();
						ImGui::TableNextColumn();
						Label(std::format("{:.0f}", radius));
					}
					ImGui::TableNextColumn();
					Label(sample.hit ? std::format("{:.0f}", sample.depth) : "-"s);
				}
				ImGui::EndTable();
			}

			ImGui::SeparatorText(std::format("Nearby: {} refs within {:.0f}, {} water planes", r.refsScanned, r.refRadius, r.waterPlanes).c_str());
			for (std::size_t i = 0; i < SpotProbe::kFeatureNames.size(); ++i) {
				if (r.featureCounts[i] > 0) {
					Label(std::format("{}: {} (nearest {:.0f})", SpotProbe::kFeatureNames[i], r.featureCounts[i], r.featureNearest[i]));
				}
			}
			if (ImGui::BeginTable("Refs##TidesProbe", 5, ImGui::ImGuiTableFlags_RowBg | ImGui::ImGuiTableFlags_Borders | ImGui::ImGuiTableFlags_SizingStretchProp)) {
				ImGui::TableSetupColumn("Dist");
				ImGui::TableSetupColumn("Height");
				ImGui::TableSetupColumn("Object");
				ImGui::TableSetupColumn("Model");
				ImGui::TableSetupColumn("Features");
				ImGui::TableHeadersRow();
				for (const auto& ref : r.refs) {
					ImGui::TableNextRow();
					ImGui::TableNextColumn();
					Label(std::format("{:.0f}", ref.distance));
					ImGui::TableNextColumn();
					Label(std::format("{:+.0f} {}", ref.height, ref.inWater ? "wet" : "dry"));
					ImGui::TableNextColumn();
					Label(std::format("{} {:08X} {}", ref.type, ref.formID, ref.name));
					ImGui::TableNextColumn();
					Label(ref.model);
					ImGui::TableNextColumn();
					Label(ref.features);
				}
				ImGui::EndTable();
			}
		}
	}

	void Register()
	{
		if (!SKSEMenuFramework::IsInstalled()) {
			logs::info("SKSE Menu Framework not installed; in-game menu off (settings.json still applies)");
			return;
		}
		SKSEMenuFramework::SetSection(kSection);
		SKSEMenuFramework::AddSectionItem("Settings", RenderSettings);
		SKSEMenuFramework::AddSectionItem("Fishing spot", RenderFishingSpot);
		SKSEMenuFramework::AddSectionItem("Last cast", RenderLastCast);
		SKSEMenuFramework::AddSectionItem("Species", RenderSpecies);
		SKSEMenuFramework::AddSectionItem("Spot probe", RenderSpotProbe);
		SKSEMenuFramework::AddEvent(OnEvent, 0.0f);
		logs::info("Registered the in-game menu with SKSE Menu Framework (API version {})",
			SKSEMenuFramework::GetMenuFrameworkAPIVersion());
	}
}
