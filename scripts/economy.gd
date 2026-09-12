class_name Economy
extends RefCounted

## Ported from the original WordSprout's src/economy.ts. Single source of
## truth for plant purchase/bloom/fertilizer seed math, plus flat-priced
## cosmetic store items -- centralized so no screen computes its own copy of
## a price and drifts from what actually gets charged.

const STARTER_PLANT_ID := "moss-sprout"
const STARTER_BLOOM_BOUNTY := 50
const PURCHASED_BLOOM_REBATE_RATE := 0.5
const FERTILIZER_RATE := 0.1
const MIN_FERTILIZER_COST := 25
const FERTILIZER_ROUNDING := 5

## Ported from src/gameMechanics.ts's REWARDS -- housed here as this port's
## canonical economy-constants home (see GardenCare's header for the same
## reasoning re: GARDEN_WATERING_COOLDOWN_MS).
const REWARDS := {
	"BONUS_WORD_SEEDS": 10,
	"LEVEL_COMPLETE_SEEDS": 50,
	"REPLAY_COMPLETE_SEEDS": 10,
}

static func _round_readable(value: float) -> int:
	return max(FERTILIZER_ROUNDING, int(round(value / FERTILIZER_ROUNDING)) * FERTILIZER_ROUNDING)

## `plant` needs at least {"id": String, "seed_cost": int}. Returns
## {"purchase_cost": int, "bloom_bounty": int, "fertilizer_cost": int}.
static func get_plant_economy(plant: Dictionary) -> Dictionary:
	var plant_id: String = plant["id"]
	var seed_cost: int = plant["seed_cost"]
	var purchase_cost: int = 0 if plant_id == STARTER_PLANT_ID else seed_cost
	var bloom_bounty: int = STARTER_BLOOM_BOUNTY if plant_id == STARTER_PLANT_ID else _round_readable(purchase_cost * PURCHASED_BLOOM_REBATE_RATE)
	var fertilizer_cost: int = max(MIN_FERTILIZER_COST, _round_readable(purchase_cost * FERTILIZER_RATE))
	return { "purchase_cost": purchase_cost, "bloom_bounty": bloom_bounty, "fertilizer_cost": fertilizer_cost }

## Net seed profit/loss for growing one plant through N fertilizer
## applications (bounty - purchase - fertilizer costs).
static func path_net_seeds(plant: Dictionary, fertilizer_applications: int) -> int:
	var economy: Dictionary = get_plant_economy(plant)
	return economy["bloom_bounty"] - economy["purchase_cost"] - economy["fertilizer_cost"] * fertilizer_applications

## Cosmetic/collectible store items -- one-time unlocks with no gameplay
## effect.
const COSMETIC_DEFINITIONS := {
	"autumn-theme": { "id": "autumn-theme", "title": "Autumn Canopy Theme", "cost": 800 },
	"ocean-theme": { "id": "ocean-theme", "title": "Ocean Trench Theme", "cost": 800 },
	"golden-crest": { "id": "golden-crest", "title": "Golden Sprout Crest", "cost": 1500 },
}
