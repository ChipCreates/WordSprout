class_name BloomEvents
extends RefCounted

## Ported from the original WordSprout's src/bloomEvents.ts. A typed
## bloom-presentation event so every bloom-triggering action (water,
## fertilize, bulk water-all-ready) feeds one shared celebration UI
## consistently, scaled by rarity tier. Deliberately parallel to lifetime
## bloom-count/rarity-tier-tracking (that's GardenManager's job in this
## port, mirroring registerBlooms in the original) -- this module is
## one-shot presentation only.

static var _sequence: int = 0

## occurrence: {"plant_id", "plant_name", "tier", "bounty"}.
## Returns the same dict plus a stable "id" -- stamped as a batch (not one
## at a time) so bulk-water's several simultaneous blooms get their ids
## assigned together, in bloom order, rather than interleaving with an
## unrelated action's id.
static func make_bloom_events(occurrences: Array) -> Array:
	var events := []
	for occurrence in occurrences:
		var event: Dictionary = occurrence.duplicate()
		event["id"] = "bloom-%d-%d" % [Time.get_ticks_msec(), _sequence]
		_sequence += 1
		events.append(event)
	return events

# WordSprout ships 7 plant rarity tiers but the reward-intensity scale only
# has 5 levels -- Legendary and above are deliberately compressed into
# "exceptional" (reserved for the rarest, biggest moments).
const TIER_INTENSITY := {
	"Common": "small",
	"Rare": "small",
	"Epic": "medium",
	"Mythic": "major",
	"Legendary": "exceptional",
	"Ascended": "exceptional",
	"Cosmic": "exceptional",
}

## Resolves a plant's rarity tier to the reward-intensity scale. Falls back
## to "small" for an unrecognized tier rather than erroring -- bloom
## presentation is cosmetic.
static func bloom_intensity(tier: String) -> String:
	return TIER_INTENSITY.get(tier, "small")
