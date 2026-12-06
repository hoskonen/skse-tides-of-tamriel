Scriptname FishingEnv Hidden
{Native functions provided by the TidesOfTamriel SKSE plugin.}

; Returns major * 10000 + minor * 100 + patch, or fails to bind if the plugin is missing.
Int Function GetPluginVersion() Global Native

; Draws one cast from the bite rates of every species at this spot under the current
; conditions, and logs every factor to TidesOfTamriel.log.
;   akSpot       the fishing supplies (ccBGSSSE001_FishingActScript) being used
;   aiBiomeType  the spot's BiomeType: 0 stream, 1 lake, 2 arctic, 3 cave
;   abRaining    the system script's GetInRain()
;   aiRodType    GetCurrentFishingRodType(): 0 Imperial, 1 Alik'ri, 2 Argonian, 3 Dwarven
;   aiPopulation the spot's GetCurrentFishPopulation()
; Returns the wait in real seconds before the bite, or -1.0 if nothing bites within
; GetWaitLimit().
Float Function StartCast(ObjectReference akSpot, Int aiBiomeType, Bool abRaining, Int aiRodType, Int aiPopulation) Global Native

; Measures the water where a cast at akSpot will land (depth, shore, current, cover), ahead
; of StartCast: the plugin does it on the game's main thread and StartCast reads the result.
; Call when fishing starts. A spot measured before, still standing in the same place, is skipped.
Function PrepareSpot(ObjectReference akSpot) Global Native

; The catch-data record drawn by the last StartCast, or None for junk or no bite.
; Cast it to ccBGSSSE001_CatchData.
Form Function GetCastCatch() Global Native

; True if the last StartCast drew a rare species (rare-catch fanfare).
Bool Function IsCastRare() Global Native

; A fish was landed (abLanded) or got away at akSpot. Lowers the fish stock of the area
; (kept in the SKSE co-save; regrows over a few game days).
Function ReportCatch(ObjectReference akSpot, Bool abLanded) Global Native

; Why the last StartCast is slow, in words ("The fish here seem wary. ..."), for a
; notification while the player waits.
String Function GetCastHint() Global Native

; Real seconds a cast waits at most before giving up; 0 waits until a bite.
; Starts from settings.json; SetWaitLimit changes it until the game restarts.
Float Function GetWaitLimit() Global Native
Function SetWaitLimit(Float afSeconds) Global Native

; Debug setting: whether the fishing script writes its [TidesOfTamriel] lines to the Papyrus log.
Bool Function IsPapyrusTrace() Global Native
