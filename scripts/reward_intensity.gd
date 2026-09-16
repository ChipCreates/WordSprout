class_name RewardIntensity
extends RefCounted

## Ported from the original WordSprout's src/rewardIntensity.ts. The one
## shared reward-presentation-weight contract milestone and bloom
## celebrations both build against, so an "exceptional" milestone and an
## "exceptional" bloom read as comparably significant even though built
## independently. Five levels, low to high: routine -> small -> medium ->
## major -> exceptional.

const LEVELS: Array[String] = ["routine", "small", "medium", "major", "exceptional"]

## Abstract categories, not filenames -- audio asset assignment is a later
## (presentation-polish) concern.
## audio_cue: "none" | "chime" | "award" | "fanfare" | "signature"
## particle_intensity: "none" | "subtle" | "moderate" | "full" | "maximal"
const REWARD_PRESENTATION := {
	"routine": {
		"desktop_duration_ms": 2200, "mobile_duration_ms": 1600,
		"scrim": { "mobile": false, "desktop": false },
		"audio_cue": "none", "particle_intensity": "none",
		"note": "First-time, one-off unlocks. No dedicated particle effect -- ordinary micro-interaction feedback is enough. Must barely interrupt play.",
	},
	"small": {
		"desktop_duration_ms": 3500, "mobile_duration_ms": 2200,
		"scrim": { "mobile": false, "desktop": false },
		"audio_cue": "chime", "particle_intensity": "subtle",
		"note": "One light, localized glow/sparkle burst. Maps to AchievementTier \"bronze\".",
	},
	"medium": {
		"desktop_duration_ms": 6000, "mobile_duration_ms": 3500,
		"scrim": { "mobile": true, "desktop": false },
		"audio_cue": "award", "particle_intensity": "moderate",
		"note": "A fuller glow bloom with a handful of seed/leaf particles animating outward in a single burst. Maps to AchievementTier \"silver\".",
	},
	"major": {
		"desktop_duration_ms": 7500, "mobile_duration_ms": 4500,
		"scrim": { "mobile": true, "desktop": true },
		"audio_cue": "fanfare", "particle_intensity": "full",
		"note": "Sustained glow bloom, multi-directional particle burst, brief scrim highlight on both platforms. Maps to AchievementTier \"gold\".",
	},
	"exceptional": {
		"desktop_duration_ms": 9000, "mobile_duration_ms": 6000,
		"scrim": { "mobile": true, "desktop": true },
		"audio_cue": "signature", "particle_intensity": "maximal",
		"note": "The single biggest celebratory sequence in the game. Reserved for level 100's milestone, legendary-tier blooms, and the level-100/halfway/full-journey achievements. Maps to AchievementTier \"exceptional\".",
	},
}

const TIER_TO_INTENSITY := {
	"bronze": "small", "silver": "medium", "gold": "major", "exceptional": "exceptional",
}

const EVENT_INTENSITY := {
	"level-complete": "medium",
	"rank-promotion": "major",
	"milestone": "major",
	"region-transition": "major",
	"rare-word": "small",
	"xp-award": "routine",
	"reward-summary": "small",
}

const PARTICLE_AMOUNTS := {
	"none": 0,
	"subtle": 8,
	"moderate": 16,
	"full": 28,
	"maximal": 40,
}

## Every achievement that predates the family/tier system, classified
## individually since they have no shared tier to fall back on.
const LEGACY_ACHIEVEMENT_INTENSITY := {
	"night-bloomer": "routine",
	"petal-poet": "small",
	"midnight-sun": "routine",
	"sunlight-harvester": "small",
	"bloom-herald": "medium",
	"nimble-planter": "small",
	"word-weaver": "small",
	"root-master": "routine",
	"solar-scribe": "routine",
	"verdant-voyager": "medium",
	"moss-mystic": "routine",
	"categories-completed-10": "small",
}

## Resolves any achievement to a reward intensity. Fails loudly (assert, so
## it surfaces in debug/test runs) for an achievement with neither a `tier`
## nor a LEGACY_ACHIEVEMENT_INTENSITY entry -- a future achievement added
## without classification should never silently default.
static func get_achievement_intensity(achievement: Dictionary) -> String:
	if achievement.has("tier"):
		return TIER_TO_INTENSITY[achievement["tier"]]
	var achievement_id: String = achievement["id"]
	if LEGACY_ACHIEVEMENT_INTENSITY.has(achievement_id):
		return LEGACY_ACHIEVEMENT_INTENSITY[achievement_id]
	assert(false, "get_achievement_intensity: \"%s\" has no tier and no legacy mapping -- add it to LEGACY_ACHIEVEMENT_INTENSITY." % achievement_id)
	return "routine"

static func get_event_intensity(event: Dictionary) -> String:
	var kind := str(event.get("kind", ""))
	if kind == "achievement":
		return get_achievement_intensity(event.get("achievement", {}))
	# PresentationQueue.KIND_ORDER is the single source of truth for valid
	# presentation event kinds; fail loudly instead of silently rendering a
	# typo'd/unregistered kind as "routine".
	assert(PresentationQueue.KIND_ORDER.has(kind), "RewardIntensity.get_event_intensity: \"%s\" is not a registered presentation kind" % kind)
	return str(EVENT_INTENSITY.get(kind, "routine"))

static func get_presentation(intensity: String) -> Dictionary:
	var resolved := intensity if REWARD_PRESENTATION.has(intensity) else "routine"
	var presentation: Dictionary = REWARD_PRESENTATION[resolved].duplicate(true)
	presentation["intensity"] = resolved
	presentation["particle_amount"] = int(PARTICLE_AMOUNTS.get(presentation["particle_intensity"], 0))
	return presentation

static func get_event_presentation(event: Dictionary) -> Dictionary:
	return get_presentation(get_event_intensity(event))

static func duration_seconds(event: Dictionary) -> float:
	var presentation := get_event_presentation(event)
	var duration_ms_key := "mobile_duration_ms" if OS.has_feature("mobile") else "desktop_duration_ms"
	return float(presentation[duration_ms_key]) / 1000.0
