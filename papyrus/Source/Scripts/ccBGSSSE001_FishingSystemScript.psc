scriptName ccBGSSSE001_FishingSystemScript extends Quest
{The system that handles all fishing gameplay mechanics.
  Interacts with Fishing Supplies (ccBGSSSE001_FishingActScript), which maintain some local state.}
Import Utility

; Tides of Tamriel: built on Immersive Fishing's copy of this script; all of its hooks for
; other mods are kept. Changes are marked "Tides of Tamriel": the TidesOfTamriel SKSE plugin
; draws the wait and the catch from per-species bite rates (FishingEnv.StartCast), so a cast
; can wait long or get no bite at all. Without the plugin everything runs as before.

;/ 
 / ==========================
 /  CONSTANTS
 / ==========================
 /;

;/ 
 / Biome Type Constants
 /;
int property BIOME_TYPE_STREAM = 0 AutoReadOnly
int property BIOME_TYPE_LAKE = 1 AutoReadOnly
int property BIOME_TYPE_ARCTIC = 2 AutoReadOnly
int property BIOME_TYPE_CAVE = 3 AutoReadOnly

;/ 
 / Animation Constants
 /;
string property RESET_ANIM = "Reset" AutoReadOnly
string property CAST_ANIM = "Cast" AutoReadOnly
string property LINETUG_ANIMVAR = "iFishBite" AutoReadOnly
string property POPULATION_ANIMVAR = "iFishPopulation" AutoReadOnly
string property LINETUG_FISH_ANIM = "BiteFish" AutoReadOnly
string property LINETUG_OBJECT_ANIM = "BiteObject" AutoReadOnly
string property POPULATION_EMPTY_ANIM = "IdleEmpty" AutoReadOnly
string property POPULATION_SPARSE_ANIM = "IdleSparse" AutoReadOnly
string property POPULATION_FULL_ANIM = "IdleFull" AutoReadOnly
string property EXIT_ANIM = "Exit" AutoReadOnly
string property FASTEXIT_ANIM = "FastExit" AutoReadOnly
string property NIBBLE_ANIM = "Nibble" AutoReadOnly
string property CATCH_SUCCESS_ANIM = "CatchSuccess" AutoReadOnly
string property CATCH_FAILURE_ANIM = "CatchFail" AutoReadOnly
string property TIMEOUT_ANIM = "Timeout" AutoReadOnly

float property LINETUG_TYPE_NONE = 1.0 AutoReadOnly
float property LINETUG_TYPE_NIBBLE = 2.0 AutoReadOnly
float property LINETUG_TYPE_TUGFISH = 3.0 AutoReadOnly
float property LINETUG_TYPE_TUGOBJECT = 4.0 AutoReadOnly

;/
 / Update Types
 /;
int property UPDATETYPE_START = 1 AutoReadOnly
int property UPDATETYPE_SEQUENCE = 2 AutoReadOnly
int property UPDATETYPE_CATCHTIMEOUT = 3 AutoReadOnly
int property UPDATETYPE_SETQUESTSTAGE = 4 AutoReadOnly

;/ 
 / Catch Type Constants
 /;
GlobalVariable property ccBGSSSE001_CatchTypeSmallFish auto ; constant
GlobalVariable property ccBGSSSE001_CatchTypeLargeFish auto ; constant
GlobalVariable property ccBGSSSE001_CatchTypeObject auto ; constant

;/
 / Duration Constants
 /;
float property DURATION_INITIAL_WAITING_PERIOD = 5.0 AutoReadOnly
float property DURATION_INITIAL_WAITING_PERIOD_VARIANCE = 2.0 AutoReadOnly
float property DURATION_SHOWPOPULATION = 3.0 AutoReadOnly
float property DURATION_SHEATHEWEAPON = 1.1 AutoReadOnly
float property DURATION_CAST = 3.0 AutoReadOnly
float property DURATION_NIBBLE = 0.5 AutoReadOnly
float property DURATION_EXIT = 1.5 AutoReadOnly
float property DURATION_FASTEXIT = 0.5 AutoReadOnly
float property DURATION_CATCH = 1.0 AutoReadOnly
float property DURATION_SUCCESSVIEW = 1.8 AutoReadOnly
float property DURATION_FADETOBLACKCROSSFADE = 0.3 AutoReadOnly
float property DURATION_JUNKITEMCATCHTIME = 3.5 AutoReadOnly
float property DURATION_CATCHTIMEOUT = 5.0 AutoReadOnly
float property DURATION_RODLOADTIME = 0.15 AutoReadOnly
float property DURATION_HOOKED_ANIM_WAIT = 0.35 AutoReadOnly

;/
 / Rumble Constants
 /;
float property RUMBLE_DURATION_CAST = 0.6 AutoReadOnly
float property RUMBLE_STRENGTH_CAST_LEFT = 0.09 AutoReadOnly
float property RUMBLE_STRENGTH_CAST_RIGHT = 0.0 AutoReadOnly

float property RUMBLE_DURATION_NIBBLE = 0.45 AutoReadOnly
float property RUMBLE_STRENGTH_NIBBLESMALL_LEFT = 0.5 AutoReadOnly
float property RUMBLE_STRENGTH_NIBBLESMALL_RIGHT = 0.0 AutoReadOnly
float property RUMBLE_STRENGTH_NIBBLELARGE_LEFT = 0.0 AutoReadOnly
float property RUMBLE_STRENGTH_NIBBLELARGE_RIGHT = 0.6 AutoReadOnly

float property RUMBLE_DURATION_HOOKED = 0.45 AutoReadOnly
float property RUMBLE_STRENGTH_HOOKEDLARGEFISH_LEFT = 0.2 AutoReadOnly
float property RUMBLE_STRENGTH_HOOKEDLARGEFISH_RIGHT = 0.65 AutoReadOnly
float property RUMBLE_STRENGTH_HOOKEDSMALLFISH_LEFT = 1.0 AutoReadOnly
float property RUMBLE_STRENGTH_HOOKEDSMALLFISH_RIGHT = 0.05 AutoReadOnly

float property RUMBLE_STRENGTH_HOOKEDOBJECT_LEFT = 0.5 AutoReadOnly
float property RUMBLE_STRENGTH_HOOKEDOBJECT_RIGHT = 0.0 AutoReadOnly

float property RUMBLE_DURATION_HOOKEDCONSTANT = 2.0 AutoReadOnly

float property RUMBLE_STRENGTH_HOOKED_LEFTCONSTANT = 0.6 AutoReadOnly
float property RUMBLE_STRENGTH_HOOKED_RIGHTCONSTANT = 0.0 AutoReadOnly

float property RUMBLE_STRENGTH_HOOKEDLARGEFISH_LEFTCONSTANT = 0.6 AutoReadOnly
float property RUMBLE_STRENGTH_HOOKEDLARGEFISH_RIGHTCONSTANT = 0.1 AutoReadOnly

float property RUMBLE_DURATION_SUCCESS = 0.4 AutoReadOnly
float property RUMBLE_STRENGTH_SUCCESSSMALLFISH_LEFT = 1.0 AutoReadOnly
float property RUMBLE_STRENGTH_SUCCESSSMALLFISH_RIGHT = 0.08 AutoReadOnly
float property RUMBLE_STRENGTH_SUCCESSLARGEFISH_LEFT = 0.1 AutoReadOnly
float property RUMBLE_STRENGTH_SUCCESSLARGEFISH_RIGHT = 1.0 AutoReadOnly
float property RUMBLE_STRENGTH_SUCCESSOBJECT_LEFT = 0.6 AutoReadOnly
float property RUMBLE_STRENGTH_SUCCESSOBJECT_RIGHT = 0.1 AutoReadOnly

float property RUMBLE_DURATION_FAILURE = 0.4 AutoReadOnly
float property RUMBLE_STRENGTH_FAILURE_LEFT = 1.0 AutoReadOnly
float property RUMBLE_STRENGTH_FAILURE_RIGHT = 0.0 AutoReadOnly

;/ 
 / Fish Population Constants
 /;
int property BASE_POPULATION = 4 AutoReadOnly
int property BASE_BONUS_MIN = 1 AutoReadOnly
int property BASE_BONUS_MAX = 2 AutoReadOnly
int property RAIN_BONUS_MIN = 1 AutoReadOnly
int property RAIN_BONUS_MAX = 3 AutoReadOnly
int property MORNINGEVENING_BONUS_MIN = 2 AutoReadOnly
int property MORNINGEVENING_BONUS_MAX = 3 AutoReadOnly
int property POPULATION_COUNT_FULL = 4 AutoReadOnly
float property POPULATION_TYPE_EMPTY = 1.0 AutoReadOnly
float property POPULATION_TYPE_SPARSE = 2.0 AutoReadOnly
float property POPULATION_TYPE_FULL = 3.0 AutoReadOnly

;/ 
 / Time
 /;
float property GAMETIME_MORNING = 6.0 AutoReadOnly
float property GAMETIME_LATEMORNING = 9.0 AutoReadOnly
float property GAMETIME_EVENING = 18.0 AutoReadOnly
float property GAMETIME_LATEEVENING = 21.0 AutoReadOnly

;/ 
 / Catch Chance Constants
 /;
float property BASE_CATCH_THRESHOLD_IS_FISH = 0.1 AutoReadOnly
float property BASE_CATCH_THRESHOLD_SMALL = 0.5 AutoReadOnly
{ 50% chance of Small fish catch. Rods modIfy this by 25% up (Alik'ri) or down (Argonian, so, greater chance to catch Large fish).}

float property BASE_CATCH_THRESHOLD_COMMONFISH = 0.25 AutoReadOnly
float property BASE_CATCH_THRESHOLD_UNCOMMONFISH = 0.03 AutoReadOnly
float property BASE_CATCH_THRESHOLD_COMMONJUNK = 0.35 AutoReadOnly
float property BASE_CATCH_THRESHOLD_UNCOMMONJUNK = 0.03 AutoReadOnly

float property SPECIAL_FISH_RODS_COMMONFISH_THRESHOLD_ADJUST = 0.2 AutoReadOnly
float property SPECIAL_FISH_RODS_UNCOMMONFISH_THRESHOLD_ADJUST = 0.07 AutoReadOnly
float property MORNING_EVENING_COMMONFISH_THRESHOLD_ADJUST = 0.1 AutoReadOnly
float property MORNING_EVENING_UNCOMMONFISH_THRESHOLD_ADJUST = 0.05 AutoReadOnly

float property SPECIAL_JUNK_RODS_COMMONJUNK_THRESHOLD_ADJUST = 0.3 AutoReadOnly
float property SPECIAL_JUNK_RODS_UNCOMMONJUNK_THRESHOLD_ADJUST = 0.06 AutoReadOnly

float property SPECIAL_JUNK_RODS_COMMONJUNK_BONUS = 0.2 AutoReadOnly
float property SPECIAL_JUNK_RODS_UNCOMMONJUNK_BONUS = 0.07 AutoReadOnly

;/ 
 / Catch List Indexes
 /;

int property RARITY_LIST_COMMON_INDEX = 0 AutoReadOnly
int property RARITY_LIST_UNCOMMON_INDEX = 1 AutoReadOnly
int property RARITY_LIST_RARE_INDEX = 2 AutoReadOnly

int property SIZE_LIST_SMALLFISH_INDEX = 0 AutoReadOnly
int property SIZE_LIST_LARGEFISH_INDEX = 1 AutoReadOnly

;/ 
 / Rod Type Constants
 /;
int property RODTYPE_NONE = -1 AutoReadOnly
int property RODTYPE_STANDARD = 0 AutoReadOnly
int property RODTYPE_ALIKRI = 1 AutoReadOnly
int property RODTYPE_ARGONIAN = 2 AutoReadOnly
int property RODTYPE_DWARVEN = 3 AutoReadOnly

;/ 
 / System State
 /;
int property SYSTEMSTATE_IDLE = 0 AutoReadOnly
int property SYSTEMSTATE_SETTINGUP = 1 AutoReadOnly
int property SYSTEMSTATE_FISHING = 2 AutoReadOnly
int property SYSTEMSTATE_NIBBLE = 3 AutoReadOnly
int property SYSTEMSTATE_HOOKED = 4 AutoReadOnly
int property SYSTEMSTATE_CATCH_RESOLVE = 5 AutoReadOnly
int property SYSTEMSTATE_CLEANUP = 6 AutoReadOnly

;/ 
 / ==========================
 /  PROPERTIES
 / ==========================
 /;

;/ 
 / Catch Lists
 /;
FormList property ccBGSSSE001_FishCatchDataListTemperateStreamClear auto
{ The temperate stream (clear weather) fish list to draw from. }
FormList property ccBGSSSE001_FishCatchDataListTemperateStreamRain auto
{ The temperate stream (rain weather) fish list to draw from. }
FormList property ccBGSSSE001_FishCatchDataListTemperateLakeClear auto
{ The temperate lake (clear weather) fish list to draw from. }
FormList property ccBGSSSE001_FishCatchDataListTemperateLakeRain auto
{ The temperate lake (rain weather) fish list to draw from. }
FormList property ccBGSSSE001_FishCatchDataListArctic auto
{ The arctic fish list to draw from. }
FormList property ccBGSSSE001_FishCatchDataListCave auto
{ The cave fish list to draw from. }
FormList property ccBGSSSE001_JunkCatchDataListDefault auto
{ The junk list to draw from. }
FormList property ccBGSSSE001_OneTimeCaughtList auto
{ FormList of Catch Data that are flagged as one-time-only and have already been caught.}

;/ 
 / Fishing Rods and Equipment
 /;
FormList property ccBGSSSE001_FishingRodFXActivators auto
{ A formlist of all fishing rod FX activators. }
FormList property ccBGSSSE001_FishingRods auto
{ A formlist of all fishing rod weapons. }
Keyword property ccBGSSSE001_SummonsRain auto
{ The equipment keyword that will cause rainstorms when fishing if wearing that equipment. }
Light property Torch01 auto

;/ 
 / Messages
 /;
GlobalVariable property ccBGSSSE001_ShowedReelPromptThisSession auto
GlobalVariable property ccBGSSSE001_ShowedCatchPromptThisSession auto
GlobalVariable property ccBGSSSE001_FishingTutorialDisplayed auto
GlobalVariable property ccBGSSSE001_FishingDebugEnabled auto ; constant
Message property ccBGSSSE001_FishingTutorial auto
Message property ccBGSSSE001_ErrorNoFishCombat auto
Message property ccBGSSSE001_ErrorNoFishJumping auto
Message property ccBGSSSE001_ErrorNoFishMounted auto
Message property ccBGSSSE001_ErrorNoFishSitting auto
Message property ccBGSSSE001_ErrorRodRequired auto
Message property ccBGSSSE001_ReelLinePrompt auto
Message property ccBGSSSE001_CatchPrompt auto
Message property ccBGSSSE001_fishingEarlyReel auto
Message property ccBGSSSE001_fishingEarlyReelNibble auto
Message property ccBGSSSE001_fishingHooked auto
Message property ccBGSSSE001_fishingLostCatch auto

;/ 
 / Sounds
 /;
Sound property ccBGSSSE001_ITMFishUpSM auto
{ Item fanfare sound. }
Sound property ccBGSSSE001_RareCatchSM auto
{ Rare catch success sound. }
Sound property ccBGSSSE001_CatchSuccessSM auto
{ Catch success sound. }

;/ 
 / Imagespace Modifiers
 /;
ImagespaceModifier property ccBGSSSE001_CatchSuccessDOF auto
ImageSpaceModifier property ccBGSSSE001_FadeToBlackImod auto
ImageSpaceModifier property ccBGSSSE001_FadeToBlackHoldImod auto
ImageSpaceModifier property ccBGSSSE001_FadeToBlackBackImod auto

;/
 / Followers
 /;
Quest property ccBGSSSE001_FishingFollowerIdleQuest auto
{ The follower idle quest to help keep followers out of the way when the player is fishing. }
ReferenceAlias property FollowerAlias auto
{ The follower alias from the idle quest. }
ReferenceAlias property DogAlias auto
{ The dog alias from the idle quest. }

;/ 
 / Misc
 /;
Actor property PlayerRef auto
GlobalVariable property GameHour auto
Static property XMarker auto
ccBGSSSE001_DialogueDetectScript property DialogueQuest auto
{ The dialogue detection system quest. }
Quest property ccBGSSSE001_Start_MQ2 auto
{ The quest to start after the player has caught a fish at least once. }
GlobalVariable property ccBGSSSE001_HasCaughtFishAtLeastOnce auto
{ The global that tracks whether or not the player has caught a fish at least once. }
ObjectReference property ReelLineRef auto
{ A reference to ccBGSSSE001ReelLineAct in aaaMarkers cell. Trigger volume for player activation. }
ccBGSSSE001_MoveDetectScript property MoveDetectRef auto
{ A reference to ccBGSSSE001MoveDetectAct in aaaMarkers cell. Trigger volume for detecting player movement. }
ObjectReference property ccBGSSSE001_NavBlockerRef auto
{ A reference to ccBGSSSE001_NavBlockerRef in aaaMarkers cell. Collision navcut volume to help prevent NPCs pushing the player. }
Light property ccBGSSSE001_CatchSuccessLight auto
{ The light to display when an object is caught. }
Weather property SkyrimStormRain auto
{ The weather to force to when wearing equipment that summons rain. }


;/ 
 / ==========================
 /  SYSTEM STATE
 / ==========================
 /;
int currentSystemState = 0 ;SYSTEMSTATE_IDLE
bool isQuestItemCatch = False
bool lastCatchWasRare = False
bool startedInFirstPerson = False
bool startedWithTorch = False
ccBGSSSE001_CatchData nextCatchData = None
FormList nextCatchDataSourceList = None
float currentGameHour = 0.0
int currentCatchSequenceIndex = 0
int currentFishingRodType = -1
int nextUpdateType = 0
ObjectReference fishingRodActivator = None
ccBGSSSE001_FishingActScript currentFishingSupplies
ccBGSSSE001_FishingActScript lastFishingSupplies
bool debugEnabled = False
bool forcedRainWeather = False
Weather previousWeather = None

; - Immersive Fishing Variables
Float[] fArrayPosition
Float[] fArrayRotation
Float fRightHand
Float fLeftHand
Float fScale
Int iCameraPluginVersion
Bool disablePOV
Bool useVanillaFishing
Bool isFishingFramework
Bool isFancyFishing
Bool isLineAndLure
Bool isFirmament
Bool isRealTutorialMessages
Bool hasWeaponDrawn
Int iTrueDirectionalMovement

; ---------------------

; - Fancy Fishing Variables
GlobalVariable property __FancyFishingVarMinigameType auto
GlobalVariable property __FancyFishingVarAutoReel auto
GlobalVariable property __FancyFishingVarPopReduceChance auto
GlobalVariable property __FancyFishingVarPopReduceChanceFailed auto
GlobalVariable property __FancyFishingVarRodAllowCheckBypass auto
GlobalVariable property __FancyFishingVarChanceJunkBase auto
GlobalVariable property __FancyFishingVarChanceJunkMax auto
GlobalVariable property __FancyFishingVarChanceJunkRareBase auto
GlobalVariable property __FancyFishingVarChanceJunkUncommonBase auto
GlobalVariable property __FancyFishingVarChanceRareBase auto
GlobalVariable property __FancyFishingVarChanceUncommonBase auto
GlobalVariable property __FancyFishingVarPerfectExtraJunkChance auto
GlobalVariable property __FancyFishingVarPerfectExtraJunkUseAltList auto
GlobalVariable property __FancyFishingVarBiteTimeMult auto
GlobalVariable property __FancyFishingVarDoFade auto
GlobalVariable property __FancyFishingVarAllowCameraMovement auto
GlobalVariable property __FancyFishingVarContinueFishing auto
GlobalVariable property __FancyFishingVarAllowEarlyExit auto
GlobalVariable property __FancyFishingVarMappableKeyControls auto
GlobalVariable property __FancyFishingVarKeyExit auto
GlobalVariable property __FancyFishingVarAllowWeapEquip auto
GlobalVariable property __FancyFishingVarTranslateTo auto
GlobalVariable property __FancyFishingVarTranslateToSpeed auto
LeveledItem property __FancyFishingLItemPerfectExtra auto
LeveledItem property __FancyFishingLItemDummyForFanfare auto
__FancyFishingManagerScript property __FancyFishingManagerQuest auto
int minigame_type = 0
bool auto_reel = False
bool disable_fighting = True
int exit_key
bool exit_semaphore
bool allow_restart
; ---------------------

; - Simple Fishing Overhaul Variables 
Idle Property IdleStop_Loose  Auto
Idle Property IdleSearchingChest Auto
Idle Property idlecowerexit Auto
idle property idlecoweringloose auto
GlobalVariable Property AnimatedFishing_Global Auto
GlobalVariable Property RodHeight Auto
GlobalVariable Property BaitReq Auto
GlobalVariable Property FishingCamera Auto
Message Property AnimatedFishing_NoBait Auto
Formlist Property AnimatedFishing_Bait Auto

weapon weapon1
weapon weapon2
Bool WasInThird
; ---------------------

; - Line and Lure Variables
;; More catch perk
Perk Property _LLFP_MoreCatch_Perk01 auto

;; MoreRarityFish perk
GlobalVariable Property _LLFP_CommonFishBonus auto ; Default: .03
GlobalVariable Property _LLFP_UnCommonFishBonus auto; Default: .01

Perk Property _LLFP_MoreRarityFish_Perk01 auto
;; Default values of the following globals related to MoreRarityFish 1 result in a global default of 62% chance of common, 34% uncommon, 4% rare
GlobalVariable Property _LLFP_FishBonusMult01 auto ;  default: 1

Perk Property _LLFP_MoreRarityFish_Perk02 auto
;; Default values of the following globals related to MoreRarityFish 2 result in a global default of 59% chance of common, 36% uncommon, 5% rare
GlobalVariable Property _LLFP_FishBonusMult02 auto ;  default: 2

Perk Property _LLFP_MoreRarityFish_Perk03 auto
;; Default values of the following globals related to MoreRarityFish 3 result in a global default of 56% chance of common, 38% uncommon, 6% rare
GlobalVariable Property _LLFP_FishBonusMult03 auto ;  default: 3

;; MoreRarityJunk perk
GlobalVariable Property _LLFP_CommonJunkBonus auto ; Default: .03
GlobalVariable Property _LLFP_UnCommonJunkBonus auto; Default: .01

Perk Property _LLFP_MoreRarityJunk_Perk01 auto
;; Default values of the following globals related to MoreRarityJunk 1 result in a global default of 62% chance of common, 34% uncommon, 4% rare
GlobalVariable Property _LLFP_JunkBonusMult01 auto ;  default: 1

Perk Property _LLFP_MoreRarityJunk_Perk02 auto
;; Default values of the following globals related to MoreRarityJunk 2 result in a global default of 59% chance of common, 36% uncommon, 5% rare
GlobalVariable Property _LLFP_JunkBonusMult02 auto ;  default: 2

Perk Property _LLFP_MoreRarityJunk_Perk03 auto
;; Default values of the following globals related to MoreRarityJunk 3 result in a global default of 56% chance of common, 38% uncommon, 6% rare
GlobalVariable Property _LLFP_JunkBonusMult03 auto ;  default: 3

;; Fishspell perk
Perk Property _LLFP_FishSpell_Perk01 auto
MagicEffect Property _LLFP_FishSpellEffect auto

;; JunkSpell Perk
Perk Property _LLFP_JunkSpell_Perk01 auto
MagicEffect Property _LLFP_JunkSpellEffect auto

;; Less casting time Perk
Perk Property _LLFP_LessCastingTime_Perk01 auto
GlobalVariable Property _LLFP_CastingTimeRed01 auto ; fishing time reduction. Default = .2
Perk Property _LLFP_LessCastingTime_Perk02 auto
GlobalVariable Property _LLFP_CastingTimeRed02 auto ; fishing time reduction. Default = .4
Perk Property _LLFP_LessCastingTime_Perk03 auto
GlobalVariable Property _LLFP_CastingTimeRed03 auto ; fishing time reduction. Default = .6
GlobalVariable Property _LLFP_SkillAdvanceMult auto
Bool Property FishCaught auto 
float property initTime auto
; ---------------------

; - Fishing Extension Framework Variables
Weapon property ccBGSSSE001_FishingRodImperialWeap auto
Weapon property ccBGSSSE001_FishingRodAlikriWeap auto
Weapon property ccBGSSSE001_FishingRodArgonianWeap auto
Weapon property ccBGSSSE001_FishingRodDwarvenWeap auto

Activator property ccBGSSSE001_FishingRodFXImperial auto
Activator property ccBGSSSE001_FishingRodFXAlikri auto
Activator property ccBGSSSE001_FishingRodFXArgonian auto
Activator property ccBGSSSE001_FishingRodFXDwarven auto

Keyword property FEF_SummonsClear auto
Keyword property FEF_SummonsRain auto

Weather property SkyrimClear auto
{ The weather to force to when wearing equipment that summons clear skies. }

int FEF_CurrentBonusType = -1
Activator FEF_CurrentActivator = None
bool forcedClearWeather = False
; ---------------------

; - Firmament, "Fisherman" bonus
perk property FNS_EXP_Fisherman Auto
float property FISHERMAN_PERK_COMMONFISH_THRESHOLD_ADJUST = 0.25 AutoReadOnly
float property FISHERMAN_PERK_UNCOMMONFISH_THRESHOLD_ADJUST = 0.25 AutoReadOnly
; ---------------------

; - Proper Mod-Added Torch Support Variables
Light playerTorch = none
; ---------------------

;/ 
 / ==========================
 /  LOCKS
 / ==========================
 /;
bool handlingInputOrUpdate = False

;/
 / Tides of Tamriel
 /;
string TIDES_PLUGIN_NAME = "TidesOfTamriel"
string TIDES_NOT_BITING_TEXT = "Fish seem to not be biting at this spot."
bool tidesCast = False          ; this cast was drawn by the plugin
bool tidesNoBite = False        ; nothing bites within the wait limit
float tidesWait = 0.0           ; real seconds until the bite, or the wait limit
float TIDES_HINT_DELAY = 60.0   ; real seconds without a bite before the hint shows
bool tidesHintDue = False       ; the next start update shows the hint, then waits the rest
float tidesWaitLeft = 0.0       ; real seconds of the start wait still to go after the hint

;/
 / Radiant Quests
 /;

ccBGSSSE001_RadiantFishEventListener RadiantFishEventListener
; An event listener that can register with the Fishing System that will get updates when fish and items are caught.

;/ 
 / ==========================
 /  EVENTS
 / ==========================
 /;
 
; ---------- Includes Fancy Fishing changes if installed
; DINO: OnUpdate is responsible for moving through stages of the fishing event
; DINO: modIfied to launch new minigames instead of default behavior when the appropriate global is set
Event OnUpdate()
	; Player input and updates can both change system state, only allow one to run at a time.
	; In terms of UX, it is acceptable if we wait to process this update until the input handling is complete.
	while handlingInputOrUpdate
		Wait(0.25)
	endWhile
	handlingInputOrUpdate = True
	FishingDebug("Got update...")
	If !IsValidUpdateSystemState()
		FishingDebug("System state not valid for updating, exiting.")
		handlingInputOrUpdate = False
		return
	EndIf

	If nextUpdateType == UPDATETYPE_START
		FishingDebug("    ...start")
		; We've waited the initial waiting period after showing
		; the population count. Move on to the catch sequence.
		; ---------- Tides of Tamriel: a minute without a bite: say why, then wait the rest.
		If tidesHintDue
			tidesHintDue = False
			string hint = FishingEnv.GetCastHint()
			TidesTrace("no bite after " + TIDES_HINT_DELAY + " s: " + hint)
			If hint != ""
				Debug.Notification(hint)
			EndIf
			RegisterForSingleUpdate(tidesWaitLeft)
			handlingInputOrUpdate = False
			return
		EndIf
		; ---------- Tides of Tamriel: nothing bit within the wait limit; reel in like an
		; early reel, without touching the population.
		If tidesNoBite
			FishingDebug("    ...no bite within the wait limit")
			TidesTrace("nothing bit, reeling in")
			currentSystemState = SYSTEMSTATE_CATCH_RESOLVE
			Debug.Notification(TIDES_NOT_BITING_TEXT)
			CatchFail(False, False)
		Else
			RegisterForNextUpdate(UPDATETYPE_SEQUENCE)
		EndIf
	ElseIf nextUpdateType == UPDATETYPE_SEQUENCE
		FishingDebug("    ...sequence")
		If !nextCatchData
			FishingDebug("    ...did not have catch data. Abort.")
			CatchFail(False, False)
		EndIf
		If IsFishCatchType(nextCatchData.getCatchType())
			float[] catchSequence = nextCatchData.getCatchSequence()
			If catchSequence
				If currentCatchSequenceIndex > (catchSequence.Length - 1) || catchSequence[currentCatchSequenceIndex] == 0.0
					currentSystemState = SYSTEMSTATE_HOOKED

					FishingDebug("    ...caught a fish!")
					TidesTrace("fish hooked, reel in now")
					PlayHookedFishAnimation()
					If isFancyFishing
						; DINO: launch new minigames or original catch fish prompt, depending on settings
						; DINO: this happens after the nibble sequence for the fish, so before the hook all is the same
						If minigame_type != 0 && auto_reel ; DINO: minigame
							currentSystemState = SYSTEMSTATE_CATCH_RESOLVE
							UnregisterForAllKeys()
							Wait(0.5)
							; if Fancy Fishing was installed midgame and the script wasn't loaded properly
							If __FancyFishingManagerQuest
								__FancyFishingManagerQuest.init_minigame(nextCatchData, self)
							Else
								(Game.GetFormFromFile(0x801, "FancyFishing.esp") as __FancyFishingManagerScript).init_minigame(nextCatchData, self)
							EndIf
						ElseIf auto_reel
							allow_restart = True
							currentSystemState = SYSTEMSTATE_CATCH_RESOLVE
							If (__FancyFishingVarRodAllowCheckBypass.GetValue() > 0) || IsCatchSuccessful()
								CatchSuccess()
							Else
								ccBGSSSE001_fishingLostCatch.Show()
								CatchFail(False, IsFishCatchType(nextCatchData.getCatchType()))
							EndIf
						Else
							ShowCatchPrompt()
							RegisterForNextUpdate(UPDATETYPE_CATCHTIMEOUT)
						EndIf
					Else
						ShowCatchPrompt()
						RegisterForNextUpdate(UPDATETYPE_CATCHTIMEOUT)
					EndIf
				Else
					currentSystemState = SYSTEMSTATE_NIBBLE
					FishingDebug("        ...nibble!")
					PlayNibbleAnimation()
					RegisterForNextUpdate(UPDATETYPE_SEQUENCE)
					currentCatchSequenceIndex += 1
				EndIf
			Else
				FishingDebug("    ...failed to obtain a valid catch sequence. Abort.")
				CatchFail(False, False)
			EndIf
		Else
			currentSystemState = SYSTEMSTATE_HOOKED
			exit_semaphore = True					 
			FishingDebug("            ...caught an object!")
			TidesTrace("object hooked, reel in now")
			ShowCatchPrompt()
			PlayHookedObjectAnimation()
			If isFancyFishing
				; DINO: launch new minigame for junk catch
				If minigame_type != 0 && auto_reel ; DINO: minigame
					currentSystemState = SYSTEMSTATE_CATCH_RESOLVE
					exit_semaphore = True
					UnregisterForAllKeys()
					Wait(0.5)
					; if Fancy Fishing was installed midgame and the script wasn't loaded properly
					If __FancyFishingManagerQuest
						__FancyFishingManagerQuest.init_minigame(nextCatchData, self)
					Else
						(Game.GetFormFromFile(0x801, "FancyFishing.esp") as __FancyFishingManagerScript).init_minigame(nextCatchData, self)
					EndIf
				ElseIf auto_reel
					allow_restart = True
					currentSystemState = SYSTEMSTATE_CATCH_RESOLVE
					If (__FancyFishingVarRodAllowCheckBypass.GetValue() > 0) || IsCatchSuccessful()
						CatchSuccess()
					Else
						ccBGSSSE001_fishingLostCatch.Show()
						CatchFail(False, IsFishCatchType(nextCatchData.getCatchType()))
					EndIf
				Else
					ShowCatchPrompt()
					RegisterForNextUpdate(UPDATETYPE_CATCHTIMEOUT)
				EndIf
			Else
				RegisterForNextUpdate(UPDATETYPE_CATCHTIMEOUT)
			EndIf
		EndIf

	ElseIf nextUpdateType == UPDATETYPE_CATCHTIMEOUT && IsInExitableSystemState()
		allow_restart = True					
		currentSystemState = SYSTEMSTATE_CATCH_RESOLVE
		FishingDebug("        ...catch timeout!")
		TidesTrace("hooked but not reeled in within " + DURATION_CATCHTIMEOUT + " s, catch lost")
		ccBGSSSE001_fishingLostCatch.Show()
		CatchFail(False, IsFishCatchType(nextCatchData.getCatchType()))
	EndIf
	
	handlingInputOrUpdate = False
endEvent

Function OnPlayerHit()
	; Called externally by hit event on player alias.
	DoCleanupTasks()
EndFunction

Function OnPlayerMoveAway()
	; The player moved away from the last used fishing supplies (or was pushed). 
	DoCleanupTasks()
EndFunction

Function OnPlayerInDialogue()
	; Called on entering forced dialogue.
	DoCleanupTasks()
EndFunction

Function DoCleanupTasks()
	If currentSystemState != SYSTEMSTATE_IDLE && IsInExitableSystemState()
		CleanUp(True)
	ElseIf currentSystemState == SYSTEMSTATE_IDLE
		ReturnSurroundingVolumes()
		ResumeFollowerBehavior()
		RestoreWeather()
	EndIf
EndFunction

Function OnFishingTriggerActivated()
	FishingDebug("OnFishingTriggerActivated, currentSystemState " + currentSystemState)
	TidesTrace("reel-line trigger activated, system state " + currentSystemState)
	If currentSystemState == SYSTEMSTATE_FISHING || \
		currentSystemState == SYSTEMSTATE_NIBBLE || \
		currentSystemState == SYSTEMSTATE_HOOKED
		ReelLine()
	ElseIf currentSystemState == SYSTEMSTATE_IDLE
		StartPlayerInteraction(currentFishingSupplies, True)
	EndIf
EndFunction

;/ 
 / ==========================
 /  EVENT REGISTRATION
 / ==========================
 /;

; ---------- Includes Fancy Fishing changes if installed
; DINO: modIfied to add a multiplier to wait time
Function RegisterForNextUpdate(Int aiUpdateType)
    Float fTimeMult = 1
	
	If isFancyFishing
		fTimeMult = __FancyFishingVarBiteTimeMult.GetValue()
	EndIf
	
	nextUpdateType = aiUpdateType
    FishingDebug("Registering for next update...")
    if aiUpdateType == UPDATETYPE_SETQUESTSTAGE
        FishingDebug("    ...set quest stage")
        RegisterForSingleUpdate(0.0100000)
    ElseIf aiUpdateType == UPDATETYPE_START
        FishingDebug("    ...start")
		; Tides of Tamriel: a long wait stops once after a minute to say why fish are slow.
		float startWait = GetInitialWaitingPeriod() * fTimeMult
		If tidesCast && startWait > TIDES_HINT_DELAY + 5.0
			tidesHintDue = True
			tidesWaitLeft = startWait - TIDES_HINT_DELAY
			RegisterForSingleUpdate(TIDES_HINT_DELAY)
		Else
			RegisterForSingleUpdate(startWait)
		EndIf
    ElseIf aiUpdateType == UPDATETYPE_SEQUENCE
        FishingDebug("    ...sequence")
        if nextCatchData && IsFishCatchType(nextCatchData.getCatchType())
            RegisterForSingleUpdate(nextCatchData.getCatchSequence()[currentCatchSequenceIndex] * fTimeMult)
        Else
            RegisterForSingleUpdate(DURATION_JUNKITEMCATCHTIME * fTimeMult)
        EndIf
    ElseIf aiUpdateType == UPDATETYPE_CATCHTIMEOUT
        FishingDebug("    ...catch timeout")
        RegisterForSingleUpdate(DURATION_CATCHTIMEOUT)
    EndIf
EndFunction

Function RegisterForUpdateNextMorning()
	FishingDebug("Fishing Supplies " + self + " RegisterForUpdateNextMorning()")

	float hoursUntilMorning
	If currentGameHour <= GAMETIME_MORNING
		hoursUntilMorning = (GAMETIME_MORNING - currentGameHour)
	Else
		hoursUntilMorning = (24.0 - currentGameHour) + GAMETIME_MORNING
	EndIf
	
	currentFishingSupplies.RegisterForPopulationUpdate(hoursUntilMorning)
EndFunction

;/ 
 / ==========================
 /  LOAD VARIABLES FROM OTHER MODS
 / ==========================
 /;

Function LoadSettings()
	 ; Loads Simple Fishing Overhaul Variables
    if Game.IsPluginInstalled("Simple Fishing Overhaul.esp") && !AnimatedFishing_Global
		AnimatedFishing_Global = Game.GetFormFromFile(0x800, "Simple Fishing Overhaul.esp") as GlobalVariable
        ;RodHeight = Game.GetFormFromFile(0x801, "Simple Fishing Overhaul.esp") as GlobalVariable ; Not used anymore
        BaitReq = Game.GetFormFromFile(0x819, "Simple Fishing Overhaul.esp") as GlobalVariable
        FishingCamera = Game.GetFormFromFile(0x86F, "Simple Fishing Overhaul.esp") as GlobalVariable
        AnimatedFishing_NoBait = Game.GetFormFromFile(0x818, "Simple Fishing Overhaul.esp") as Message
        AnimatedFishing_Bait = Game.GetFormFromFile(0x817, "Simple Fishing Overhaul.esp") as FormList
		IdleStop_Loose = Game.GetForm(0x10D9EE) as Idle
		;IdleSearchingChest = Game.GetFormFromFile(0x817, "Simple Fishing Overhaul.esp") as Idle ; Not used anymore
		;idlecowerexit = Game.GetFormFromFile(0x817, "Simple Fishing Overhaul.esp") as Idle ; Not used anymore
		idlecoweringloose = Game.GetForm(0x0EFC68) as Idle
	EndIf
	
	; Loads Fishing Extension Framework Variables
	isFishingFramework = Game.IsPluginInstalled("ExtendableFishing.esp")
	
	If isFishingFramework && !FEF_SummonsRain
		ccBGSSSE001_FishingRodImperialWeap = Game.GetFormFromFile(0x00084F, "ccbgssse001-fish.esm") as Weapon
		ccBGSSSE001_FishingRodAlikriWeap = Game.GetFormFromFile(0x00084D, "ccbgssse001-fish.esm") as Weapon
		ccBGSSSE001_FishingRodArgonianWeap = Game.GetFormFromFile(0x000850, "ccbgssse001-fish.esm") as Weapon
		ccBGSSSE001_FishingRodDwarvenWeap = Game.GetFormFromFile(0x00084E, "ccbgssse001-fish.esm") as Weapon

		ccBGSSSE001_FishingRodFXImperial = Game.GetFormFromFile(0x000B82, "ccbgssse001-fish.esm") as Activator
		ccBGSSSE001_FishingRodFXAlikri = Game.GetFormFromFile(0x000B81, "ccbgssse001-fish.esm") as Activator
		ccBGSSSE001_FishingRodFXArgonian = Game.GetFormFromFile(0x000B4B, "ccbgssse001-fish.esm") as Activator
		ccBGSSSE001_FishingRodFXDwarven = Game.GetFormFromFile(0x000B83, "ccbgssse001-fish.esm") as Activator

		FEF_SummonsClear = Keyword.GetKeyword("FEF_SummonsClear")
		FEF_SummonsRain = Keyword.GetKeyword("FEF_SummonsRain")

		SkyrimClear = Game.GetForm(0x00081A) as Weather
	EndIf
	
	; Loads Firmament variables
	isFirmament = Game.IsPluginInstalled("FirmamentNewSkills.esp")
	
	If isFirmament && !FNS_EXP_Fisherman
		FNS_EXP_Fisherman = Game.GetFormFromFile(0x021, "FirmamentNewSkills.esp") as Perk
	EndIf
	
	; Loads Fancy Fishing Variables
	isFancyFishing = Game.IsPluginInstalled("FancyFishing.esp")
	
	If isFancyFishing && !__FancyFishingVarAllowWeapEquip
		__FancyFishingVarMinigameType = Game.GetFormFromFile(0x800, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarAutoReel = Game.GetFormFromFile(0x811, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarPopReduceChance = Game.GetFormFromFile(0x820, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarPopReduceChanceFailed = Game.GetFormFromFile(0x832, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarRodAllowCheckBypass = Game.GetFormFromFile(0x812, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarChanceJunkBase = Game.GetFormFromFile(0x821, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarChanceJunkMax = Game.GetFormFromFile(0x823, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarChanceJunkRareBase = Game.GetFormFromFile(0x822, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarChanceJunkUncommonBase = Game.GetFormFromFile(0x825, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarChanceRareBase = Game.GetFormFromFile(0x824, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarChanceUncommonBase = Game.GetFormFromFile(0x826, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarPerfectExtraJunkChance = Game.GetFormFromFile(0x809, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarPerfectExtraJunkUseAltList = Game.GetFormFromFile(0x829, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarBiteTimeMult = Game.GetFormFromFile(0x82F, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarDoFade = Game.GetFormFromFile(0x833, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarAllowCameraMovement = Game.GetFormFromFile(0x835, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarContinueFishing = Game.GetFormFromFile(0x837, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarAllowEarlyExit = Game.GetFormFromFile(0x83F, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarMappableKeyControls = Game.GetFormFromFile(0x838, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarKeyExit = Game.GetFormFromFile(0x83B, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarAllowWeapEquip = Game.GetFormFromFile(0xA46, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarTranslateTo = Game.GetFormFromFile(0x94A, "FancyFishing.esp") as GlobalVariable
		__FancyFishingVarTranslateToSpeed = Game.GetFormFromFile(0x94B, "FancyFishing.esp") as GlobalVariable
		__FancyFishingLItemPerfectExtra = Game.GetFormFromFile(0x828, "FancyFishing.esp") as LeveledItem
		__FancyFishingLItemDummyForFanfare = Game.GetFormFromFile(0x827, "FancyFishing.esp") as LeveledItem
		__FancyFishingManagerQuest = Game.GetFormFromFile(0x801, "FancyFishing.esp") as __FancyFishingManagerScript
	EndIf
	
	; Loads Line and Lure Variables
	isLineAndLure = Game.IsPluginInstalled("LLFP.esp")
	
	If isLineAndLure && !_LLFP_SkillAdvanceMult
		_LLFP_MoreCatch_Perk01 = Game.GetFormFromFile(0x003, "LLFP.esp") as Perk
		_LLFP_CommonFishBonus = Game.GetFormFromFile(0x02F, "LLFP.esp") as GlobalVariable
		_LLFP_UnCommonFishBonus = Game.GetFormFromFile(0x030, "LLFP.esp") as GlobalVariable
		_LLFP_MoreRarityFish_Perk01 = Game.GetFormFromFile(0x02C, "LLFP.esp") as Perk
		_LLFP_FishBonusMult01 = Game.GetFormFromFile(0x029, "LLFP.esp") as GlobalVariable
		_LLFP_MoreRarityFish_Perk02 = Game.GetFormFromFile(0x02D, "LLFP.esp") as Perk
		_LLFP_FishBonusMult02 = Game.GetFormFromFile(0x2A, "LLFP.esp") as GlobalVariable
		_LLFP_MoreRarityFish_Perk03 = Game.GetFormFromFile(0x02E, "LLFP.esp") as Perk
		_LLFP_FishBonusMult03 = Game.GetFormFromFile(0x2B, "LLFP.esp") as GlobalVariable
		_LLFP_CommonJunkBonus = Game.GetFormFromFile(0x00E, "LLFP.esp") as GlobalVariable
		_LLFP_UnCommonJunkBonus = Game.GetFormFromFile(0x00F, "LLFP.esp") as GlobalVariable
		_LLFP_MoreRarityJunk_Perk01 = Game.GetFormFromFile(0x00D, "LLFP.esp") as Perk
		_LLFP_JunkBonusMult01 = Game.GetFormFromFile(0x026, "LLFP.esp") as GlobalVariable
		_LLFP_MoreRarityJunk_Perk02 = Game.GetFormFromFile(0x024, "LLFP.esp") as Perk
		_LLFP_JunkBonusMult02 = Game.GetFormFromFile(0x027, "LLFP.esp") as GlobalVariable
		_LLFP_MoreRarityJunk_Perk03 = Game.GetFormFromFile(0x025, "LLFP.esp") as Perk
		_LLFP_JunkBonusMult03 = Game.GetFormFromFile(0x028, "LLFP.esp") as GlobalVariable
		_LLFP_FishSpell_Perk01 = Game.GetFormFromFile(0x016, "LLFP.esp") as Perk
		_LLFP_FishSpellEffect = Game.GetFormFromFile(0x019, "LLFP.esp") as MagicEffect
		_LLFP_JunkSpell_Perk01 = Game.GetFormFromFile(0x010, "LLFP.esp") as Perk
		_LLFP_JunkSpellEffect = Game.GetFormFromFile(0x011, "LLFP.esp") as MagicEffect
		_LLFP_LessCastingTime_Perk01 = Game.GetFormFromFile(0x01E, "LLFP.esp") as Perk
		_LLFP_CastingTimeRed01 = Game.GetFormFromFile(0x01F, "LLFP.esp") as GlobalVariable
		_LLFP_LessCastingTime_Perk02 = Game.GetFormFromFile(0x020, "LLFP.esp") as Perk
		_LLFP_CastingTimeRed02 = Game.GetFormFromFile(0x022, "LLFP.esp") as GlobalVariable
		_LLFP_LessCastingTime_Perk03 = Game.GetFormFromFile(0x021, "LLFP.esp") as Perk
		_LLFP_CastingTimeRed03 = Game.GetFormFromFile(0x023, "LLFP.esp") as GlobalVariable
		_LLFP_SkillAdvanceMult = Game.GetFormFromFile(0x037, "LLFP.esp") as GlobalVariable
	EndIf
	
	isRealTutorialMessages = Game.IsPluginInstalled("RealTutorials-Fishing.esp")
	iCameraPluginVersion = SKSE.GetPluginVersion("ImprovedCameraSE")
	iTrueDirectionalMovement = SKSE.GetPluginVersion("TrueDirectionalMovement")
EndFunction

;/ 
 / ==========================
 /  FISHING SYSTEM
 / ==========================
 /;

;/ 
 / Start-Up and Interaction
 /;
 
; ---------- Includes Fancy Fishing changes if installed
; DINO: entry point, is called by both base CC fishing init & Fish Anywhere With Water
; DINO: modIfied for Simple Fishing Overhaul compat:
;   - to set RequiredBaitCount (normally 0, set locally to 1 to allow checking & removal of bait if needed)
;   - also grab properties via GetFormFromFile (needed before CheckForBait)
Function StartPlayerInteraction(ccBGSSSE001_FishingActScript akFishingSupplies, Bool abContinueFishing = False)
    FishingDebug("Entered fishing with: " + currentSystemState)
	If currentSystemState != SYSTEMSTATE_IDLE
		TidesTrace("StartPlayerInteraction ignored, system state " + currentSystemState)
		Return
	EndIf
	TidesTrace("StartPlayerInteraction at " + akFishingSupplies + ", continue " + abContinueFishing)
	
	currentSystemState = SYSTEMSTATE_SETTINGUP
    CheckEnableDebug()
    currentFishingSupplies = akFishingSupplies
	; Tides of Tamriel: measure the water at the cast point while the camera and rod set up.
	If SKSE.GetPluginVersion(TIDES_PLUGIN_NAME) >= 0
		FishingEnv.PrepareSpot(akFishingSupplies)
	EndIf
    ResetSystem()
	
    currentFishingRodType = GetCurrentFishingRodType()
    FishingDebug("Current fishing rod type: " + currentFishingRodType as String)

	LoadSettings()
		
	; Is the player jumping, in combat, without bait, etc?
    if !IsFishingAllowed(currentFishingRodType) || !CheckForBait()
        TidesTrace("fishing not allowed (rod " + currentFishingRodType + ") or no bait")
        currentSystemState = SYSTEMSTATE_IDLE
        return 
    EndIf
												 
   ; Retrieve the current game hour now for re-use.
	currentGameHour = GameHour.GetValue()

	; Check and recalculate the fish population, if necessary.
	RecalculateFishPopulation()

	TryToApplyRainWeather()

	Fish(abContinueFishing)
EndFunction

Function RecalculateFishPopulation()
	int basePopulation = 0
	int morningEveningBonus = 0
	bool shouldSetPopulation = False

	; if these fishing supplies haven't been used recently, recalculate the base population.
	If !currentFishingSupplies.GetCalculatedPopulationRecently()
		currentFishingSupplies.SetCalculatedPopulationRecently(True)
		RegisterForUpdateNextMorning()
		shouldSetPopulation = True
		basePopulation = GetFishBasePopulation()
	Else
		basePopulation = currentFishingSupplies.GetCurrentFishPopulation()
	EndIf

	; if it wasn't morning or evening before, but it is morning or evening now, grant a population bonus.
	If !currentFishingSupplies.GetWasMorningEvening() && GetIsMorningEvening()
		currentFishingSupplies.SetWasMorningEvening(True)
		shouldSetPopulation = True
		morningEveningBonus = GetFishPopulationMorningEveningBonus()
	EndIf

	If shouldSetPopulation
		FishingDebug("Setting population with basePopulation " + basePopulation + " and morningEveningBonus " + morningEveningBonus)
		currentFishingSupplies.SetFishPopulation(basePopulation + morningEveningBonus)
	EndIf
EndFunction


; ---------- Includes Fancy Fishing changes if installed																				 
; DINO: Function called by StartPlayerInteraction to initiate the fishing process
; DINO: edited to allow switching to alternate minigames depending on global variable setting
; and to register for keystroke which will allow exiting early using the key used to exit the minigame
Function Fish(bool abContinueFishing = False)
	If isFancyFishing																													  
		; DINO: retrieve setting for minigame style (recorded this early for purposes of skipping incorrect tutorial messages)
		minigame_type = __FancyFishingVarMinigameType.GetValueInt()
		auto_reel = (__FancyFishingVarAutoReel.GetValue() > 0)	
	EndIf	
	
	currentFishingSupplies.UpdateFish()
	DialogueQuest.StartUpdating()
	
	; Camera and Player Setup
	SetupCameraAndPosition(abContinueFishing)

	If useVanillaFishing
		fishingRodActivator = PlaceFishingRodActivator(currentFishingRodType)
		FishingDebug("Placing fishing rod activator " + fishingRodActivator)
		; Give the fishing rod activator time to load the behavior graph and then move into position.
		Wait(DURATION_RODLOADTIME)
		fishingRodActivator.TranslateToRef(currentFishingSupplies.GetFishingMarker(), 2000.0, 2000.0)
	EndIf
	
	; Set the fish population to show and show the reel line prompt.
	If useVanillaFishing
		SetVisualPopulation()
	EndIf
	
	If isFancyFishing	
		If !auto_reel ; DINO: skip tutorial messages when automatically reeling
			ShowFishingTutorial()
	 
			ShowReelLinePrompt()
		EndIf
		If minigame_type != 0 && __FancyFishingVarAllowEarlyExit.GetValue() > 0 ; DINO: allow exiting with minigame controls if enabled
			If __FancyFishingVarMappableKeyControls.GetValue() > 0
				exit_key = __FancyFishingVarKeyExit.GetValueInt()
			Else
				exit_key = 15 ; tab
			EndIf
			exit_semaphore = False
			RegisterForKey(exit_key)
			RegisterForControl("Pause")
		EndIf
		allow_restart = False
	Else
		; Show the tutorial, if the player has never fished before.
		ShowFishingTutorial()
		
		ShowReelLinePrompt()
	EndIf	 

	; Determine what the player will catch
	nextCatchData = GetNextCatchData()

	FishingDebug("Catch data for next catch")
	FishingDebug("  === Catch: " + nextCatchData.getCaughtObject())
	FishingDebug("  === Catch Type: " + nextCatchData.getCatchType())

	; Begin Fishing
	; ---------- Includes Line and Lure changes if installed
	;; LLFP ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	PlayCastAnimation()

	If isLineAndLure
		If(PlayerRef.HasPerk(_LLFP_LessCastingTime_Perk03))
			Wait(DURATION_CAST - _LLFP_CastingTimeRed03.GetValue() * DURATION_CAST)
		ElseIf(PlayerRef.HasPerk(_LLFP_LessCastingTime_Perk02))
			Wait(DURATION_CAST - _LLFP_CastingTimeRed02.GetValue() * DURATION_CAST)
		ElseIf(PlayerRef.HasPerk(_LLFP_LessCastingTime_Perk01))
			Wait(DURATION_CAST - _LLFP_CastingTimeRed01.GetValue() * DURATION_CAST)
		Else
			If !hasWeaponDrawn
				Wait(DURATION_CAST)
			EndIf
		EndIf
	Else
		If !hasWeaponDrawn
			Wait(DURATION_CAST)
		EndIf
	EndIf
	
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	; Failsafe
	PlayVisualPopulationAnimation()

	RegisterForNextUpdate(UPDATETYPE_START)
	currentSystemState = SYSTEMSTATE_FISHING
EndFunction

; From Fancy Fishing:
; DINO: key listener events which allow early exit.
Event OnControlDown(string control)
    if control == "Pause"
        do_early_exit()
    EndIf
endEvent

Event OnKeyDown(int KeyCode)
    if KeyCode == exit_key
        do_early_exit()
    EndIf
endEvent

; DINO: exit early and fail the catch 
Function do_early_exit()
    if exit_semaphore ; avoid entering this Function twice
        return
    EndIf

    if currentSystemState == SYSTEMSTATE_NIBBLE
        exit_semaphore = True
        currentSystemState = SYSTEMSTATE_CATCH_RESOLVE
        ccBGSSSE001_fishingEarlyReelNibble.Show()
        CatchFail(False, True)
    ElseIf currentSystemState == SYSTEMSTATE_FISHING
        exit_semaphore = True
        currentSystemState = SYSTEMSTATE_CATCH_RESOLVE
        ccBGSSSE001_fishingEarlyReel.Show()
        CatchFail(False, False)
    EndIf

    if exit_semaphore
        UnregisterForAllKeys()
    EndIf
EndFunction

; GP - if Fancy Fishing is installed, roll for reduce population chance, otherwise always return True.
; DINO: reduction chance helper
bool Function should_reduce_pop(bool catch_failed)
    if isFancyFishing
		float reduce_chance
		If catch_failed
			reduce_chance = __FancyFishingVarPopReduceChanceFailed.GetValue()
		Else
			reduce_chance = __FancyFishingVarPopReduceChance.GetValue()
		EndIf
		return (reduce_chance >= 1.0) || ((reduce_chance > 0) && (reduce_chance > RandomFloat()))
	Else
		Return True
	EndIf
EndFunction

; From Fancy Fishing:
; DINO: new Function for minigames to report result
; DINO: not checking handlingInputOrUpdate here because this Function will be called once only.
bool catch_was_perfect
Function reel_line_known_result(bool success, bool terminated_early, bool perfect, bool is_fish)
    handlingInputOrUpdate = True
    currentSystemState = self.SYSTEMSTATE_CATCH_RESOLVE
    catch_was_perfect = perfect
    if success
        allow_restart = True
        CatchSuccess()
    ElseIf terminated_early
        allow_restart = False
        ccBGSSSE001_fishingLostCatch.Show()
        CatchFail(False, is_fish)
    Else
        allow_restart = True
        ccBGSSSE001_fishingLostCatch.Show()
        CatchFail(False, is_fish)
    EndIf
    catch_was_perfect = False ; DINO: reset, to avoid impacting things if this Function is called from Elsewhere
    handlingInputOrUpdate = False
EndFunction

Function SetVisualPopulation()
    Int currentPopulation = currentFishingSupplies.GetCurrentFishPopulation()
    FishingDebug("Current population: " + currentPopulation)
    if currentPopulation >= POPULATION_COUNT_FULL
        FishingDebug("Setting full population animation var")
        fishingRodActivator.SetAnimationVariableFloat(POPULATION_ANIMVAR, POPULATION_TYPE_FULL)
    ElseIf currentPopulation > 0
        FishingDebug("Setting sparse population animation var")
        fishingRodActivator.SetAnimationVariableFloat(POPULATION_ANIMVAR, POPULATION_TYPE_SPARSE)
    Else
		FishingDebug("Setting empty population animation var")
		fishingRodActivator.SetAnimationVariableFloat(POPULATION_ANIMVAR, POPULATION_TYPE_EMPTY)
    EndIf
EndFunction

Function ShowFishingTutorial()
	If ccBGSSSE001_FishingTutorialDisplayed.GetValueInt() == 0
		ccBGSSSE001_FishingTutorialDisplayed.SetValueInt(1)
		
		If isRealTutorialMessages
			PO3_SKSEFunctions.ShowTutorialMessage(ccBGSSSE001_FishingTutorial)
		Else
			ccBGSSSE001_FishingTutorial.Show()
		EndIf
	EndIf
EndFunction

Function ShowReelLinePrompt()
	If ccBGSSSE001_ShowedReelPromptThisSession.GetValueInt() == 0
		ccBGSSSE001_ShowedReelPromptThisSession.SetValueInt(1)
		Message.ResetHelpMessage("Activate")
		ccBGSSSE001_ReelLinePrompt.ShowAsHelpMessage("Activate", 5, 30, 1)
	EndIf
EndFunction

Function ShowCatchPrompt()
	If ccBGSSSE001_ShowedCatchPromptThisSession.GetValueInt() == 0
		ccBGSSSE001_ShowedCatchPromptThisSession.SetValueInt(1)
		Message.ResetHelpMessage("Activate")
		ccBGSSSE001_CatchPrompt.ShowAsHelpMessage("Activate", 5, 30, 1)
	EndIf
EndFunction

Function ReturnSurroundingVolumes()
	ObjectReference returnRef = ReelLineRef.GetLinkedRef()
	ReelLineRef.MoveTo(returnRef)
	MoveDetectRef.MoveTo(returnRef)
	ccBGSSSE001_NavBlockerRef.MoveTo(returnRef)
EndFunction

; ---------- Includes Fancy Fishing changes if installed
; DINO: modIfied to enable configuration of junk base & max chances by global variable																					  
ccBGSSSE001_CatchData Function GetNextCatchData()
	FormList catchDataList
	ccBGSSSE001_CatchData catchData
	
	float catchChanceFish = BASE_CATCH_THRESHOLD_IS_FISH * GetFishCatchThresholdModifier() * GetFishPopulationJunkModifier()
	
	If isFancyFishing
		catchChanceFish = __FancyFishingVarChanceJunkBase.GetValue() * GetFishCatchThresholdModifier() * GetFishPopulationJunkModifier()
		float max_junk_chance = __FancyFishingVarChanceJunkMax.GetValue()
		If catchChanceFish > max_junk_chance
			catchChanceFish = max_junk_chance
		EndIf
	EndIf
	
	; ---------- Includes Line and Lure changes if installed
	;; LLFP ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	; ModIfied which list searches depending on spells active (prioritary) and rolls results (secondary). This is og code modIfied
	; Quest results override normal catch results
	;; LLFP: Unless you have spells active
	If currentFishingSupplies.CanCatchQuestItem() && (!isLineAndLure || (!PlayerRef.HasMagicEffect(_LLFP_FishSpellEffect) && !PlayerRef.HasMagicEffect(_LLFP_JunkSpellEffect)))
		isQuestItemCatch = True

		; Roll for result
		FormList myQuestCatchDataList = currentFishingSupplies.myQuestCatchDataList
		int resultRoll = RandomInt(0, myQuestCatchDataList.GetSize() - 1)
		FishingDebug("Result roll " + resultRoll + " from myQuestCatchDataList " + myQuestCatchDataList)
		TidesTrace("quest catch at " + currentFishingSupplies + ", vanilla wait")

		return myQuestCatchDataList.GetAt(resultRoll) as ccBGSSSE001_CatchData
	EndIf
	
	; Roll for fish or junk
	float catchTypeRoll = 1.0 - RandomFloat()
	FishingDebug("Catch Type Roll: " + catchTypeRoll)

	; if the player has never caught anything before, they always catch a fish first.
	If !PlayerHasCaughtFishBefore()
		catchTypeRoll = catchChanceFish
	EndIf
	
	; ---------- Includes Fishing Extension Framework changes if installed
	;; FEF
	int biomecheck
	int biomeraincheck
	
	If isFishingFramework
		FEFBiomeHolderScript FEFCurrentFishingBiome = currentFishingSupplies as FEFBiomeHolderScript
		
		If FEFCurrentFishingBiome
			biomecheck = FEFCurrentFishingBiome.BiomeNormalFormList.GetSize()
			biomeraincheck = FEFCurrentFishingBiome.BiomeRainFormList.GetSize()
		EndIf
	EndIf

	; ---------- Tides of Tamriel
	If UseTidesCast(biomecheck > 0 || biomeraincheck > 0)
		return GetTidesCatchData()
	EndIf

	; ---------- Includes Line and Lure changes if installed
	;; LLFP
	If isLineAndLure 
		If PlayerRef.HasMagicEffect(_LLFP_FishSpellEffect) ; Fish Spell active
			int biomeType = currentFishingSupplies.BiomeType
			
			If biomeType == BIOME_TYPE_STREAM
				If GetInRain()
					catchDataList = ccBGSSSE001_FishCatchDataListTemperateStreamRain
				Else
					catchDataList = ccBGSSSE001_FishCatchDataListTemperateStreamClear
				EndIf
			ElseIf biomeType == BIOME_TYPE_LAKE
				If GetInRain()
					catchDataList = ccBGSSSE001_FishCatchDataListTemperateLakeRain
				Else
					catchDataList = ccBGSSSE001_FishCatchDataListTemperateLakeClear
				EndIf
			ElseIf biomeType == BIOME_TYPE_ARCTIC
				catchDataList = ccBGSSSE001_FishCatchDataListArctic
			ElseIf biomeType == BIOME_TYPE_CAVE
				catchDataList = ccBGSSSE001_FishCatchDataListCave
			EndIf
			
			;; FEF
			If biomecheck > 0 || biomeraincheck > 0
				FEFBiomeHolderScript FEFCurrentFishingBiome = currentFishingSupplies as FEFBiomeHolderScript
				
				If GetInRain() && biomeraincheck > 0
					catchDataList = FEFCurrentFishingBiome.BiomeRainFormList
				Else
					catchDataList = FEFCurrentFishingBiome.BiomeNormalFormList
				EndIf
			EndIf
			
			catchData = GetNextFishCatchData(catchDataList)
			FishCaught = True
		ElseIf PlayerRef.HasMagicEffect(_LLFP_JunkSpellEffect) ;; Junk spell active
			catchData = GetNextJunkCatchData(GetJunkCatchDataList())
			FishCaught = False
		Else ; Vanilla check
			If catchTypeRoll >= catchChanceFish
				; Fish Result
				int biomeType = currentFishingSupplies.BiomeType
				
				If biomeType == BIOME_TYPE_STREAM
					If GetInRain()
						catchDataList = ccBGSSSE001_FishCatchDataListTemperateStreamRain
					Else
						catchDataList = ccBGSSSE001_FishCatchDataListTemperateStreamClear
					EndIf
				ElseIf biomeType == BIOME_TYPE_LAKE
					If GetInRain()
						catchDataList = ccBGSSSE001_FishCatchDataListTemperateLakeRain
					Else
						catchDataList = ccBGSSSE001_FishCatchDataListTemperateLakeClear
					EndIf
				ElseIf biomeType == BIOME_TYPE_ARCTIC
					catchDataList = ccBGSSSE001_FishCatchDataListArctic
				ElseIf biomeType == BIOME_TYPE_CAVE
					catchDataList = ccBGSSSE001_FishCatchDataListCave
				EndIf
				
				;; FEF
				If biomecheck > 0 || biomeraincheck > 0
					FEFBiomeHolderScript FEFCurrentFishingBiome = currentFishingSupplies as FEFBiomeHolderScript
					
					If GetInRain() && biomeraincheck > 0
						catchDataList = FEFCurrentFishingBiome.BiomeRainFormList
					Else
						catchDataList = FEFCurrentFishingBiome.BiomeNormalFormList
					EndIf
				EndIf

				catchData = GetNextFishCatchData(catchDataList)
				FishCaught = True
			Else
				; Junk result
				catchData = GetNextJunkCatchData(GetJunkCatchDataList())
				FishCaught = False
			EndIf
		EndIf
	Else
		; Vanilla check
		If catchTypeRoll >= catchChanceFish
			; Fish Result
			int biomeType = currentFishingSupplies.BiomeType
			
			If biomeType == BIOME_TYPE_STREAM
				If GetInRain()
					catchDataList = ccBGSSSE001_FishCatchDataListTemperateStreamRain
				Else
					catchDataList = ccBGSSSE001_FishCatchDataListTemperateStreamClear
				EndIf

			ElseIf biomeType == BIOME_TYPE_LAKE
				If GetInRain()
					catchDataList = ccBGSSSE001_FishCatchDataListTemperateLakeRain
				Else
					catchDataList = ccBGSSSE001_FishCatchDataListTemperateLakeClear
				EndIf
			ElseIf biomeType == BIOME_TYPE_ARCTIC
				catchDataList = ccBGSSSE001_FishCatchDataListArctic

			ElseIf biomeType == BIOME_TYPE_CAVE
				catchDataList = ccBGSSSE001_FishCatchDataListCave
			EndIf
			
			;; FEF
			If biomecheck > 0 || biomeraincheck > 0
				FEFBiomeHolderScript FEFCurrentFishingBiome = currentFishingSupplies as FEFBiomeHolderScript
				
				If GetInRain() && biomeraincheck > 0
					catchDataList = FEFCurrentFishingBiome.BiomeRainFormList
				Else
					catchDataList = FEFCurrentFishingBiome.BiomeNormalFormList
				EndIf
			EndIf
			
			catchData = GetNextFishCatchData(catchDataList)
			FishCaught = True
		Else	; Junk result
			catchData = GetNextJunkCatchData(GetJunkCatchDataList())
			FishCaught = False
		EndIf
	EndIf
	
	; if this was a one-time-only catch, check to see if it is in the caught list.
	; if it has already been caught, search the list this CatchData came from
	; for a dIfferent item that isn't one-time-only or hasn't already been caught.
	If catchData.isOneTimeCatch && ccBGSSSE001_OneTimeCaughtList.Find(catchData) > -1
		catchData = FindAllowedCatchDataInList(nextCatchDataSourceList)
	EndIf

	return catchData
EndFunction

; ---------- Tides of Tamriel
; The plugin draws the cast, except on the first catch ever (vanilla guarantees a fish),
; with a Line and Lure spell active (it forces fish or junk), and at a Fishing Extension
; Framework custom biome, whose catch lists have no species profiles.
bool Function UseTidesCast(bool abCustomBiome)
	If SKSE.GetPluginVersion(TIDES_PLUGIN_NAME) < 0
		TidesTrace("plugin not loaded, vanilla cast")
		return False
	EndIf
	If !PlayerHasCaughtFishBefore()
		TidesTrace("first catch ever, vanilla cast (always a fish)")
		return False
	EndIf
	If abCustomBiome
		TidesTrace("Fishing Extension Framework custom biome, vanilla cast")
		return False
	EndIf
	If isLineAndLure && (PlayerRef.HasMagicEffect(_LLFP_FishSpellEffect) || PlayerRef.HasMagicEffect(_LLFP_JunkSpellEffect))
		TidesTrace("Line and Lure spell active, vanilla cast")
		return False
	EndIf
	return True
EndFunction

; Papyrus log lines from this mod start with [TidesOfTamriel]; the plugin logs every factor
; of a cast to SKSE\TidesOfTamriel.log. The plugin's papyrusTrace setting turns them off;
; without the plugin they stay on, so "plugin not loaded" still shows.
Function TidesTrace(string asMessage)
	If SKSE.GetPluginVersion(TIDES_PLUGIN_NAME) >= 0 && !FishingEnv.IsPapyrusTrace()
		return
	EndIf
	Debug.Trace("[TidesOfTamriel] " + asMessage)
EndFunction

; Draws the wait and the catch from the plugin's bite rates. Junk still comes from the
; spot's junk list. With no bite, a junk record stands in so the rest of the system has
; catch data; OnUpdate ends the cast before it is used.
ccBGSSSE001_CatchData Function GetTidesCatchData()
	int biomeType = currentFishingSupplies.BiomeType
	bool raining = GetInRain()
	int population = currentFishingSupplies.GetCurrentFishPopulation()
	TidesTrace("cast at " + currentFishingSupplies + ": biome " + biomeType + ", rain " + raining + ", rod " + \
		currentFishingRodType + ", population " + population)

	float wait = FishingEnv.StartCast(currentFishingSupplies, biomeType, raining, currentFishingRodType, population)
	tidesCast = True

	If wait < 0.0
		tidesNoBite = True
		tidesWait = FishingEnv.GetWaitLimit()
		TidesTrace("no bite within the wait limit of " + tidesWait + " s")
		FishCaught = False
		return GetNextJunkCatchData(GetJunkCatchDataList())
	EndIf

	tidesWait = wait
	ccBGSSSE001_CatchData catchData = FishingEnv.GetCastCatch() as ccBGSSSE001_CatchData

	; A one-time catch already caught becomes junk; fish are never one-time in vanilla.
	If catchData && !(catchData.isOneTimeCatch && ccBGSSSE001_OneTimeCaughtList.Find(catchData) > -1)
		FishCaught = True
		lastCatchWasRare = FishingEnv.IsCastRare()
		nextCatchDataSourceList = None
		If lastCatchWasRare
			TidesTrace("bite after " + wait + " s: " + TidesCatchName(catchData) + ", rare")
		Else
			TidesTrace("bite after " + wait + " s: " + TidesCatchName(catchData))
		EndIf
		return catchData
	EndIf

	FishCaught = False
	catchData = GetNextJunkCatchData(GetJunkCatchDataList())
	TidesTrace("bite after " + wait + " s: junk, " + TidesCatchName(catchData))
	return catchData
EndFunction

string Function TidesCatchName(ccBGSSSE001_CatchData akCatchData)
	If !akCatchData
		return "none"
	EndIf
	Form caught = akCatchData.getCaughtObject()
	If caught
		return caught.GetName() + " (" + akCatchData + ")"
	EndIf
	return "" + akCatchData
EndFunction

FormList Function GetJunkCatchDataList()
	FormList overrideJunkList = currentFishingSupplies.myOverrideJunkCatchDataList
	If overrideJunkList
		return overrideJunkList
	Else
		return ccBGSSSE001_JunkCatchDataListDefault
	EndIf
EndFunction

ccBGSSSE001_CatchData Function FindAllowedCatchDataInList(FormList akCatchDataList)
	; Search the list top-to-bottom for Catch Data that is either not-one-time-only,
	; or one-time-only but hasn't been caught yet. This will return a non-random result,
	; so this means we can weight the most desirable, one-time catches to the top,
	; and push the non-exclusive results to the bottom. This also has the side-effect
	; of increasing the likelihood that a one-time catch that you haven't caught yet
	; will be caught as more things in the list have been caught, which will trigger
	; this search.

	; The list is required to have at least one Catch Data that is not a one-time-only catch.

	int size = akCatchDataList.GetSize()
	int i = 0
	while i < size
		ccBGSSSE001_CatchData catchData = akCatchDataList.GetAt(i) as ccBGSSSE001_CatchData
		If !catchData.isOneTimeCatch || (catchData.isOneTimeCatch && ccBGSSSE001_OneTimeCaughtList.Find(catchData) == -1)
			return catchData
		EndIf

		i += 1
	endWhile

	; This should not happen.
	FishingDebug("There were no allowed CatchData in list " + akCatchDataList + ", a non-exclusive result should be added!")
	return None
EndFunction

; ---------- Includes Fancy Fishing changes if installed
; DINO: modIfied to control rarity chance by global variable
ccBGSSSE001_CatchData Function GetNextFishCatchData(FormList akCatchDataList)
				   
	ccBGSSSE001_CatchData catchData
	int rarityListIndex
	int sizeListIndex

	;/
	 / Fish Catch Data have sublists broken down by rarity, and then by size.
	 /;

	; 1 - RARITY
	; Roll for common, uncommon, or rare result
	float rarityRoll = RandomFloat()
	FishingDebug("Rarity Roll: " + rarityRoll)

	float catchThresholdCommonFish = BASE_CATCH_THRESHOLD_COMMONFISH
	float catchThresholdUncommonFish = BASE_CATCH_THRESHOLD_UNCOMMONFISH
	
	If isFancyFishing
		catchThresholdUncommonFish = __FancyFishingVarChanceRareBase.GetValue()
		catchThresholdCommonFish = catchThresholdUncommonFish + __FancyFishingVarChanceUncommonBase.GetValue()
	EndIf	
	
	; if the player is using a special fishing rod for fish, grant a bonus to rarity.
	If currentFishingRodType == RODTYPE_ALIKRI || currentFishingRodType == RODTYPE_ARGONIAN
		catchThresholdCommonFish += SPECIAL_FISH_RODS_COMMONFISH_THRESHOLD_ADJUST
		catchThresholdUncommonFish += SPECIAL_FISH_RODS_UNCOMMONFISH_THRESHOLD_ADJUST
	EndIf

	; if it is morning or evening, grant a bonus to rarity.
	If GetIsMorningEvening()
		catchThresholdCommonFish += MORNING_EVENING_COMMONFISH_THRESHOLD_ADJUST
		catchThresholdUncommonFish += MORNING_EVENING_UNCOMMONFISH_THRESHOLD_ADJUST
	EndIf
	
	; ---------- Includes The Firmament changes if installed
	If isFirmament
		if PlayerRef.HasPerk(FNS_EXP_Fisherman)
			catchThresholdCommonFish += FISHERMAN_PERK_COMMONFISH_THRESHOLD_ADJUST
			catchThresholdUncommonFish += FISHERMAN_PERK_UNCOMMONFISH_THRESHOLD_ADJUST
		endif
	EndIf

	; ---------- Includes Line and Lure changes if installed
	;; LLFP ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	; More Fish perk modifies the chances of getting rarer Fish .The idea is to lower common and increase uncommon and rare
	; Debug.Notification("catchThresholdCommonFish before perk = " + catchThresholdCommonFish)
	; Debug.Notification("catchThresholdUnCommonFish before perk = " + catchThresholdUnCommonFish)

	If isLineAndLure
		float CurrentFishBonusMult

		If PlayerRef.HasPerk(_LLFP_MoreRarityFish_Perk03)
			CurrentFishBonusMult =_LLFP_FishBonusMult03.GetValue()
		ElseIf PlayerRef.HasPerk(_LLFP_MoreRarityFish_Perk02)
			CurrentFishBonusMult =_LLFP_FishBonusMult02.GetValue()
		ElseIf PlayerRef.HasPerk(_LLFP_MoreRarityFish_Perk01)
			CurrentFishBonusMult =_LLFP_FishBonusMult01.GetValue()
		EndIf

		;Debug.Notification("CurrentFishBonusMult =  " + CurrentFishBonusMult)
		;; Multiply bonus depending on perk
		
		float CurrentCommonFishBonus = _LLFP_CommonFishBonus.GetValue() * CurrentFishBonusMult
		float CurrentUnCommonFishBonus = _LLFP_UnCommonFishBonus.GetValue() * CurrentFishBonusMult

		; Sum it to vanilla base threshold
		catchThresholdCommonFish += CurrentCommonFishBonus
		catchThresholdUncommonFish += CurrentUnCommonFishBonus
		; Debug.Notification("catchThresholdCommonFish after perk = " + catchThresholdCommonFish)
		; Debug.Notification("catchThresholdUnCommonFish after perk = " + catchThresholdUnCommonFish)
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	EndIf
	
	If rarityRoll >= catchThresholdCommonFish
		rarityListIndex = RARITY_LIST_COMMON_INDEX
	ElseIf rarityRoll >= catchThresholdUncommonFish
		rarityListIndex = RARITY_LIST_UNCOMMON_INDEX
	Else
		rarityListIndex = RARITY_LIST_RARE_INDEX
	EndIf

	FormList raritySubList = akCatchDataList.GetAt(rarityListIndex) as FormList

	; 2 - SIZE
	; Roll for Small or Large catch. Rod affects results.
	float catchChanceSmallFish = BASE_CATCH_THRESHOLD_SMALL * GetSmallCatchThresholdModifier()

	float sizeRoll = RandomFloat()
	FishingDebug("Size Roll: " + sizeRoll)

	If sizeRoll >= catchChanceSmallFish
		sizeListIndex = SIZE_LIST_SMALLFISH_INDEX
	Else
		sizeListIndex = SIZE_LIST_LARGEFISH_INDEX
	EndIf

	FormList sizeSubList = raritySubList.GetAt(sizeListIndex) as FormList

	; 3 - RESULT
	; Roll for final result
	; The result list for this size could be empty, so, check for that first.
	int sizeSubListSize = sizeSubList.GetSize()
	If sizeSubListSize > 0
		int resultRoll = RandomInt(0, sizeSubListSize - 1)
		FishingDebug("Result Roll: " + resultRoll)

		catchData = sizeSubList.GetAt(resultRoll) as ccBGSSSE001_CatchData
		FishingDebug("Catch Data: " + catchData)
	Else
		; There weren't any fish in this size sublist, so, roll
		; on the junk list instead.

		return GetNextJunkCatchData(GetJunkCatchDataList())
	EndIf

	; Store if this was a rare catch, so we can play special fanfare later.
	If rarityListIndex == RARITY_LIST_RARE_INDEX
		lastCatchWasRare = True
	EndIf

	; Store the source list of this catch data, in case we need to remove it
	; from the list later (for one-time-only catches)
	nextCatchDataSourceList = sizeSubList

	return catchData
EndFunction
 
; ---------- Includes Fancy Fishing changes if installed
; DINO: modIfied to control rarity chance by global variable															 
ccBGSSSE001_CatchData Function GetNextJunkCatchData(FormList akCatchDataList)
	ccBGSSSE001_CatchData catchData
	int rarityListIndex

	;/
	 / Junk Catch Data have sublists broken down by rarity.
	 /;

	 ; 1 - RARITY
	; Roll for common, uncommon, or rare result
	float rarityRoll = RandomFloat()
	FishingDebug("Rarity Roll: " + rarityRoll)

	float catchThresholdCommonJunk = BASE_CATCH_THRESHOLD_COMMONJUNK
	float catchThresholdUncommonJunk = BASE_CATCH_THRESHOLD_UNCOMMONJUNK
	
	If isFancyFishing
		catchThresholdUncommonJunk = __FancyFishingVarChanceJunkRareBase.GetValue()
		catchThresholdCommonJunk = catchThresholdUncommonJunk + __FancyFishingVarChanceJunkUncommonBase.GetValue()
	EndIf
	
	; if the player is using a special fishing rod for junk, grant a bonus to rarity.
	If currentFishingRodType == RODTYPE_DWARVEN
		catchThresholdCommonJunk += SPECIAL_JUNK_RODS_COMMONJUNK_THRESHOLD_ADJUST
		catchThresholdUncommonJunk += SPECIAL_JUNK_RODS_UNCOMMONJUNK_THRESHOLD_ADJUST
	EndIf
	
	; ---------- Includes Line and Lure changes if installed																		  
	;; LLFP ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	; More junk perk modifies the chances of getting rarer junk .The idea is to lower common and increase uncommon and rare
	; Debug.Notification("catchThresholdCommonJunk before perk = " + catchThresholdCommonJunk)
	; Debug.Notification("catchThresholdUnCommonJunk before perk = " + catchThresholdUnCommonJunk)
	If isLineAndLure
		float CurrentJunkBonusMult

		If PlayerRef.HasPerk(_LLFP_MoreRarityJunk_Perk03)
			CurrentJunkBonusMult =_LLFP_JunkBonusMult03.GetValue()
		ElseIf PlayerRef.HasPerk(_LLFP_MoreRarityJunk_Perk02)
			CurrentJunkBonusMult =_LLFP_JunkBonusMult02.GetValue()
		ElseIf PlayerRef.HasPerk(_LLFP_MoreRarityJunk_Perk01)
			CurrentJunkBonusMult =_LLFP_JunkBonusMult01.GetValue()
		EndIf

		; Debug.Notification("CurrentJunkBonusMult =  " + CurrentJunkBonusMult)
		;; Multiply bonus depending on perk
		
		float CurrentCommonJunkBonus = _LLFP_CommonJunkBonus.GetValue() * CurrentJunkBonusMult
		float CurrentUnCommonJunkBonus = _LLFP_UnCommonJunkBonus.GetValue() * CurrentJunkBonusMult

		; Sum it to vanilla base threshold
		catchThresholdCommonJunk += CurrentCommonJunkBonus
		catchThresholdUncommonJunk += CurrentUnCommonJunkBonus
		; Debug.Notification("catchThresholdCommonJunk after perk = " + catchThresholdCommonJunk)
		; Debug.Notification("catchThresholdUnCommonJunk after perk = " + catchThresholdUnCommonJunk)
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;																					   
	EndIf																							   

	If rarityRoll >= catchThresholdCommonJunk
		rarityListIndex = RARITY_LIST_COMMON_INDEX
	ElseIf rarityRoll >= catchThresholdUncommonJunk
		rarityListIndex = RARITY_LIST_UNCOMMON_INDEX
	Else
		rarityListIndex = RARITY_LIST_RARE_INDEX
	EndIf

	FormList raritySubList = akCatchDataList.GetAt(rarityListIndex) as FormList

	; 2 - RESULT
	; Roll for final result
	int raritySubListSize = raritySubList.GetSize()
	int resultRoll = RandomInt(0, raritySubListSize - 1)
	FishingDebug("Result Roll: " + resultRoll)

	catchData = raritySubList.GetAt(resultRoll) as ccBGSSSE001_CatchData
	FishingDebug("Catch Data: " + catchData)

	; Store if this was a rare catch, so we can play special fanfare later.
	If rarityListIndex == RARITY_LIST_RARE_INDEX
		lastCatchWasRare = True
	EndIf

	; Store the source list of this catch data, in case we need to reference it
	; (for use by one-time-only catches).
	nextCatchDataSourceList = akCatchDataList

	return catchData
EndFunction

; ---------- Includes Fancy Fishing changes if installed
; DINO: edited to allow skipping fade to black
; plus compat:
;   - Simple Fishing Overhaul
;   - Fishing Preview
;   - Proper Mod-Added Torch Support
Function SetupCameraAndPosition(bool abContinueFishing = False)
	If iTrueDirectionalMovement >= 0
		TrueDirectionalMovement.ToggleDisableHeadtracking("Simple Fishing Overhaul.esp", True)
	EndIf
	
	; Check the camera state and store it for later use.
	bool do_fade = True
	bool disable_camera = False
	disable_fighting = True
	useVanillaFishing = False
	disablePOV = True

	If isFancyFishing
		do_fade = __FancyFishingVarDoFade.GetValue() > 0
		disable_camera = __FancyFishingVarAllowCameraMovement.GetValue() == 0
		disable_fighting = __FancyFishingVarAllowWeapEquip.GetValue() == 0	
	EndIf
	
	startedInFirstPerson = PlayerRef.GetAnimationVariableBool("IsFirstPerson")
	
	If iCameraPluginVersion >= 0
		disablePOV = False
	Else
		If startedInFirstPerson && FishingCamera.GetValue() == 2 ; No forced changes, plays vanilla animation
			useVanillaFishing = True
		EndIf
	EndIf

    playerTorch = PlayerRef.GetEquippedObject(0) as Light
    startedWithTorch = playerTorch != none

	while IsPlayerDrawingWeapon()
		; Wait for this animation to end
		Wait(0.25)
	endWhile

	hasWeaponDrawn = PlayerRef.IsWeaponDrawn()
	
	If useVanillaFishing
		If hasWeaponDrawn
			disable_fighting = True
		EndIf
	Else
		If hasWeaponDrawn && iTrueDirectionalMovement >= 0
			disable_fighting = False
		EndIf
	EndIf 
	
	; Player must be able to press the "Reel Line" activator, but nothing Else.
	; If player has weapons drawn and if abFighting = true, player sheathes weapon when calling this function. If using TrueDirectionalMovement and weapons drawn, sets abFighting to False
	Game.DisablePlayerControls(	abMovement = True, \
								abFighting = disable_fighting, \
								abCamSwitch = disablePOV, \
  								abLooking = disable_camera, \
  								abSneaking = True, \
  								abMenu = True, \
  								abActivate = False, \
  								abJournalTabs = True)

	; GP -- Doesn't work very well with Immersive Fishing
	;If !disable_fighting && !hasWeaponDrawn
		;PlayerRef.DrawWeapon()
	;EndIf

	bool resetViewAndPlayerState = True
																			 
	If abContinueFishing
		ObjectReference fishingMarker = currentFishingSupplies.GetFishingMarker()
		; Check to see if the player has moved in any way, pulled out a weapon, etc
		; if not, don't fade to black and move the player.
		If PlayerRef.GetAngleX() == 0.0 && \
		   PlayerRef.GetAngleZ() == fishingMarker.GetAngleZ() && \
		   Math.Floor(PlayerRef.GetPositionX()) == Math.Floor(fishingMarker.GetPositionX()) && \
		   Math.Floor(PlayerRef.GetPositionY()) == Math.Floor(fishingMarker.GetPositionY()) && \
		   startedInFirstPerson && \
		   (!disable_fighting || !hasWeaponDrawn)

		   resetViewAndPlayerState = False
		EndIf
	EndIf
	
	If resetViewAndPlayerState
		If do_fade
            ccBGSSSE001_FadeToBlackImod.ApplyCrossFade(DURATION_FADETOBLACKCROSSFADE)
            Wait(DURATION_FADETOBLACKCROSSFADE - 0.100000)
            ccBGSSSE001_FadeToBlackImod.PopTo(ccBGSSSE001_FadeToBlackHoldImod)
        EndIf

		; === Black out period starts
		ccBGSSSE001_FishingFollowerIdleQuest.Start()

		If disable_fighting && hasWeaponDrawn
			Wait(DURATION_SHEATHEWEAPON)
        EndIf
		
        if startedWithTorch
            PlayerRef.UnequipItemEx(playerTorch, 0)
        EndIf

		;If !startedInFirstPerson
			;Game.ForceFirstPerson()
		;EndIf

		MovePlayerToFishingMarker()
	EndIf
	
	If !useVanillaFishing && hasWeaponDrawn && iTrueDirectionalMovement >= 0 ; makes weapon invisible in hands.
		fRightHand = NetImmerse.GetNodeScale(PlayerRef as ObjectReference, "Weapon", False)
		fLeftHand = NetImmerse.GetNodeScale(PlayerRef as ObjectReference, "Shield", False)
					
		If fRightHand == 0.01
			fRightHand = 1.00
		EndIf
		If fLeftHand == 0.01
			fLeftHand = 1.00
		EndIf
					
		NetImmerse.SetNodeScale(PlayerRef as ObjectReference, "Weapon", 0.0100000, False)
		NetImmerse.SetNodeScale(PlayerRef as ObjectReference, "Shield", 0.0100000, False)
	Else
		hasWeaponDrawn = False
	EndIf
		
	If !do_fade
		Wait(0.3)
	EndIf
	
	MoveDetectRef.IgnoreTriggerEvents()
	ObjectReference fishingMarker = currentFishingSupplies.GetFishingMarker()

	; Move the "Reel Line" activator, navigation blocker, and the movement detector around the player.
	ccBGSSSE001_NavBlockerRef.MoveTo(fishingMarker, abMatchRotation = True)
	ReelLineRef.MoveTo(fishingMarker, abMatchRotation = True)
	MoveDetectRef.MoveTo(fishingMarker, abMatchRotation = True)
	MoveDetectRef.IgnoreTriggerEvents(False)
	
	If resetViewAndPlayerState && do_fade
		; === Black out period ends
		ccBGSSSE001_FadeToBlackHoldImod.PopTo(ccBGSSSE001_FadeToBlackBackImod)
		Wait(DURATION_FADETOBLACKCROSSFADE - 0.1)
	EndIf
EndFunction

; From Fancy Fishing:
; DINO: edited to replace MoveTo with TranslateTo -- does this prevent fading in VR?
Function MovePlayerToFishingMarker()
    if __FancyFishingVarTranslateTo && __FancyFishingVarTranslateTo.GetValue() > 0
        PlayerRef.TranslateToRef(currentFishingSupplies.GetFishingMarker(), __FancyFishingVarTranslateToSpeed.GetValue(), 0.0)
    Else
        PlayerRef.MoveTo(currentFishingSupplies.GetFishingMarker())
    EndIf
EndFunction

ObjectReference Function PlaceFishingRodActivator(int aiRodType)
	ObjectReference fishingRodPlacementMarker = PlayerRef.PlaceAtMe(XMarker)
	ObjectReference fishingRodRef = None
	
	fishingRodPlacementMarker.MoveTo(fishingRodPlacementMarker, afZOffset = -600.0)
	
	;; FEF
	If !FEF_CurrentActivator
		fishingRodRef = fishingRodPlacementMarker.PlaceAtMe(ccBGSSSE001_FishingRodFXActivators.GetAt(aiRodType))
	Else
		fishingRodRef = fishingRodPlacementMarker.PlaceAtMe(FEF_CurrentActivator)
	EndIf	
	
	fishingRodPlacementMarker.Disable()
	fishingRodPlacementMarker.Delete()
	
	return fishingRodRef
EndFunction

; ---------- Includes Fancy Fishing changes if installed
; DINO: edit to launch minigame as necessary & bypass rod checks if desired
Function ReelLine()
	; Player input and updates can both change system state, only allow one to run at a time.
	; In terms of UX, it is better to be immediately responsive or ignore the input entirely.
	; if we're already processing an input or update, throw this attempt away and don't queue it.
	If !handlingInputOrUpdate
		handlingInputOrUpdate = True

		If currentSystemState == SYSTEMSTATE_NIBBLE
			currentSystemState = SYSTEMSTATE_CATCH_RESOLVE
			ccBGSSSE001_fishingEarlyReelNibble.Show()
			CatchFail(False, True)
		ElseIf currentSystemState == SYSTEMSTATE_HOOKED
			currentSystemState = SYSTEMSTATE_CATCH_RESOLVE
			
			If isFancyFishing
				; if Fancy Fishing is installed and for some reason the variables are empty at this point
				If !__FancyFishingVarAllowWeapEquip
					LoadSettings()
				EndIf
				
				; DINO - handle minigame if auto-reel isn't on
				If minigame_type != 0 ; DINO: minigame
					exit_semaphore = True
					UnregisterForAllKeys()
					; if Fancy Fishing was installed midgame and the script wasn't loaded properly
					If __FancyFishingManagerQuest
						__FancyFishingManagerQuest.init_minigame(nextCatchData, self)
					Else
						(Game.GetFormFromFile(0x801, "FancyFishing.esp") as __FancyFishingManagerScript).init_minigame(nextCatchData, self)
					EndIf
				Else
					allow_restart = True
					If (__FancyFishingVarRodAllowCheckBypass.GetValue() > 0) || IsCatchSuccessful()
						CatchSuccess()
					Else
						ccBGSSSE001_fishingLostCatch.Show()
						CatchFail(False, IsFishCatchType(nextCatchData.getCatchType()))
					EndIf
				EndIf
			Else												  
				If IsCatchSuccessful()
					CatchSuccess()
				Else
					; Fail, and reduce the fish population if we failed to catch a fish.
					ccBGSSSE001_fishingLostCatch.Show()
					CatchFail(False, IsFishCatchType(nextCatchData.getCatchType()))
				EndIf
			EndIf
		ElseIf currentSystemState == SYSTEMSTATE_CATCH_RESOLVE
			; Do nothing, we're in the process of catching something already.
		Else
			currentSystemState = SYSTEMSTATE_CATCH_RESOLVE
			ccBGSSSE001_fishingEarlyReel.Show()
			CatchFail(False, False)
		EndIf

		handlingInputOrUpdate = False
	EndIf
EndFunction

;/ 
 / Catch Results
 /;
bool Function IsCatchSuccessful()
	If IsFishCatchType(nextCatchData.getCatchType())
		; Does this fish require a certain rod?
		Weapon requiredRod = nextCatchData.getRequiredRod()
		
		; ---------- Includes Fishing Extension Framework changes if installed
		;; FEF
		If isFishingFramework
			bool forceSpecIficRod = nextCatchData.getRequireExactRod()
			FEFFishingRodScript requiredRodProperties
			Int requiredRodInt
			
			If requiredRod
				If requiredRod == ccBGSSSE001_FishingRodImperialWeap
					requiredRodInt = 0
				ElseIf requiredRod == ccBGSSSE001_FishingRodAlikriWeap
					requiredRodInt = 1
				ElseIf requiredRod == ccBGSSSE001_FishingRodArgonianWeap
					requiredRodInt = 2
				ElseIf requiredRod == ccBGSSSE001_FishingRodDwarvenWeap
					requiredRodInt = 3
				Else
					requiredRodProperties = requiredRod as FEFFishingRodScript
					
					If requiredRodProperties && requiredRodProperties.FishingRodBonusType > -1
						requiredRodInt = requiredRodProperties.FishingRodBonusType
					EndIf
				EndIf
			EndIf
			
			If !requiredRod
				Return True
			ElseIf (forceSpecIficRod == True && (requiredRod == PlayerRef.GetEquippedWeapon() || requiredRod == PlayerRef.GetEquippedWeapon(abLeftHand = True)))
				Return True
			ElseIf (forceSpecIficRod == True)
				Return False
			ElseIf requiredRodInt != currentFishingRodType
				Return False
			EndIf
		Else ; Vanilla	
			If requiredRod && currentFishingRodType != ccBGSSSE001_FishingRods.Find(requiredRod)
				Return False
			EndIf
		EndIf
	EndIf

	Return True
EndFunction

; ---------- Includes Fancy Fishing changes if installed
; DINO: edited to allow chance of skipping population reduce and chance of extra junk on perfect catch
Function CatchSuccess()
	FishingDebug("Catch success!")
	TidesTrace("catch success: " + TidesCatchName(nextCatchData))
	UnregisterForUpdate()
	
	ccBGSSSE001_CatchSuccessSM.Play(PlayerRef)
	PlayCatchSuccessAnimation()
	;Wait(DURATION_CATCH)

	; GP - Changes the caughtObject to properly get the item and create the displays
	form caughtObject = nextCatchData.getCaughtObject()
	Int catchType = nextCatchData.getCatchType()
	ObjectReference displayedObject = PlayerRef.PlaceAtMe(caughtObject, abInitiallyDisabled = True)
	
	If displayedObject && !useVanillaFishing
		If IsFishCatchType(catchType) ; Fish
			CreateDisplay(4, "CaughtObject", PlayerRef.GetActorBase().GetSex(), displayedObject.GetBaseObject(), "AnimObjectA")
		ElseIf displayedObject.GetBaseObject() as Potion
			CreateDisplay(5, "CaughtObject", PlayerRef.GetActorBase().GetSex(), displayedObject.GetBaseObject(), "AnimObjectA")
		ElseIf displayedObject.GetBaseObject() as Armor
			CreateDisplay(6, "CaughtObject", PlayerRef.GetActorBase().GetSex(), displayedObject.GetBaseObject(), "AnimObjectA")
		ElseIf displayedObject.GetBaseObject() as Weapon
			CreateDisplay(7, "CaughtObject", PlayerRef.GetActorBase().GetSex(), displayedObject.GetBaseObject(), "AnimObjectA")
		Else ; Junk
			CreateDisplay(8, "CaughtObject", PlayerRef.GetActorBase().GetSex(), displayedObject.GetBaseObject(), "AnimObjectA")
		EndIf
		
		EnableDisplay(True, PlayerRef.GetActorBase().GetSex(), "CaughtObject")
	EndIf
		
	Wait(0.4)
	
	; Sound effects. if this was a rare catch, play a special sound.
	ccBGSSSE001_ITMFishUpSM.Play(PlayerRef)
	If lastCatchWasRare
		ccBGSSSE001_RareCatchSM.Play(PlayerRef)
	EndIf
	
	Wait(1)
	
	; if this was a one-time-only catch, add it to the caught list.
	If nextCatchData.isOneTimeCatch
		ccBGSSSE001_OneTimeCaughtList.AddForm(nextCatchData)
	EndIf
	
	FanfareCaughtObject02 = none
    FanfareNodeName02 = ""

	If isFancyFishing
		If IsFishCatchType(catchType)
			; DINO: roll for extra junk if desired
			float extra_junk_chance = __FancyFishingVarPerfectExtraJunkChance.GetValue()
			If catch_was_perfect && ((extra_junk_chance >= 1.0) || ((extra_junk_chance > 0) && (RandomFloat() <= extra_junk_chance)))
				If (__FancyFishingVarPerfectExtraJunkUseAltList.GetValue() == 0)
					ccBGSSSE001_CatchData junkCatchData = GetNextJunkCatchData(GetJunkCatchDataList())
					FanfareCaughtObject02 = junkCatchData.getCaughtObject()
					FanfareNodeName02 = junkCatchData.successNodeName
				Else
					FanfareCaughtObject02 = __FancyFishingLItemPerfectExtra
					FanfareNodeName02 = "SuccessNodeItemJunkSmall01" ; all items in this list are pretty small
				EndIf
			EndIf
		EndIf
	EndIf
	
	AnimatedFishing_Global.SetValue(13)
	
	; Fish-specific actions
	If IsFishCatchType(catchType)
		TryToStartQuestAfterFirstCatch()
		currentFishingSupplies.UpdateFishCatchSuccess()
		; Tides of Tamriel: the area's stock, in the plugin's co-save
		If tidesCast
			FishingEnv.ReportCatch(currentFishingSupplies, True)
		EndIf

		; DINO: population reduction as chance instead of always
        if should_reduce_pop(False)
            currentFishingSupplies.ReduceFishPopulation(1)
        EndIf
	EndIf

	ShowFanfareScreenAndAddCaughtItem(displayedObject.GetBaseObject())
	displayedObject.Delete()
	
	FanfareCaughtObject02 = none ; DINO: reset these in case it's called Elsewhere by someone Else
    FanfareNodeName02 = ""
	
	If isQuestItemCatch && currentFishingSupplies.myQuestStageToSet != -1
		currentFishingSupplies.myQuest.SetStage(currentFishingSupplies.myQuestStageToSet)
	EndIf

	If RadiantFishEventListener && RadiantFishEventListener.FishingSpot.GetRef() == currentFishingSupplies
		RadiantFishEventListener.CatchEvent(caughtObject, catchType)
	EndIf

	CleanUp(False)
EndFunction

; ---------- Includes Fancy Fishing changes if installed
; DINO: edited to allow showing a second fanfare screen on adding extra junk w/ perfect catch
; and to prevent getting stuck on the fanfare screen if the base item is empty 
;   (such as if a mod gives chances for items to be pulled from vanilla leveled lists, and then another mod changes those lists to have a nonzero chance none-- saw this reported for From Rods To Riches, probably in combination with Scarcity)
;   it'll still be weird for the player, with fishing ending abruptly and nothing being added, but it'll no longer lock on the wait loop and require a reload.
;Message property __FancyFishingMessageNoCatch auto
; also for compat with:
;   - Simple Fishing Overhaul
;   - Fishing Preview
; optional second item stored here in place of args to avoid changing Function interface
; (in case someone calls this from Elsewhere for another mod)
Form FanfareCaughtObject02
string FanfareNodeName02

Function ShowFanfareScreenAndAddCaughtItem(Form akCaughtObject)
	; Completionist NG Support
	; ---------- Tides of Tamriel: only with Completionist installed; the unguarded call logged
	; "Unable to obtain function call information" on every catch.
	If Game.IsPluginInstalled("Completionist.esp")
		Completionist_Native.SetFishCaught(akCaughtObject)
	EndIf
	
	; GP - Checks for Fishing Preview:
    if Game.IsPluginInstalled("FishingPreview.esp")
		Form FishingPreviewQuest = Game.GetFormFromFile(0x800, "FishingPreview.esp")
		
        if currentSystemState != SYSTEMSTATE_CATCH_RESOLVE
            game.EnablePlayerControls(True, True, True, True, True, True, True, True, 0)
        EndIf
		
        if FanfareCaughtObject02
            ; DINO: this is kind of an inelegant workaround but should get things working
            __FancyFishingLItemDummyForFanfare.Revert()
            __FancyFishingLItemDummyForFanfare.AddForm(FanfareCaughtObject02, 1, 1)
			__FancyFishingLItemDummyForFanfare.AddForm(akCaughtObject, 1, 1)
            (FishingPreviewQuest As FishingPreviewQuestScript).ShowPreview(__FancyFishingLItemDummyForFanfare)
        Else
			(FishingPreviewQuest As FishingPreviewQuestScript).ShowPreview(akCaughtObject)
        EndIf
		
		While UI.IsMenuOpen("GiftMenu")
			Wait(0.1)
		EndWhile
		
		; Levels up skill and awards double catch from Line and Lure if possible
		LevelUpFishingSkill()
		
		If (FishingPreviewQuest As FishingPreviewQuestScript).FishingPreviewActorRef.GetItemCount(akCaughtObject) == 0 ; Player took the item
			DoubleCatch()
		EndIf
		
        Return
    EndIf
	
	If useVanillaFishing
		; We don't want the player taking the fanfare object.
		Game.DisablePlayerControls(	abMovement = True, \
									abFighting = True, \
									abCamSwitch = True, \
									abLooking = True, \
									abSneaking = True, \
									abMenu = True, \
									abActivate = True, \
									abJournalTabs = True)

		; Fish Catch - Show Fanfare Screen
		ccBGSSSE001_CatchSuccessDOF.Apply()

		ObjectReference catchRef = currentFishingSupplies.PlaceAtMe(nextCatchData.getCaughtObject())
		ObjectReference catchRef02
		
		While (catchRef && !catchRef.Is3DLoaded()) || (catchRef02 && !catchRef02.Is3DLoaded())
			utility.Wait(0.200000)
		EndWhile

		If catchRef
			catchRef.SetMotionType(catchRef.Motion_Keyframed, True)
			catchRef.Disable()
		EndIf

		If catchRef02
			catchRef02.SetMotionType(catchRef02.Motion_Keyframed, True)
			catchRef02.Disable()
		EndIf

		ObjectReference fishingMarker = currentFishingSupplies.GetFishingMarker()

		; Spawn a light
		ObjectReference fanfareLight = currentFishingSupplies.PlaceAtMe(ccBGSSSE001_CatchSuccessLight, abInitiallyDisabled = True)
		fanfareLight.MoveToNode(fishingMarker, "LightNode")

		If catchRef
			; Move the item to the success node
			catchRef.MoveToNode(fishingMarker, nextCatchData.successNodeName)

			; Display the fanfare and grant the item
			fanfareLight.EnableNoWait(False)
			catchRef.EnableNoWait(True)
			PlayerRef.AddItem(catchRef.GetBaseObject())

			Wait(DURATION_SUCCESSVIEW)

			catchRef.DisableNoWait()
			catchRef.Delete()
		EndIf

		If catchRef02
			; Move the item to the success node
			catchRef02.MoveToNode(fishingMarker, FanfareNodeName02)

			; Display the fanfare and grant the item
			fanfareLight.EnableNoWait(False)
			catchRef02.EnableNoWait(True)
			PlayerRef.AddItem(catchRef02.GetBaseObject())

			Wait(DURATION_SUCCESSVIEW)

			catchRef02.DisableNoWait()
			catchRef02.Delete()
		EndIf
		
		fanfareLight.DisableNoWait()
		fanfareLight.Delete()
		
		ccBGSSSE001_CatchSuccessDOF.Remove()
		
		If !catchRef && !catchRef02
			ccBGSSSE001_fishingEarlyReel.Show()
			;__FancyFishingMessageNoCatch.Show()
		EndIf

		If currentSystemState != SYSTEMSTATE_CATCH_RESOLVE
			; We shouldn't have been able to get here; as a failsafe, re-enable the player's controls.
			Game.EnablePlayerControls()
		EndIf

	Else
		If hasWeaponDrawn
			Wait(0.5)
			EnableDisplay(False, PlayerRef.GetActorBase().GetSex(), "CaughtObject")
			Wait(0.5)
		Else
			Wait(1)
		EndIf

		If akCaughtObject
			PlayerRef.AddItem(akCaughtObject, 1)
		EndIf
		
		If FanfareCaughtObject02
			PlayerRef.AddItem(FanfareCaughtObject02, 1)
		EndIf
	EndIf
	
	; Levels up skill and awards double catch from Line and Lure if possible
	LevelUpFishingSkill()
	DoubleCatch()
EndFunction

; ---------- Includes Line and Lure changes if installed
;;;; LLFP ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; Skill up system ;;;;;;;;;;;;;;;;;;;;;;
Function LevelUpFishingSkill()
	If isLineAndLure
		If FishCaught ; advance skill only when catching fish
			float SkillAdvanceMagnitude = ((10+(10 * CustomSkills.GetSkillLevel("fishing")))/2) * _LLFP_SkillAdvanceMult.GetValue()
			CustomSkills.AdvanceSkill("fishing", SkillAdvanceMagnitude)
		EndIf
	EndIf
EndFunction

; DoubleCatch Perk
Function DoubleCatch()
	If isLineAndLure
		LLFP_QuestScript QuestScript = Game.GetFormFromFile(0x00A, "LLFP.esp") as LLFP_QuestScript
		Bool isDoubleCatch
		
		If PlayerRef.hasPerk(_LLFP_MoreCatch_Perk01) && QuestScript.LastCaughtObject !=  NONE ;; second condition checks if its the right catch to apply the effect
			;; Random chance system
			int MoreCatchRoll = RandomInt(aiMin = 1, aiMax = 2)
			
			If(MoreCatchRoll == 1) ; 50% chance
				Debug.Notification("Double Catch!")
				PlayerRef.AddItem(QuestScript.LastCaughtObject, 1)
			EndIf
		EndIf

		QuestScript.LastCaughtObject = NONE ; Reset
	EndIf
EndFunction

; ---------- Includes Fancy Fishing changes if installed
; DINO: edited to allow chance of skipping population reduce
Function CatchFail(Bool abFastExit, Bool abReduceFishPopulation)
	FishingDebug("Catch failure, exit!")
	TidesTrace("catch failed (fast exit " + abFastExit + ", population -1 " + abReduceFishPopulation + "), state " + currentSystemState)
    if abFastExit
        PlayFastExitAnimation()
        Wait(DURATION_FASTEXIT)
    Else
        PlayCatchFailureAnimation()
        ;Wait(DURATION_CATCH)
		Wait(0.5)
    EndIf

	; Tides of Tamriel: a hooked fish that got away spooks the rest
	If tidesCast && abReduceFishPopulation
		FishingEnv.ReportCatch(currentFishingSupplies, False)
	EndIf

    ; DINO: population reduction as chance instead of always
    if abReduceFishPopulation && should_reduce_pop(True)
        currentFishingSupplies.ReduceFishPopulation(1)
    EndIf
	
    CleanUp(False)
EndFunction

; From Fancy Fishing:
; DINO: for compat with:
;   - Simple Fishing Overhaul
; originally part of IsFishingAllowed; separated to prevent issues when IsFishingAllowed is called externally
; (e.g. by Fish Anywhere)
Bool Function CheckForBait()
	;; From LLFP
	; Checks if Player has Drag Hooks to catch junk.
	; Bait is not required in this case.
	If isLineAndLure
		If PlayerRef.HasMagicEffect(_LLFP_JunkSpellEffect)
			Return True
		EndIf
	EndIf
	
	If BaitReq.GetValue()
		If PlayerRef.GetItemCount(AnimatedFishing_Bait) == 0
			AnimatedFishing_NoBait.Show()
			return False
		Else
			int ListSize = AnimatedFishing_Bait.GetSize()
			int CurrentItems = 0
			int ItemsLeft = 1

			while CurrentItems <= ListSize && ItemsLeft > 0
				Form CurrentItem1 = AnimatedFishing_Bait.GetAt(CurrentItems)
				int ItemCount = PlayerREF.GetItemCount(CurrentItem1)

				PlayerREF.RemoveItem(CurrentItem1, ItemsLeft)
				ItemsLeft -= ItemCount
				CurrentItems += 1
			endwhile
		EndIf
		
		return True
	Else
		Return True
	EndIf
EndFunction

;/ 
 / Animations
 /;
 
 ; - GP - Uses Immersive Equipment Displays to play the animations instead
Function PlayResetAnimation()
    if useVanillaFishing
		fishingRodActivator.PlayAnimation(RESET_ANIM)
	Else	
		IED.SetItemAnimationSequenceActor(PlayerRef, "Simple Fishing Overhaul.esp", "FishingRod", PlayerRef.GetActorBase().GetSex(), RESET_ANIM)
	EndIf
EndFunction

Function PlayCastAnimation()
	; Creates the display for the fishing rod using Immersive Equipment Displays instead of spawning it in front of the player.
	Form fFishingRod
	
	If !FEF_CurrentActivator
		fFishingRod = ccBGSSSE001_FishingRodFXActivators.GetAt(currentFishingRodType)
	Else
		fFishingRod = FEF_CurrentActivator
	EndIf
	
	CreateDisplay(1, "FishingRod", PlayerRef.GetActorBase().GetSex(), fFishingRod, "AnimObjectR")

	AnimatedFishing_Global.SetValue(10)
	; To use the global in IED in order to disable the display for the fishing rod
	IED.Evaluate(PlayerRef)
	
	If !useVanillaFishing
		Game.ForceThirdPerson()
		PlayerRef.PlayIdle(IdleCoweringLoose)
		wait(0.1)
		
		If !hasWeaponDrawn
			IED.SetItemAnimationSequenceActor(PlayerRef, "Simple Fishing Overhaul.esp", "FishingRod", PlayerRef.GetActorBase().GetSex(), CAST_ANIM)
		EndIf
		
		EnableDisplay(True, PlayerRef.GetActorBase().GetSex(), "FishingRod")
	Else
		EnableDisplay(True, PlayerRef.GetActorBase().GetSex(), "FishingRod")
		fishingRodActivator.PlayAnimation(CAST_ANIM)
	EndIf
	
    Game.ShakeController(RUMBLE_STRENGTH_CAST_LEFT, RUMBLE_STRENGTH_CAST_RIGHT, RUMBLE_DURATION_CAST)
EndFunction

Function PlayVisualPopulationAnimation()
   Int currentPopulation = currentFishingSupplies.GetCurrentFishPopulation()
   
   if currentPopulation >= POPULATION_COUNT_FULL
        if useVanillaFishing
			fishingRodActivator.PlayAnimation(POPULATION_FULL_ANIM)
		Else	
			IED.SetItemAnimationSequenceActor(PlayerRef, "Simple Fishing Overhaul.esp", "FishingRod", PlayerRef.GetActorBase().GetSex(), POPULATION_FULL_ANIM)
		EndIf
	ElseIf currentPopulation > 0
        if useVanillaFishing
			fishingRodActivator.PlayAnimation(POPULATION_SPARSE_ANIM)
		Else	
			IED.SetItemAnimationSequenceActor(PlayerRef, "Simple Fishing Overhaul.esp", "FishingRod", PlayerRef.GetActorBase().GetSex(), POPULATION_SPARSE_ANIM)
		EndIf
    Else
        if useVanillaFishing
			fishingRodActivator.PlayAnimation(POPULATION_EMPTY_ANIM)
		Else	
			IED.SetItemAnimationSequenceActor(PlayerRef, "Simple Fishing Overhaul.esp", "FishingRod", PlayerRef.GetActorBase().GetSex(), POPULATION_EMPTY_ANIM)
		EndIf
    EndIf
EndFunction

Function PlayNibbleAnimation()
	currentFishingSupplies.UpdateNibble()
	
	If useVanillaFishing
		fishingRodActivator.PlayAnimation(NIBBLE_ANIM)
	Else	
		IED.SetItemAnimationSequenceActor(PlayerRef, "Simple Fishing Overhaul.esp", "FishingRod", PlayerRef.GetActorBase().GetSex(), NIBBLE_ANIM)
	EndIf
	
    Int catchType = nextCatchData.getCatchType()
    if catchType == ccBGSSSE001_CatchTypeSmallFish.GetValueInt()
        game.ShakeController(RUMBLE_STRENGTH_NIBBLESMALL_LEFT, RUMBLE_STRENGTH_NIBBLESMALL_RIGHT, RUMBLE_DURATION_NIBBLE)
    ElseIf catchType == ccBGSSSE001_CatchTypeLargeFish.GetValueInt()
        game.ShakeController(RUMBLE_STRENGTH_NIBBLELARGE_LEFT, RUMBLE_STRENGTH_NIBBLELARGE_RIGHT, RUMBLE_DURATION_NIBBLE)
    EndIf
EndFunction

Function PlayHookedFishAnimation()
	If useVanillaFishing	
		fishingRodActivator.SetAnimationVariableFloat(LINETUG_ANIMVAR, LINETUG_TYPE_TUGFISH)
		fishingRodActivator.PlayAnimation(NIBBLE_ANIM)
	Else
		Form fFishingRod
	
		If !FEF_CurrentActivator
			fFishingRod = ccBGSSSE001_FishingRodFXActivators.GetAt(currentFishingRodType)
		Else
			fFishingRod = FEF_CurrentActivator
		EndIf
		
		AnimatedFishing_Global.SetValue(11)
		CreateDisplay(2, "FishingRod", PlayerRef.GetActorBase().GetSex(), fFishingRod, "AnimObjectR")
		IED.SetItemAnimationSequenceActor(PlayerRef, "Simple Fishing Overhaul.esp", "FishingRod", PlayerRef.GetActorBase().GetSex(), NIBBLE_ANIM)
    EndIf
	
	; Give the animation a beat
    Wait(DURATION_HOOKED_ANIM_WAIT)
    Int catchType = nextCatchData.getCatchType()
	
	; Failsafe
    if useVanillaFishing
		fishingRodActivator.PlayAnimation(LINETUG_FISH_ANIM)
	Else
		IED.SetItemAnimationSequenceActor(PlayerRef, "Simple Fishing Overhaul.esp", "FishingRod", PlayerRef.GetActorBase().GetSex(), LINETUG_FISH_ANIM)
	EndIf
	
    if catchType == ccBGSSSE001_CatchTypeSmallFish.GetValueInt()
        game.ShakeController(RUMBLE_STRENGTH_HOOKEDSMALLFISH_LEFT, RUMBLE_STRENGTH_HOOKEDSMALLFISH_RIGHT, RUMBLE_DURATION_HOOKED)
        Wait(RUMBLE_DURATION_HOOKED - 0.100000)
        game.ShakeController(RUMBLE_STRENGTH_HOOKED_LEFTCONSTANT, RUMBLE_STRENGTH_HOOKED_RIGHTCONSTANT, RUMBLE_DURATION_HOOKEDCONSTANT)
    ElseIf catchType == ccBGSSSE001_CatchTypeLargeFish.GetValueInt()
        game.ShakeController(RUMBLE_STRENGTH_HOOKEDLARGEFISH_LEFT, RUMBLE_STRENGTH_HOOKEDLARGEFISH_RIGHT, RUMBLE_DURATION_HOOKED)
        Wait(RUMBLE_DURATION_HOOKED - 0.100000)
        game.ShakeController(RUMBLE_STRENGTH_HOOKEDLARGEFISH_LEFTCONSTANT, RUMBLE_STRENGTH_HOOKEDLARGEFISH_RIGHTCONSTANT, RUMBLE_DURATION_HOOKEDCONSTANT)
    EndIf
EndFunction

Function PlayHookedObjectAnimation()
	If useVanillaFishing
		fishingRodActivator.SetAnimationVariableFloat(LINETUG_ANIMVAR, LINETUG_TYPE_TUGOBJECT)
		fishingRodActivator.PlayAnimation(NIBBLE_ANIM)
	Else	
		Form fFishingRod
	
		If !FEF_CurrentActivator
			fFishingRod = ccBGSSSE001_FishingRodFXActivators.GetAt(currentFishingRodType)
		Else
			fFishingRod = FEF_CurrentActivator
		EndIf
		
		AnimatedFishing_Global.SetValue(11)
		CreateDisplay(2, "FishingRod", PlayerRef.GetActorBase().GetSex(), fFishingRod, "AnimObjectR")
		IED.SetItemAnimationSequenceActor(PlayerRef, "Simple Fishing Overhaul.esp", "FishingRod", PlayerRef.GetActorBase().GetSex(), NIBBLE_ANIM)
	EndIf
	
	; Give the animation a beat
	Wait(DURATION_HOOKED_ANIM_WAIT)
	
	; Failsafe
    if useVanillaFishing
		fishingRodActivator.PlayAnimation(LINETUG_OBJECT_ANIM)
	Else	
		IED.SetItemAnimationSequenceActor(PlayerRef, "Simple Fishing Overhaul.esp", "FishingRod", PlayerRef.GetActorBase().GetSex(), LINETUG_OBJECT_ANIM)
	EndIf
	
	game.ShakeController(RUMBLE_STRENGTH_HOOKEDOBJECT_LEFT, RUMBLE_STRENGTH_HOOKEDOBJECT_RIGHT, RUMBLE_DURATION_HOOKED)
	Wait(RUMBLE_DURATION_HOOKED - 0.100000)
	game.ShakeController(RUMBLE_STRENGTH_HOOKED_LEFTCONSTANT, RUMBLE_STRENGTH_HOOKED_RIGHTCONSTANT, RUMBLE_DURATION_HOOKEDCONSTANT)
EndFunction

Function PlayCatchSuccessAnimation()
	If useVanillaFishing
		fishingRodActivator.PlayAnimation(CATCH_SUCCESS_ANIM)
	Else
		Form fFishingRod
	
		If !FEF_CurrentActivator
			fFishingRod = ccBGSSSE001_FishingRodFXActivators.GetAt(currentFishingRodType)
		Else
			fFishingRod = FEF_CurrentActivator
		EndIf
		
		AnimatedFishing_Global.SetValue(12)
		CreateDisplay(3, "FishingRod", PlayerRef.GetActorBase().GetSex(), fFishingRod, "AnimObjectR")
		IED.SetItemAnimationSequenceActor(PlayerRef, "Simple Fishing Overhaul.esp", "FishingRod", PlayerRef.GetActorBase().GetSex(), CATCH_SUCCESS_ANIM)
	EndIf
	
    Int catchType = nextCatchData.getCatchType()
    if catchType == ccBGSSSE001_CatchTypeSmallFish.GetValueInt()
        game.ShakeController(RUMBLE_STRENGTH_SUCCESSSMALLFISH_LEFT, RUMBLE_STRENGTH_SUCCESSSMALLFISH_RIGHT, RUMBLE_DURATION_SUCCESS)
    ElseIf catchType == ccBGSSSE001_CatchTypeLargeFish.GetValueInt()
        game.ShakeController(RUMBLE_STRENGTH_SUCCESSLARGEFISH_LEFT, RUMBLE_STRENGTH_SUCCESSLARGEFISH_RIGHT, RUMBLE_DURATION_SUCCESS)
    Else
        game.ShakeController(RUMBLE_STRENGTH_SUCCESSLARGEFISH_LEFT, RUMBLE_STRENGTH_SUCCESSLARGEFISH_RIGHT, RUMBLE_DURATION_SUCCESS)
    EndIf
EndFunction

Function PlayCatchFailureAnimation()
    if useVanillaFishing
		fishingRodActivator.PlayAnimation(CATCH_FAILURE_ANIM)
	Else
		Form fFishingRod
	
		If !FEF_CurrentActivator
			fFishingRod = ccBGSSSE001_FishingRodFXActivators.GetAt(currentFishingRodType)
		Else
			fFishingRod = FEF_CurrentActivator
		EndIf
		
		AnimatedFishing_Global.SetValue(14)
		CreateDisplay(3, "FishingRod", PlayerRef.GetActorBase().GetSex(), fFishingRod, "AnimObjectR")
		IED.SetItemAnimationSequenceActor(PlayerRef, "Simple Fishing Overhaul.esp", "FishingRod", PlayerRef.GetActorBase().GetSex(), CATCH_SUCCESS_ANIM)
	EndIf
	
    game.ShakeController(RUMBLE_STRENGTH_FAILURE_LEFT, RUMBLE_STRENGTH_FAILURE_RIGHT, RUMBLE_DURATION_FAILURE)
EndFunction

Function PlayFastExitAnimation()
    if useVanillaFishing
		fishingRodActivator.PlayAnimation(FASTEXIT_ANIM)
	Else	
		IED.SetItemAnimationSequenceActor(PlayerRef, "Simple Fishing Overhaul.esp", "FishingRod", PlayerRef.GetActorBase().GetSex(), FASTEXIT_ANIM)
	EndIf
EndFunction

Function TryToApplyRainWeather()
	; if the player is wearing equipment that summons rain, and this is
	; a Temperate fishing spot, force the weather to rain.

	int biomeType = currentFishingSupplies.BiomeType
	; ---------- Includes Fishing Extension Framework changes if installed
	;; FEF																  
	If isFishingFramework																	
		FEFBiomeHolderScript FEFCurrentFishingBiome = currentFishingSupplies as FEFBiomeHolderScript
		int biomecheck
		int biomeraincheck
		weather BiomeRainWeather
		weather BiomeClearWeather
		
		If FEFCurrentFishingBiome
			biomecheck = FEFCurrentFishingBiome.BiomeNormalFormList.GetSize()
			biomeraincheck = FEFCurrentFishingBiome.BiomeRainFormList.GetSize()
			BiomeRainWeather = FEFCurrentFishingBiome.BiomeRainWeatherOverride 
			BiomeClearWeather = FEFCurrentFishingBiome.BiomeClearWeatherOverride
		EndIf
		
		If (PlayerRef.WornHasKeyword(ccBGSSSE001_SummonsRain) || PlayerRef.HasMagicEffectWithKeyword(ccBGSSSE001_SummonsRain) || PlayerRef.WornHasKeyword(FEF_SummonsRain) || PlayerRef.HasMagicEffectWithKeyword(FEF_SummonsRain)) && ((biomecheck == 0 && biomeType == BIOME_TYPE_STREAM) || (biomecheck == 0 && biomeType == BIOME_TYPE_LAKE) || biomeraincheck > 0)
			; Override the weather check for fishing purposes.
			forcedRainWeather = true
			;debug.Notification("FEF: forcedRainWeather set to " + forcedRainWeather)
			; Change the weather visuals if necessary.
			Weather currentWeather = Weather.GetCurrentWeather()
			
			If currentWeather.GetClassification() < 2 ; Rain or Snow (Widened to general precipitation since snow generally replaces rain in colder climates)
				If !previousWeather
					previousWeather = currentWeather
					;debug.Notification("FEF: Should only see this once per spot.")
				EndIf
				
				If !BiomeRainWeather
					SkyrimStormRain.SetActive(true, true)
				Else
					BiomeRainWeather.SetActive(true, true)
				EndIf
			EndIf
		ElseIf (PlayerRef.WornHasKeyword(FEF_SummonsClear) || PlayerRef.HasMagicEffectWithKeyword(FEF_SummonsClear)) && ((biomecheck == 0 && biomeType == BIOME_TYPE_STREAM) || (biomecheck == 0 && biomeType == BIOME_TYPE_LAKE) || biomeraincheck > 0)
			; Override the weather check for fishing purposes.
			forcedClearWeather = true
			;debug.Notification("FEF: forcedClearWeather set to " + forcedClearWeather)
			; Change the weather visuals if necessary.
			Weather currentWeather = Weather.GetCurrentWeather()
			
			If currentWeather.GetClassification() != 0 ; Pleasant
				If !previousWeather
					previousWeather = currentWeather
					;debug.Notification("FEF: Should only see this once per spot.")
				EndIf
				
				If !BiomeClearWeather
					SkyrimClear.SetActive(true, true)
				Else
					BiomeClearWeather.SetActive(true, true)
				EndIf
			EndIf
		EndIf
	Else ; Vanilla																		 
		If PlayerRef.WornHasKeyword(ccBGSSSE001_SummonsRain) && (biomeType == BIOME_TYPE_STREAM || biomeType == BIOME_TYPE_LAKE)
			; Override the weather check for fishing purposes.
			forcedRainWeather = True

			; Change the weather visuals if necessary.
			Weather currentWeather = Weather.GetCurrentWeather()
			If currentWeather.GetClassification() != 2 ; Rain
				previousWeather = currentWeather
				SkyrimStormRain.SetActive(True, True)
			EndIf
		EndIf
	EndIf
EndFunction

;/ 
 / System Tear-Down
 /;

Function RestoreCameraAndControls(Bool abFastExit)
	PlayerRef.PlayIdle(idlestop_loose)
	Game.EnablePlayerControls(True, True, True, True, True, True, True, True, 0)

	EnableDisplay(False, PlayerRef.GetActorBase().GetSex(), "FishingRod")
	
	If hasWeaponDrawn
		NetImmerse.SetNodeScale(PlayerRef as ObjectReference, "Weapon", fRightHand, False)
		NetImmerse.SetNodeScale(PlayerRef as ObjectReference, "Shield", fLeftHand, False)
	EndIf
	
	Wait(0.25)
	EnableDisplay(False, PlayerRef.GetActorBase().GetSex(), "CaughtObject")
	Wait(0.50)
	
	If startedWithTorch && PlayerRef.GetItemCount(playerTorch)
		PlayerRef.EquipItemEx(playerTorch, 0, False, True)
	EndIf
	
	If iTrueDirectionalMovement >= 0
		TrueDirectionalMovement.ToggleDisableHeadtracking("Simple Fishing Overhaul.esp", False)
	EndIf
	
	wait(0.5)
	AnimatedFishing_Global.SetValue(0)
	; To use the global in IED in order to enable the display for the fishing rod
	IED.Evaluate(PlayerRef)
	
	If FishingCamera.GetValue() == 0 && startedInFirstPerson
		Game.ForceFirstPerson()
	EndIf
	
EndFunction

Function ResetSystem()
	ClearFishingSessionVariables()
	ClearFishingAttemptVariables()
EndFunction

Function ClearFishingSessionVariables()
	startedInFirstPerson = False
	startedWithTorch = False
	playerTorch = none
	fishingRodActivator = None
	nextUpdateType = 0
	currentFishingRodType = -1
	FEF_CurrentBonusType = -1
	FEF_CurrentActivator = None
EndFunction

Function ClearFishingAttemptVariables()
    nextCatchData = none
    currentCatchSequenceIndex = 0
    lastCatchWasRare = False
    isQuestItemCatch = False
    forcedRainWeather = False
	forcedClearWeather = False
	; ---------- Tides of Tamriel
	tidesCast = False
	tidesNoBite = False
	tidesWait = 0.0
	tidesHintDue = False
	tidesWaitLeft = 0.0
EndFunction

; ---------- Includes Fancy Fishing changes if installed
; DINO: edited to re-start fishing automatically if set and to unregister keys as needed (for early exit Functionality)
; Proper Mod-Added Torch Support: edited to re-equip mod-added torch if used
Function CleanUp(bool abFastExit)
	FishingDebug("Cleaning up...")
	currentSystemState = SYSTEMSTATE_CLEANUP
	UnregisterForUpdate()
	DialogueQuest.StopUpdating()
	
	CleanUpFishingRodActivator(abFastExit)
	
	If abFastExit
		ReturnSurroundingVolumes()
		ResumeFollowerBehavior()
		RestoreWeather()
	EndIf
	
	lastFishingSupplies = currentFishingSupplies
		
	RestoreCameraAndControls(abFastExit)
	ClearFishingAttemptVariables()
	currentSystemState = SYSTEMSTATE_IDLE
	FishingDebug("Done!")

	If isFancyFishing														 
		; DINO: allow restarting fishing automatically if desired
		If allow_restart && __FancyFishingVarContinueFishing.GetValue() > 0
			StartPlayerInteraction(currentFishingSupplies, True)
			return
		EndIf
	EndIf
EndFunction

Function CleanUpFishingRodActivator(Bool abFastExit)
	If useVanillaFishing
		If fishingRodActivator
			If abFastExit
				fishingRodActivator.PlayAnimation(FASTEXIT_ANIM)
				Wait(DURATION_FASTEXIT)
			EndIf
			fishingRodActivator.Disable()
			fishingRodActivator.Delete()
			fishingRodActivator = none
		EndIf
	EndIf	
EndFunction

;/ 
 / Radiant Fish Event Listener
 /;
 
Function RegisterRadiantFishEventListener(ccBGSSSE001_RadiantFishEventListener listener)
	RadiantFishEventListener = listener
EndFunction

Function UnregisterRadiantFishEventListener()
	RadiantFishEventListener = None
EndFunction

;/ 
 / Utility
 /;

bool Function IsFishingAllowed(int aIfishingRodType)
	; Check if fishing is allowed right now.
	; if not, also handle displaying an appropriate error message.

	If aIfishingRodType == RODTYPE_NONE
		ccBGSSSE001_ErrorRodRequired.Show()
		return False
	EndIf

	; Is the player jumping?
	If PlayerRef.GetAnimationVariableBool("bInJumpState")
		ccBGSSSE001_ErrorNoFishJumping.Show()
		return False
	EndIf

	; Is the player mounted?
	If PlayerRef.IsOnMount()
		ccBGSSSE001_ErrorNoFishMounted.Show()
		return False
	EndIf

	; Is the player using another object?
	If PlayerRef.GetSitState() != 0
		ccBGSSSE001_ErrorNoFishSitting.Show()
		return False
	EndIf

	; Is the player in combat?
	If PlayerRef.GetCombatState() != 0
		ccBGSSSE001_ErrorNoFishCombat.Show()
		return False
	EndIf

	return True
EndFunction

bool Function IsFishCatchType(int aiCatchType)
	return aiCatchType <= ccBGSSSE001_CatchTypeLargeFish.GetValueInt()
EndFunction

bool Function IsItemCatchType(int aiCatchType)
	return aiCatchType == ccBGSSSE001_CatchTypeObject.GetValueInt()
EndFunction

bool Function PlayerHasCaughtFishBefore()
	return ccBGSSSE001_HasCaughtFishAtLeastOnce.GetValueInt() != 0
EndFunction

Function TryToStartQuestAfterFirstCatch()
	If !PlayerHasCaughtFishBefore()
		ccBGSSSE001_HasCaughtFishAtLeastOnce.SetValueInt(1)
		ccBGSSSE001_Start_MQ2.Start()
	EndIf
EndFunction

int Function GetCurrentFishingRodType()
	If currentFishingRodType == -1
		Weapon equippedWeaponRightHand = PlayerRef.GetEquippedWeapon()
		
		If equippedWeaponRightHand
			; ---------- Includes Fishing Extension Framework changes if installed
			;; FEF
			If isFishingFramework				  
				FEFFishingRodScript FEF_currentlyEquippedRodRight = PlayerRef.GetEquippedWeapon() as FEFFishingRodScript
				
				If equippedWeaponRightHand
					If ccBGSSSE001_FishingRodImperialWeap && equippedWeaponRightHand == ccBGSSSE001_FishingRodImperialWeap
						FEF_CurrentActivator = ccBGSSSE001_FishingRodFXImperial
						FEF_CurrentBonusType = 0
						
						Return FEF_CurrentBonusType
					ElseIf ccBGSSSE001_FishingRodAlikriWeap && equippedWeaponRightHand == ccBGSSSE001_FishingRodAlikriWeap
						FEF_CurrentActivator = ccBGSSSE001_FishingRodFXAlikri
						FEF_CurrentBonusType = 1
						
						Return FEF_CurrentBonusType
					ElseIf ccBGSSSE001_FishingRodArgonianWeap && equippedWeaponRightHand == ccBGSSSE001_FishingRodArgonianWeap
						FEF_CurrentActivator = ccBGSSSE001_FishingRodFXArgonian
						FEF_CurrentBonusType = 2
						
						Return FEF_CurrentBonusType
					ElseIf ccBGSSSE001_FishingRodDwarvenWeap && equippedWeaponRightHand == ccBGSSSE001_FishingRodDwarvenWeap
						FEF_CurrentActivator = ccBGSSSE001_FishingRodFXDwarven
						FEF_CurrentBonusType = 3
						
						Return FEF_CurrentBonusType
					ElseIf FEF_currentlyEquippedRodRight
						FEF_CurrentActivator = FEF_currentlyEquippedRodRight.FishingRodActivator
						FEF_CurrentBonusType = FEF_currentlyEquippedRodRight.FishingRodBonusType
						
						Return FEF_CurrentBonusType
					Else
						int rodType = ccBGSSSE001_FishingRods.Find(equippedWeaponRightHand)
				
						If rodType > -1
							Return rodType
						EndIf
					EndIf				
				EndIf
			Else ; Vanilla
				int rodType = ccBGSSSE001_FishingRods.Find(equippedWeaponRightHand)
				
				If rodType > -1
					Return rodType
				EndIf
			EndIf
		EndIf

		Weapon equippedWeaponLeftHand = PlayerRef.GetEquippedWeapon(abLeftHand = True)
		
		If equippedWeaponLeftHand
			; ---------- Includes Fishing Extension Framework changes if installed
			;; FEF
			If isFishingFramework	
				FEFFishingRodScript FEF_currentlyEquippedRodLeft = PlayerRef.GetEquippedWeapon(abLeftHand = true) as FEFFishingRodScript
				
				If ccBGSSSE001_FishingRodImperialWeap && equippedWeaponRightHand == ccBGSSSE001_FishingRodImperialWeap
					FEF_CurrentActivator = ccBGSSSE001_FishingRodFXImperial
					FEF_CurrentBonusType = 0
					
					Return FEF_CurrentBonusType
				Elseif ccBGSSSE001_FishingRodAlikriWeap && equippedWeaponRightHand == ccBGSSSE001_FishingRodAlikriWeap
					FEF_CurrentActivator = ccBGSSSE001_FishingRodFXAlikri
					FEF_CurrentBonusType = 1
					
					Return FEF_CurrentBonusType
				Elseif ccBGSSSE001_FishingRodArgonianWeap && equippedWeaponRightHand == ccBGSSSE001_FishingRodArgonianWeap
					FEF_CurrentActivator = ccBGSSSE001_FishingRodFXArgonian
					FEF_CurrentBonusType = 2
					
					Return FEF_CurrentBonusType
				Elseif ccBGSSSE001_FishingRodDwarvenWeap && equippedWeaponRightHand == ccBGSSSE001_FishingRodDwarvenWeap
					FEF_CurrentActivator = ccBGSSSE001_FishingRodFXDwarven
					FEF_CurrentBonusType = 3
					
					Return FEF_CurrentBonusType
				Elseif FEF_currentlyEquippedRodLeft
					FEF_CurrentActivator = FEF_currentlyEquippedRodLeft.FishingRodActivator
					FEF_CurrentBonusType = FEF_currentlyEquippedRodLeft.FishingRodBonusType
					
					Return FEF_CurrentBonusType
				Else
					int rodType = ccBGSSSE001_FishingRods.Find(equippedWeaponRightHand)
				
					If rodType > -1
						Return rodType
					EndIf
				EndIf				
			Else ; Vanilla
				int rodType = ccBGSSSE001_FishingRods.Find(equippedWeaponLeftHand)
				
				If rodType > -1
					rodType
				EndIf
			EndIf
		EndIf
	Else
		Return currentFishingRodType
	EndIf

	return RODTYPE_NONE
EndFunction

float Function GetFishCatchThresholdModifier()
	; Dwarven fishing rods greatly increase the chances
	; of catching junk.

	If currentFishingRodType == RODTYPE_DWARVEN
		return 4.0
	Else
		return 1.0
	EndIf
EndFunction

float Function GetFishPopulationJunkModifier()
	int currentPopulation = currentFishingSupplies.GetCurrentFishPopulation()
	If currentPopulation >= POPULATION_COUNT_FULL
		return 1.0
	ElseIf currentPopulation < POPULATION_COUNT_FULL && currentPopulation > 0
		return 2.0
	Else
		return 100.0
	EndIf
EndFunction

float Function GetSmallCatchThresholdModifier()
	;/
	 / Imperial and Dwarven fishing rods have a nominal
	 / chance of catching small and large fish. Alik'ri
	 / rods have a higher chance of catching small fish.
	 / Argonian rods have a higher chance of catching
	 / large fish.
	 /;
	If currentFishingRodType == 0 || currentFishingRodType == RODTYPE_DWARVEN || currentFishingRodType >= 4
		return 1.0
	ElseIf currentFishingRodType == RODTYPE_ALIKRI
		return 0.4
	ElseIf currentFishingRodType == RODTYPE_ARGONIAN
		return 1.6
	EndIf
EndFunction

float Function GetInitialWaitingPeriod()
	; ---------- Tides of Tamriel
	If tidesCast
		return tidesWait
	EndIf
	return DURATION_INITIAL_WAITING_PERIOD + (RandomFloat(-DURATION_INITIAL_WAITING_PERIOD_VARIANCE, DURATION_INITIAL_WAITING_PERIOD_VARIANCE))
EndFunction

int Function GetFishBasePopulation()
	return BASE_POPULATION + RandomInt(BASE_BONUS_MIN, BASE_BONUS_MAX)
EndFunction

int Function GetFishPopulationMorningEveningBonus()
	return RandomInt(MORNINGEVENING_BONUS_MIN, MORNINGEVENING_BONUS_MAX)
EndFunction

bool Function GetInRain()
	Weather theWeather

	; if using equipment that summons rain, we are always in rainy weather.
	If forcedRainWeather
		return True
	;; FEF
	; If using equipment that summons clear skies, we are never in rainy weather.
	ElseIf forcedClearWeather
		return false
	EndIf

	; Wait for weather to mostly transition in before counting it.
	; Otherwise, use the previous weather.
	If Weather.GetCurrentWeatherTransition() >= 0.50
		theWeather = Weather.GetCurrentWeather()
	Else
		theWeather = Weather.GetOutgoingWeather()
	EndIf

	return theWeather.GetClassification() == 2 ; Rain
EndFunction

bool Function GetIsMorningEvening()
	return (currentGameHour >= GAMETIME_MORNING && currentGameHour < GAMETIME_LATEMORNING) || (currentGameHour >= GAMETIME_EVENING && currentGameHour < GAMETIME_LATEEVENING)
EndFunction

ccBGSSSE001_FishingActScript Function GetCurrentFishingSupplies()
	return currentFishingSupplies
EndFunction


bool Function IsPlayerDrawingWeapon()
	return PlayerRef.GetAnimationVariableBool("IsEquipping")
EndFunction

bool Function IsValidUpdateSystemState()
	return currentSystemState >= SYSTEMSTATE_FISHING && currentSystemState <= SYSTEMSTATE_HOOKED
EndFunction

Function ResumeFollowerBehavior()
	Actor follower = FollowerAlias.GetActorRef()
	Actor dog = DogAlias.GetActorRef()
	ccBGSSSE001_FishingFollowerIdleQuest.Stop()
	If follower
		follower.EvaluatePackage()
	EndIf
	If dog
		dog.EvaluatePackage()
	EndIf
EndFunction

Function RestoreWeather()
	If forcedRainWeather
		Weather.ReleaseOverride()
		If previousWeather
			previousWeather.SetActive(False, True)
			previousWeather = None
		EndIf
	EndIf
EndFunction

bool Function IsInExitableSystemState()
	return currentSystemState != SYSTEMSTATE_CATCH_RESOLVE && currentSystemState != SYSTEMSTATE_CLEANUP
EndFunction

;/ 
 / Debugging
 /;

Function CheckEnableDebug()
	If ccBGSSSE001_FishingDebugEnabled.GetValueInt() == 1
		debugEnabled = True
	Else
		debugEnabled = False
	EndIf
EndFunction

Function FishingDebug(string asMessage)
	If debugEnabled
		debug.trace(asMessage)
	EndIf
EndFunction

;/ 
 / ==========================
 /  Immersive Equipment Displays
 / ==========================
 /;

 ;/ 
 / Creates the displays for the fishing rods during the Cast, Idle and Catch phases and various other objects after the catch animation
 /;
 
Function CreateDisplay(Int iTypeOfDisplay, String sDisplay, Bool isPlayerFemale, Form fDisplay, String sNode)
	SetItemTransform(iTypeOfDisplay, fDisplay)
		
	If !IED.ItemExistsActor(PlayerRef, "Simple Fishing Overhaul.esp", sDisplay) 
		IED.CreateItemActor(PlayerRef, "Simple Fishing Overhaul.esp", sDisplay, isPlayerFemale, fDisplay, False, sNode)
	Else
		IED.SetItemFormActor(PlayerRef, "Simple Fishing Overhaul.esp", sDisplay, isPlayerFemale, fDisplay)
		IED.SetItemNodeActor(PlayerRef, "Simple Fishing Overhaul.esp", sDisplay, isPlayerFemale, sNode)
	EndIf
	
	If iTypeOfDisplay <= 4 ; Enables the animations for the fishing rods
		IED.SetItemAnimationEnabledActor(PlayerRef, "Simple Fishing Overhaul.esp", sDisplay, isPlayerFemale, True)
	ElseIf iTypeOfDisplay == 7 ; Remove scabbard from weapons
		IED.SetItemRemoveScabbardActor(PlayerRef, "Simple Fishing Overhaul.esp", sDisplay, isPlayerFemale, True)
	EndIf
		
	IED.SetItemPositionActor(PlayerRef, "Simple Fishing Overhaul.esp", sDisplay, isPlayerFemale, fArrayPosition)
	IED.SetItemRotationActor(PlayerRef, "Simple Fishing Overhaul.esp", sDisplay, isPlayerFemale, fArrayRotation)
	IED.SetItemScaleActor(PlayerRef, "Simple Fishing Overhaul.esp", sDisplay, isPlayerFemale, fScale)
EndFunction

Function EnableDisplay(Bool doEnable, Bool isPlayerFemale, String sDisplay)
	IED.SetItemEnabledActor(PlayerRef, "Simple Fishing Overhaul.esp", sDisplay, isPlayerFemale, doEnable)
EndFunction

Function SetItemTransform(Int iTypeOfDisplay, Form fItemtoFind)
	; Creates the transforms for each item based on their model path 
	
	fArrayPosition = New Float[3]
	fArrayRotation = New Float[3]

	String sModelPath = fItemtoFind.GetWorldModelPath()
	If iTypeOfDisplay == 1 ; Cast and Idle
		If currentFishingRodType == 0 ; Imperial rod
			fArrayPosition[0] = -71.5
			fArrayPosition[1] = -45.5
			fArrayPosition[2] = 30
			fArrayRotation[0] = -81
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		ElseIf currentFishingRodType == 1 ; Alikir rod
			fArrayPosition[0] = -71
			fArrayPosition[1] = -49.5
			fArrayPosition[2] = 33.5
			fArrayRotation[0] = -78.5
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		ElseIf currentFishingRodType == 2 ; Argonian rod
			fArrayPosition[0] = -71
			fArrayPosition[1] = -49.5
			fArrayPosition[2] = 33.5
			fArrayRotation[0] = -78.5
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		ElseIf currentFishingRodType == 3 ; Dwarven rod
			fArrayPosition[0] = -74
			fArrayPosition[1] = -31.5
			fArrayPosition[2] = 32
			fArrayRotation[0] = -78.5
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		ElseIf currentFishingRodType == 4 ; Bound rod
			fArrayPosition[0] = -71.5
			fArrayPosition[1] = -45.5
			fArrayPosition[2] = 30
			fArrayRotation[0] = -81
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		Else							; Default (Imperial rod)
			fArrayPosition[0] = -71.5
			fArrayPosition[1] = -45.5
			fArrayPosition[2] = 30
			fArrayRotation[0] = -81
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		EndIf
		
	ElseIf iTypeOfDisplay == 2  ; Hook
		If currentFishingRodType == 0
			fArrayPosition[0] = -70
			fArrayPosition[1] = -47.5
			fArrayPosition[2] = 33
			fArrayRotation[0] = -78.5
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		ElseIf currentFishingRodType == 1
			fArrayPosition[0] = -71
			fArrayPosition[1] = -49.5
			fArrayPosition[2] = 33.5
			fArrayRotation[0] = -78.5
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		ElseIf currentFishingRodType == 2
			fArrayPosition[0] = -71
			fArrayPosition[1] = -49.5
			fArrayPosition[2] = 33.5
			fArrayRotation[0] = -78.5
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		ElseIf currentFishingRodType == 3
			fArrayPosition[0] = -71.5
			fArrayPosition[1] = -45.5
			fArrayPosition[2] = 30
			fArrayRotation[0] = -81
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		ElseIf currentFishingRodType == 4 
			fArrayPosition[0] = -71.5
			fArrayPosition[1] = -45.5
			fArrayPosition[2] = 30
			fArrayRotation[0] = -81
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		Else							
			fArrayPosition[0] = -71.5
			fArrayPosition[1] = -45.5
			fArrayPosition[2] = 30
			fArrayRotation[0] = -81
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		EndIf
	ElseIf iTypeOfDisplay == 3 ; Catch
		If currentFishingRodType == 0
			fArrayPosition[0] = -71.5
			fArrayPosition[1] = -48
			fArrayPosition[2] = 33.5
			fArrayRotation[0] = -78.5
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		ElseIf currentFishingRodType == 1
			fArrayPosition[0] = -74.5
			fArrayPosition[1] = -46.5
			fArrayPosition[2] = 32.5
			fArrayRotation[0] = -78.5
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		ElseIf currentFishingRodType == 2
			fArrayPosition[0] = -74.5
			fArrayPosition[1] = -46.5
			fArrayPosition[2] = 32.5
			fArrayRotation[0] = -78.5
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		ElseIf currentFishingRodType == 3
			fArrayPosition[0] = -62.5
			fArrayPosition[1] = -49.5
			fArrayPosition[2] = 32
			fArrayRotation[0] = -78.5
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		ElseIf currentFishingRodType == 4 
			fArrayPosition[0] = -71.5
			fArrayPosition[1] = -45.5
			fArrayPosition[2] = 30
			fArrayRotation[0] = -81
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		Else							
			fArrayPosition[0] = -71.5
			fArrayPosition[1] = -45.5
			fArrayPosition[2] = 30
			fArrayRotation[0] = -81
			fArrayRotation[1] = -209
			fArrayRotation[2] = 181
			fScale = 1
		EndIf
	ElseIf iTypeOfDisplay == 4 ; Fish
		If StringUtil.Find(sModelPath, "fishtunasalmon01inv") != -1
			fArrayPosition[0] = 1
			fArrayPosition[1] = -8
			fArrayPosition[2] = 2
			fArrayRotation[0] = 0
			fArrayRotation[1] = -190
			fArrayRotation[2] = -9.5
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishangler01inv") != -1
			fArrayPosition[0] = 0
			fArrayPosition[1] = -10
			fArrayPosition[2] = 4
			fArrayRotation[0] = -3
			fArrayRotation[1] = -185.5
			fArrayRotation[2] = -15
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishdagon01inv") != -1
			fArrayPosition[0] = 1
			fArrayPosition[1] = -7.5
			fArrayPosition[2] = 1.5
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -9
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishcuckoocatfish01inv") != -1
			fArrayPosition[0] = 1
			fArrayPosition[1] = -7.5
			fArrayPosition[2] = 1.5
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -9
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishcarp01inv") != -1
			fArrayPosition[0] = 1
			fArrayPosition[1] = -7.5
			fArrayPosition[2] = 1.5
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -9
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishsalmon01inv") != -1
			fArrayPosition[0] = 1.5
			fArrayPosition[1] = -11.5
			fArrayPosition[2] = 2.5
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishbucket01inv") != -1
			fArrayPosition[0] = 1.5
			fArrayPosition[1] = -5.5
			fArrayPosition[2] = 1.5
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishtripodfish01inv") != -1
			fArrayPosition[0] = 6
			fArrayPosition[1] = 1.5
			fArrayPosition[2] = 0.5
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishglasscatfish01inv") != -1
			fArrayPosition[0] = 2
			fArrayPosition[1] = -4.5
			fArrayPosition[2] = 1.5
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishcabezone01inv") != -1
			fArrayPosition[0] = 1
			fArrayPosition[1] = -7
			fArrayPosition[2] = 2.5
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishatlanticcod01inv") != -1
			fArrayPosition[0] = 1.5
			fArrayPosition[1] = -11
			fArrayPosition[2] = 3
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fisharcticgrayling01inv") != -1
			fArrayPosition[0] = 0
			fArrayPosition[1] = -11
			fArrayPosition[2] = 2
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fisharcticchar01inv") != -1
			fArrayPosition[0] = 3.5
			fArrayPosition[1] = -11
			fArrayPosition[2] = 3
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishslaughterfish01inv") != -1
			fArrayPosition[0] = -1.5
			fArrayPosition[1] = -25.5
			fArrayPosition[2] = 6
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishflameangelfish01inv") != -1
			fArrayPosition[0] = 3
			fArrayPosition[1] = 1.5
			fArrayPosition[2] = 0.5
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishaustrolebias01inv") != -1
			fArrayPosition[0] = 3
			fArrayPosition[1] = 1.5
			fArrayPosition[2] = 0.5
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishpigmysunfish01inv") != -1
			fArrayPosition[0] = 3
			fArrayPosition[1] = 1.5
			fArrayPosition[2] = 0.5
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishasiaticglassfish01inv") != -1
			fArrayPosition[0] = 4.5
			fArrayPosition[1] = 4.5
			fArrayPosition[2] = 0
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishgoldfish01inv") != -1
			fArrayPosition[0] = 4.5
			fArrayPosition[1] = 4.5
			fArrayPosition[2] = 0
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishanglerlarvae01inv") != -1
			fArrayPosition[0] = 3
			fArrayPosition[1] = 4.5
			fArrayPosition[2] = 0
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishlyretailanthias01inv") != -1
			fArrayPosition[0] = 3
			fArrayPosition[1] = 4.5
			fArrayPosition[2] = 0
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "fishpinnatespadefish01inv") != -1
			fArrayPosition[0] = 3
			fArrayPosition[1] = 4.5
			fArrayPosition[2] = 0
			fArrayRotation[0] = -0.5
			fArrayRotation[1] = -186.5
			fArrayRotation[2] = -11
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "deadpondfish") != -1
			fArrayPosition[0] = 2.5
			fArrayPosition[1] = 0.5
			fArrayPosition[2] = 1.5
			fArrayRotation[0] = -17.5
			fArrayRotation[1] = 0
			fArrayRotation[2] = 177.5
			fScale = 1.2
			Return
		ElseIf StringUtil.Find(sModelPath, "juvenilecrab01inv") != -1
			fArrayPosition[0] = 5
			fArrayPosition[1] = 0.5
			fArrayPosition[2] = 2
			fArrayRotation[0] = 82
			fArrayRotation[1] = -73.5
			fArrayRotation[2] = 102
			fScale = 1
			Return
		EndIf
	ElseIf iTypeOfDisplay == 5 ; Food
		If StringUtil.Find(sModelPath, "mudcrablegs01") != -1
			fArrayPosition[0] = 12.5
			fArrayPosition[1] = 0.5
			fArrayPosition[2] = 1.5
			fArrayRotation[0] = -17.5
			fArrayRotation[1] = 0
			fArrayRotation[2] = 177.5
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "crabmeat01") != -1
			fArrayPosition[0] = 2
			fArrayPosition[1] = 0.5
			fArrayPosition[2] = 4
			fArrayRotation[0] = -17.5
			fArrayRotation[1] = 0
			fArrayRotation[2] = 177.5
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "juvenilecrab01inv") != -1
			fArrayPosition[0] = 5
			fArrayPosition[1] = 0.5
			fArrayPosition[2] = 2
			fArrayRotation[0] = 82
			fArrayRotation[1] = -73.5
			fArrayRotation[2] = 102
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "bottle") != -1
			fArrayPosition[0] = 0.5
			fArrayPosition[1] = -19.5
			fArrayPosition[2] = 1
			fArrayRotation[0] = 7.5
			fArrayRotation[1] = 10
			fArrayRotation[2] = -90
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "mead") != -1
			fArrayPosition[0] = 1
			fArrayPosition[1] = -11.5
			fArrayPosition[2] = 1
			fArrayRotation[0] = 7.5
			fArrayRotation[1] = 10
			fArrayRotation[2] = -90
			fScale = 1
			Return
		EndIf
	ElseIf iTypeOfDisplay == 6 ; Armor
		If sModelPath == ""
			sModelPath = (fItemtoFind as Armor).GetModelPath(PlayerRef.GetActorBase().GetSex())
			If sModelPath == ""
				sModelPath = (fItemtoFind as Armor).GetModelPath(False)
			EndIf
		EndIf
		
		If StringUtil.Find(sModelPath, "helmet") != -1
			If StringUtil.Find(sModelPath, "iron") != -1
				fArrayPosition[0] = 2
				fArrayPosition[1] = -7
				fArrayPosition[2] = 9
				fArrayRotation[0] = 2
				fArrayRotation[1] = 179.5
				fArrayRotation[2] = -125
				fScale = 1
				Return
			ElseIf StringUtil.Find(sModelPath, "steel") != -1
				fArrayPosition[0] = 2.5
				fArrayPosition[1] = -7
				fArrayPosition[2] = 11.5
				fArrayRotation[0] = 3
				fArrayRotation[1] = 206
				fArrayRotation[2] = -97
				fScale = 1
				Return
			ElseIf StringUtil.Find(sModelPath, "nordplate") != -1
				fArrayPosition[0] = 2.5
				fArrayPosition[1] = -3.5
				fArrayPosition[2] = 8
				fArrayRotation[0] = 3
				fArrayRotation[1] = 178
				fArrayRotation[2] = -106.5
				fScale = 1
				Return
			ElseIf StringUtil.Find(sModelPath, "orcish") != -1
				fArrayPosition[0] = 3
				fArrayPosition[1] = 1
				fArrayPosition[2] = 4
				fArrayRotation[0] = 3
				fArrayRotation[1] = 178
				fArrayRotation[2] = -106.5
				fScale = 1
				Return
			ElseIf StringUtil.Find(sModelPath, "ebony") != -1
				fArrayPosition[0] = 3.5
				fArrayPosition[1] = -7
				fArrayPosition[2] = 8.5
				fArrayRotation[0] = 3
				fArrayRotation[1] = 179.5
				fArrayRotation[2] = -79
				fScale = 1
				Return
			ElseIf StringUtil.Find(sModelPath, "studded") != -1
				fArrayPosition[0] = 2.5
				fArrayPosition[1] = 3
				fArrayPosition[2] = 6.5
				fArrayRotation[0] = 3
				fArrayRotation[1] = 179.5
				fArrayRotation[2] = -103.5
				fScale = 1
				Return
			ElseIf StringUtil.Find(sModelPath, "glass") != -1
				fArrayPosition[0] = 2.5
				fArrayPosition[1] = -4.5
				fArrayPosition[2] = 13
				fArrayRotation[0] = 3
				fArrayRotation[1] = 179.5
				fArrayRotation[2] = -103.5
				fScale = 1
				Return
			Else
				fArrayPosition[0] = 3.5
				fArrayPosition[1] = -7
				fArrayPosition[2] = 10.5
				fArrayRotation[0] = 2
				fArrayRotation[1] = 179.5
				fArrayRotation[2] = -103.5
				fScale = 1
				Return
			EndIf
		ElseIf StringUtil.Find(sModelPath, "boot") != -1
			fArrayPosition[0] = 1.5
			fArrayPosition[1] = -8.5
			fArrayPosition[2] = 9
			fArrayRotation[0] = 2
			fArrayRotation[1] = 172.5
			fArrayRotation[2] = -90.5
			fScale = 1
			Return
		Else 
			fArrayPosition[0] = 2
			fArrayPosition[1] = 1
			fArrayPosition[2] = -0.5
			fArrayRotation[0] = 0
			fArrayRotation[1] = 0
			fArrayRotation[2] = 0
			fScale = 1
			Return
		EndIf
	ElseIf iTypeOfDisplay == 7 ; weapons
		fArrayPosition[0] = 3
		fArrayPosition[1] = 2.5
		fArrayPosition[2] = 1
		fArrayRotation[0] = 190
		fArrayRotation[1] = 0
		fArrayRotation[2] = 0
		fScale = 1
	ElseIf iTypeOfDisplay == 8 ; Misc object
		If StringUtil.Find(sModelPath, "flagon01") != -1
			fArrayPosition[0] = 3.5
			fArrayPosition[1] = -9
			fArrayPosition[2] = 3.5
			fArrayRotation[0] = 2
			fArrayRotation[1] = -92.5
			fArrayRotation[2] = -97
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "lantern01") != -1
			fArrayPosition[0] = 3.5
			fArrayPosition[1] = -18
			fArrayPosition[2] = 5.5
			fArrayRotation[0] = 0
			fArrayRotation[1] = 6
			fArrayRotation[2] = -97
			fScale = 0.77
			Return
		ElseIf StringUtil.Find(sModelPath, "bottle") != -1
			fArrayPosition[0] = 0.5
			fArrayPosition[1] = -19.5
			fArrayPosition[2] = 1
			fArrayRotation[0] = 7.5
			fArrayRotation[1] = 10
			fArrayRotation[2] = -90
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "bucket") != -1
			fArrayPosition[0] = 2.5
			fArrayPosition[1] = -8.5
			fArrayPosition[2] = 11
			fArrayRotation[0] = 7.5
			fArrayRotation[1] = 10.5
			fArrayRotation[2] = -89.5
			fScale = 0.605
			Return
		ElseIf StringUtil.Find(sModelPath, "dwecog01") != -1
			fArrayPosition[0] = 11
			fArrayPosition[1] = 0
			fArrayPosition[2] = 0
			fArrayRotation[0] = 9
			fArrayRotation[1] = 9
			fArrayRotation[2] = 0
			fScale = 0.62
			Return
		ElseIf StringUtil.Find(sModelPath, "dwarvengear") != -1
			fArrayPosition[0] = 5.5
			fArrayPosition[1] = 1
			fArrayPosition[2] = 1.5
			fArrayRotation[0] = -20
			fArrayRotation[1] = 0
			fArrayRotation[2] = 0
			fScale = 0.71
			Return
		ElseIf StringUtil.Find(sModelPath, "dwarvengyro") != -1
			fArrayPosition[0] = 3.5
			fArrayPosition[1] = -0.5
			fArrayPosition[2] = 7
			fArrayRotation[0] = 0
			fArrayRotation[1] = 0
			fArrayRotation[2] = 0
			fScale = 0.71
			Return
		ElseIf StringUtil.Find(sModelPath, "mudcrabchitin") != -1
			fArrayPosition[0] = 3.5
			fArrayPosition[1] = 0.5
			fArrayPosition[2] = 8.5
			fArrayRotation[0] = -78.5
			fArrayRotation[1] = -15.5
			fArrayRotation[2] = 99.5
			fScale = 0.68
			Return
		ElseIf StringUtil.Find(sModelPath, "dwecup") != -1
			fArrayPosition[0] = 4
			fArrayPosition[1] = -3.5
			fArrayPosition[2] = 4
			fArrayRotation[0] = -5
			fArrayRotation[1] = -48.5
			fArrayRotation[2] = -90
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "dwarvenscraplarge1") != -1
			fArrayPosition[0] = 0.5
			fArrayPosition[1] = 3.5
			fArrayPosition[2] = 1.5
			fArrayRotation[0] = 0
			fArrayRotation[1] = 0
			fArrayRotation[2] = 0
			fScale = 0.82
			Return
		ElseIf StringUtil.Find(sModelPath, "armscrap") != -1
			fArrayPosition[0] = 2.5
			fArrayPosition[1] = -13.5
			fArrayPosition[2] = -0.5
			fArrayRotation[0] = 21.5
			fArrayRotation[1] = 7.5
			fArrayRotation[2] = 185
			fScale = 0.655
			Return
		ElseIf StringUtil.Find(sModelPath, "dwarvenscrap1") != -1
			fArrayPosition[0] = -0.5
			fArrayPosition[1] = -2
			fArrayPosition[2] = -0.5
			fArrayRotation[0] = -9.5
			fArrayRotation[1] = 0
			fArrayRotation[2] = 0
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "dwarvenscrap2") != -1
			fArrayPosition[0] = 7
			fArrayPosition[1] = -5
			fArrayPosition[2] = 3.5
			fArrayRotation[0] = -9.5
			fArrayRotation[1] = 0
			fArrayRotation[2] = 0
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "saw01") != -1
			fArrayPosition[0] = 7
			fArrayPosition[1] = -14
			fArrayPosition[2] = 5
			fArrayRotation[0] = -81
			fArrayRotation[1] = -19.5
			fArrayRotation[2] = -97
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "shovel01") != -1
			fArrayPosition[0] = -0.5
			fArrayPosition[1] = -21.5
			fArrayPosition[2] = -1.5
			fArrayRotation[0] = 95.5
			fArrayRotation[1] = 81.5
			fArrayRotation[2] = 0
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "goblet") != -1	
			fArrayPosition[0] = 2.5
			fArrayPosition[1] = -3
			fArrayPosition[2] = 1
			fArrayRotation[0] = 95.5
			fArrayRotation[1] = 81.5
			fArrayRotation[2] = 0
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "tankard") != -1	
			fArrayPosition[0] = 1
			fArrayPosition[1] = -5
			fArrayPosition[2] = 3
			fArrayRotation[0] = 5.5
			fArrayRotation[1] = -53
			fArrayRotation[2] = -104.5
			fScale = 1
			Return
		ElseIf StringUtil.Find(sModelPath, "skull") != -1	
			fArrayPosition[0] = 2
			fArrayPosition[1] = -1
			fArrayPosition[2] = 11.5
			fArrayRotation[0] = -6.5
			fArrayRotation[1] = -175
			fArrayRotation[2] = -104.5
			fScale = 0.5950
			Return
		ElseIf StringUtil.Find(sModelPath, "tongs") != -1	
			fArrayPosition[0] = 3
			fArrayPosition[1] = -5.5
			fArrayPosition[2] = 1.5
			fArrayRotation[0] = -7
			fArrayRotation[1] = 84.5
			fArrayRotation[2] = -13.5
			fScale = 1
			Return
		EndIf
	EndIf
EndFunction