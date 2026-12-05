Scriptname FishingEnv Hidden
{Native functions provided by the TidesOfTamriel SKSE plugin.}

; Returns major * 10000 + minor * 100 + patch, or fails to bind if the plugin is missing.
Int Function GetPluginVersion() Global Native

; Planned (not implemented yet): per-species bite rates for a fishing spot.
; Float[] Function GetBiteRates(ObjectReference akSpot) Global Native
