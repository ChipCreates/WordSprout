class_name PlayerProgression
extends RefCounted

## Player-level XP/Rank progression -- part of the progression redesign
## (Stage/XP/Mastery separation). Used by gameplay and the sidebar; stage
## content remains independently data-driven.
## yet. Shaped as a drop-in sibling of BotanistRanks (same function names,
## same return shapes minus a "level" field -- XP promotions aren't tied to
## a level number the way the old level-driven rank was) so that retiring
## BotanistRanks later is a mechanical swap, not a rewrite. See the
## progression redesign proposal for the full design rationale.
##
## XP answers "how experienced is this player?", not "how far through the
## campaign are they?" -- every source below is an action or a discovery,
## never passive ownership (e.g. no XP for merely owning N plants).

const XP_SOURCES := {
	"base_completion": 100,
	"bonus_word": 8,
	"no_hint": 25,
	"seed_discovery": 5,
	"new_rarity_tier": 50, # one-time grant, see GardenManager.register_blooms
}

## Region-banded XP scaling, mirroring Regions.REGIONS' own banded seed
## rewards (150/200/250/300/400/750 across the 6 regions) rather than
## inventing a new continuous per-level curve. Applied on top of the
## challenge-difficulty modifier, not instead of it.
const REGION_XP_MULTIPLIER := {
	"glowing-grove": 1.0,
	"sunlit-falls": 1.15,
	"crystal-conservatory": 1.3,
	"mosswood-hollows": 1.45,
	"cloudreach-summit": 1.6,
	"verdant-beyond": 1.85,
}

## Provisional ladder/thresholds -- names and bands are placeholders pending
## real playtesting data, but the architecture never hardcodes rank names
## anywhere else; this table is the one place to retune them.
const RANKS: Array[Dictionary] = [
	{ "title": "Seedling", "min_xp": 0, "max_xp": 499 },
	{ "title": "Sprout", "min_xp": 500, "max_xp": 1499 },
	{ "title": "Sapling", "min_xp": 1500, "max_xp": 3499 },
	{ "title": "Gardener", "min_xp": 3500, "max_xp": 6999 },
	{ "title": "Botanist", "min_xp": 7000, "max_xp": 12999 },
	{ "title": "Naturalist", "min_xp": 13000, "max_xp": 21999 },
	{ "title": "Master Gardener", "min_xp": 22000, "max_xp": -1 }, # -1 == no cap (terminal rank)
]

## breakdown: {"bonus_words": int, "no_hint": bool, "seed_discoveries": int}.
## base_completion is always included -- every completion earns it.
## Example: {"bonus_words": 5, "no_hint": true, "seed_discoveries": 3} with
## challenge_modifier 1.0 and no region == 100 + 40 + 25 + 15 == 180 XP,
## matching the worked example in the progression redesign proposal.
static func calculate_xp(breakdown: Dictionary, challenge_modifier: float = 1.0, region_id: String = "") -> int:
	var subtotal := float(XP_SOURCES["base_completion"])
	subtotal += int(breakdown.get("bonus_words", 0)) * float(XP_SOURCES["bonus_word"])
	subtotal += int(breakdown.get("seed_discoveries", 0)) * float(XP_SOURCES["seed_discovery"])
	if bool(breakdown.get("no_hint", false)):
		subtotal += float(XP_SOURCES["no_hint"])
	subtotal *= challenge_modifier
	subtotal *= float(REGION_XP_MULTIPLIER.get(region_id, 1.0))
	return int(round(subtotal))

static func get_rank(xp: int) -> Dictionary:
	var safe_xp: int = maxi(0, xp)
	for rank in RANKS:
		var max_xp: int = rank["max_xp"]
		if safe_xp >= rank["min_xp"] and (max_xp == -1 or safe_xp <= max_xp):
			return rank
	return RANKS[0]

static func get_rank_progress(xp: int) -> float:
	var rank: Dictionary = get_rank(xp)
	var max_xp: int = rank["max_xp"]
	if max_xp == -1:
		return 1.0
	var span: int = max_xp - int(rank["min_xp"]) + 1
	var safe_xp: int = maxi(0, xp)
	return clampf(float(safe_xp - int(rank["min_xp"]) + 1) / float(span), 0.0, 1.0)

## Detects a rank-up between two XP totals, for a "rank-promotion"
## presentation event -- null if the rank didn't change. Returned shape
## presentation_celebration.gd's "rank-promotion" case only reads
## promotion.to.title, so no presentation changes are needed.
static func get_promotion(old_xp: int, new_xp: int) -> Variant:
	var from: Dictionary = get_rank(old_xp)
	var to: Dictionary = get_rank(new_xp)
	if from["title"] == to["title"]:
		return null
	return { "from": from, "to": to }
