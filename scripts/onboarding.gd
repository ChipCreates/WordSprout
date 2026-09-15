class_name Onboarding
extends RefCounted

## Ported from the original WordSprout's src/onboarding.ts. A linear,
## level-gated sequence of 5 one-time coachmarks. GARDEN_UNLOCK_LEVEL and
## STORE_AND_TROPHIES_UNLOCK_LEVEL are REAL navigation gates (see
## main_shell.gd), not just coachmark sequencing -- deliberately equal to
## the matching step's unlock_after_levels + 1, so the coachmark that
## introduces a feature and the moment it becomes reachable are the same
## moment.
##
## Godot has no DOM/CSS anchor-selector equivalent, so each step is anchored
## to a live node via Godot groups instead: "onboarding_anchor_<id>" (id with
## "-" replaced by "_"), tagged onto the relevant control wherever it's built
## (see puzzle_view.gd for "play-basics"/"bonus", main_shell.gd for "seeds"/
## "store"/"garden"). scripts/coachmark_layer.gd resolves these the same way
## the original's useActiveStep resolves anchorSelector -- first eligible
## step whose anchor currently exists and is visible.

const ONBOARDING_VERSION := 1
const STEP_IDS: Array[String] = ["play-basics", "seeds", "bonus", "garden", "store"]

const GARDEN_UNLOCK_LEVEL := 3
const STORE_AND_TROPHIES_UNLOCK_LEVEL := 5

const STEPS: Array[Dictionary] = [
	{
		"id": "play-basics", "unlock_after_levels": 0,
		"title": "Find words",
		"body": "Drag from the first letter to the last. Words can run across, down, diagonally, or in reverse.",
	},
	{
		"id": "seeds", "unlock_after_levels": 1,
		"title": "Grow your garden",
		"body": "Complete a level to earn Seeds. Your first hint each level is free.",
	},
	{
		"id": "bonus", "unlock_after_levels": 1,
		"title": "Bonus sprouts",
		"body": "Find any extra three-letter word in the grid to earn bonus Seeds.",
	},
	{
		"id": "garden", "unlock_after_levels": GARDEN_UNLOCK_LEVEL - 1,
		"title": "Nurture a plant",
		"body": "Water the starter plant every 2 hours to advance its growth toward a first bloom.",
	},
	{
		"id": "store", "unlock_after_levels": STORE_AND_TROPHIES_UNLOCK_LEVEL - 1,
		"title": "Seed Store & Trophy Case",
		"body": "The full Seed Store and your Trophy Case just unlocked — spend Seeds on power-ups and collectibles.",
	},
]

static func default_seen() -> Dictionary:
	var dismissed := {}
	for id in STEP_IDS:
		dismissed[id] = false
	return { "version": ONBOARDING_VERSION, "dismissed": dismissed }

## Every step that's "due" (threshold met, not yet dismissed), in display
## order -- not just the first one, so a caller could try the next
## candidate if a given step's context isn't available right now.
static func eligible_steps(levels_completed: int, seen: Dictionary) -> Array:
	var dismissed: Dictionary = seen["dismissed"]
	return STEPS.filter(func(step): return step["unlock_after_levels"] <= levels_completed and not dismissed.get(step["id"], false))

static func next_step(levels_completed: int, seen: Dictionary) -> Variant:
	var eligible := eligible_steps(levels_completed, seen)
	return eligible[0] if not eligible.is_empty() else null

static func dismiss_step(seen: Dictionary, step_id: String) -> Dictionary:
	var next: Dictionary = seen.duplicate(true)
	next["dismissed"][step_id] = true
	return next
