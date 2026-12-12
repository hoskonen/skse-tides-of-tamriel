#include "Cosave.h"

#include "Stock.h"
#include "Weather.h"

namespace Cosave
{
	namespace
	{
		constexpr std::uint32_t kUniqueID = 'TIDE';

		void OnSave(SKSE::SerializationInterface* a_intfc)
		{
			Stock::Save(a_intfc);
			Weather::Save(a_intfc);
		}

		void OnLoad(SKSE::SerializationInterface* a_intfc)
		{
			Stock::Revert();
			Weather::Revert();
			std::uint32_t type = 0;
			std::uint32_t version = 0;
			std::uint32_t length = 0;
			while (a_intfc->GetNextRecordInfo(type, version, length)) {
				switch (type) {
				case Stock::kRecord:
					Stock::Load(a_intfc, version);
					break;
				case Weather::kRecord:
					Weather::Load(a_intfc, version);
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
			Stock::Revert();
			Weather::Revert();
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
