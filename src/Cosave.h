#pragma once

// The SKSE co-save: one unique ID for the whole plugin ('TIDE'), one versioned record per kind
// of data. SKSE allows one save, load and revert callback per plugin, so this file hands each
// record to its owner. A record this version does not know is skipped.
//
//   STCK v1  fish stock per area (Stock)
//   WTHR v1  weather history (Weather)
namespace Cosave
{
	// Registers the callbacks. Call from SKSEPlugin_Load.
	void Install();
}
