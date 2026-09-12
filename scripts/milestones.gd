class_name Milestones
extends RefCounted

## Ported from the original WordSprout's src/milestones.ts. A once-per-save,
## standalone "you've come this far" beat at seven specific levels -- distinct
## from BotanistRanks (frequent, every 3-4 levels) and the per-level success
## screen (every level). Also carries region-transition presentation timing,
## which shares this module's reward-intensity contract.
##
## "intensity" values are the plain strings from RewardIntensity's 5-level
## scale (routine/small/medium/major/exceptional) -- ported fully in Phase 4;
## milestone/region-transition content only needs the label, not the
## presentation-spec lookup, so there's no dependency to wire yet.

const MILESTONE_LEVELS: Array[int] = [10, 20, 30, 40, 50, 70, 100]

static func is_milestone_level(level: int) -> bool:
	return MILESTONE_LEVELS.has(level)

const MILESTONE_CONTENT := {
	10: {
		"level": 10, "title": "Ten Levels In", "subtitle": "Roots are taking hold",
		"body": "Ten puzzles solved. The Glowing Grove still has plenty left to show you.",
		"intensity": "small",
	},
	20: {
		"level": 20, "title": "The Glowing Grove Blooms", "subtitle": "First region complete",
		"body": "Every puzzle the Grove had to offer, found. Sunlit Falls is next.",
		"intensity": "medium",
	},
	30: {
		"level": 30, "title": "Sunlit Falls Behind You", "subtitle": "Second region complete",
		"body": "Confidence earned in the light. The Crystal Conservatory awaits ahead.",
		"intensity": "medium",
	},
	40: {
		"level": 40, "title": "The Crystal Conservatory Settles", "subtitle": "Third region complete",
		"body": "Rarer words, sharper focus. Onward into Mosswood Hollows.",
		"intensity": "medium",
	},
	50: {
		"level": 50, "title": "Halfway to the Beyond", "subtitle": "Level 50 — the journey's midpoint",
		"body": "Fifty levels of patient searching. The path ahead is exactly as wide as the one behind you.",
		"intensity": "major",
	},
	70: {
		"level": 70, "title": "Cloudreach Summit Conquered", "subtitle": "Fifth region complete",
		"body": "The air is thin and the words are long up here. The Verdant Beyond opens below — the final stretch of the mapped trail.",
		"intensity": "major",
	},
	100: {
		"level": 100, "title": "The Verdant Beyond Blooms", "subtitle": "The journey's summit",
		# Explicit: this is not an ending. Botanist Rank and achievements are
		# finite by design and this copy doesn't pretend otherwise -- what
		# keeps going is the puzzles themselves, the level counter, and the
		# garden.
		"body": "One hundred levels of patient searching, and the Grove still has more to give. " +
			"Your garden keeps growing, your record keeps counting, and there are always more " +
			"words to find. This isn't the end of the trail — it's just how far it's been mapped so far.",
		"intensity": "exceptional",
	},
}

static func get_milestone_content(level: int) -> Variant:
	return MILESTONE_CONTENT.get(level, null)

## RegionTransitionKind = "entry" | "completion". Completion reads as a
## bigger moment than merely entering a new region.
static func get_region_transition_intensity(kind: String) -> String:
	return "medium" if kind == "completion" else "small"

## Fixed, deliberately short duration regardless of intensity -- unlike
## milestones, which use the intensity's own duration directly (Phase 4).
const REGION_TRANSITION_DURATION_MS := {
	"desktop": 5500,
	"mobile": 3800,
}
