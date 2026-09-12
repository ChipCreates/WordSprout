class_name Regions
extends RefCounted

## Ported from the original WordSprout's src/regions.ts. Six campaign
## regions, pure data: level ranges, entry/completion seed rewards, and a
## reference into RegionTuning for difficulty/category bias. Level ranges
## are frozen by the original's design doc and must never change once
## content/balance work depends on them.

const REGIONS: Array[Dictionary] = [
	{
		"id": "glowing-grove", "name": "The Glowing Grove", "tagline": "Where curiosity takes root.",
		"start": 1, "end": 20, "ambient_theme_key": "glowing-grove",
		"entry_reward": null, "completion_reward": { "seeds": 150 },
	},
	{
		"id": "sunlit-falls", "name": "Sunlit Falls", "tagline": "Let curiosity flow further.",
		"start": 21, "end": 30, "ambient_theme_key": "sunlit-falls",
		"entry_reward": { "seeds": 50 }, "completion_reward": { "seeds": 200 },
	},
	{
		"id": "crystal-conservatory", "name": "The Crystal Conservatory", "tagline": "Rare words. Extraordinary growth.",
		"start": 31, "end": 40, "ambient_theme_key": "crystal-conservatory",
		"entry_reward": { "seeds": 60 }, "completion_reward": { "seeds": 250 },
	},
	{
		"id": "mosswood-hollows", "name": "Mosswood Hollows", "tagline": "Deeper words. Wilder wonders.",
		"start": 41, "end": 50, "ambient_theme_key": "mosswood-hollows",
		"entry_reward": { "seeds": 75 }, "completion_reward": { "seeds": 300 },
	},
	{
		"id": "cloudreach-summit", "name": "Cloudreach Summit", "tagline": "Higher thinking. Greater horizons.",
		"start": 51, "end": 70, "ambient_theme_key": "cloudreach-summit",
		"entry_reward": { "seeds": 100 }, "completion_reward": { "seeds": 400 },
	},
	{
		"id": "verdant-beyond", "name": "The Verdant Beyond", "tagline": "A lifetime of words still to grow.",
		"start": 71, "end": 100, "ambient_theme_key": "verdant-beyond",
		"entry_reward": { "seeds": 125 }, "completion_reward": { "seeds": 750 },
	},
]

## Falls back to the last region for any level past Verdant Beyond's end --
## play continues indefinitely past level 100, so a level 137 player is
## still, correctly, "in" Verdant Beyond. There is no seventh region.
static func region_for_level(level: int) -> Dictionary:
	for region in REGIONS:
		if level >= region["start"] and level <= region["end"]:
			return region
	return REGIONS[REGIONS.size() - 1]

static func get_region_by_id(region_id: String) -> Variant:
	for region in REGIONS:
		if region["id"] == region_id:
			return region
	return null

## Category names this region favors, from RegionTuning's category-bias
## table (the single source of truth -- see region_tuning.gd's header for
## why this isn't duplicated here).
static func category_bias_for_region(region_id: String) -> Array:
	var bias: Dictionary = RegionTuning.get_category_bias(region_id)
	return bias.get("favored_categories", [])

## Canonical key for one specific region-reward claim, used in
## GameState.data["claimed_region_rewards"] -- centralized so every caller
## builds the exact same string instead of risking a typo'd mismatch
## between the writer and the reader.
static func region_reward_claim_key(region_id: String, kind: String) -> String:
	return "%s:%s" % [region_id, kind]

static func is_region_reward_claimed(claimed_region_rewards: Array, region_id: String, kind: String) -> bool:
	return claimed_region_rewards.has(region_reward_claim_key(region_id, kind))
