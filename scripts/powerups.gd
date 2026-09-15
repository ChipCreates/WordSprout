class_name Powerups
extends RefCounted

## Ported from the original WordSprout's src/powerups.ts. 6 purchasable
## tactical powerups, their costs/descriptions, and charge-count inventory
## helpers. Charges are purchased with Seeds and consumed by the puzzle screen.

const POWERUP_IDS: Array[String] = [
	"single-letter-sprout", "lumina-cyclone", "super-root",
	"bioluminescent-compass", "flora-spectrometer", "nitrogen-booster",
]

const POWERUP_DEFINITIONS := {
	"single-letter-sprout": {
		"id": "single-letter-sprout", "title": "Single Letter Sprout", "short_label": "Hint",
		"description": "Highlights the first letter of a target word", "cost": 50,
		"image": "res://assets/powerups/sprout_radar.png",
	},
	"lumina-cyclone": {
		"id": "lumina-cyclone", "title": "Lumina Cyclone", "short_label": "Shuffle",
		"description": "Mixes the board while keeping your progress", "cost": 100,
		"image": "res://assets/powerups/lumina_cyclone.png",
	},
	"super-root": {
		"id": "super-root", "title": "Super Root Hint", "short_label": "Solve word",
		"description": "Reveals and solves one target word", "cost": 250,
		"image": "res://assets/powerups/root_tunneler.png",
	},
	"bioluminescent-compass": {
		"id": "bioluminescent-compass", "title": "Bioluminescent Compass", "short_label": "Compass",
		"description": "Points toward the next word", "cost": 350,
		"image": "res://assets/powerups/bioluminescent_compass.png",
	},
	"flora-spectrometer": {
		"id": "flora-spectrometer", "title": "Flora Spectrometer", "short_label": "Spectrometer",
		"description": "Highlights the starting cell of every unfound word", "cost": 500,
		"image": "res://assets/powerups/flora_spectrometer.png",
	},
	"nitrogen-booster": {
		"id": "nitrogen-booster", "title": "Nitrogen Booster", "short_label": "Double Seeds",
		"description": "Doubles your seed rewards for this level", "cost": 600,
		"image": "res://assets/powerups/nitrogen_booster.png",
	},
}

static func default_inventory() -> Dictionary:
	var inventory := {}
	for id in POWERUP_IDS:
		inventory[id] = 0
	return inventory

## Coerces a persisted/partial value into a valid inventory shape.
static func normalize_inventory(value: Variant) -> Dictionary:
	var source: Dictionary = value if value is Dictionary else {}
	var result := {}
	for id in POWERUP_IDS:
		var raw: Variant = source.get(id)
		result[id] = max(0, int(floor(raw))) if (raw is int or raw is float) else 0
	return result

static func add_charge(inventory: Dictionary, powerup_id: String) -> Dictionary:
	var next: Dictionary = inventory.duplicate()
	if not POWERUP_DEFINITIONS.has(powerup_id):
		return next
	next[powerup_id] = int(inventory.get(powerup_id, 0)) + 1
	return next

## Returns {"inventory": Dictionary, "consumed": bool}.
static func consume_charge(inventory: Dictionary, powerup_id: String) -> Dictionary:
	if not POWERUP_DEFINITIONS.has(powerup_id):
		return { "inventory": inventory, "consumed": false }
	if int(inventory.get(powerup_id, 0)) <= 0:
		return { "inventory": inventory, "consumed": false }
	var next: Dictionary = inventory.duplicate()
	next[powerup_id] = int(inventory[powerup_id]) - 1
	return { "inventory": next, "consumed": true }

## Returns {"seeds": int, "inventory": Dictionary, "purchased": bool}.
static func purchase_charge(seeds: int, inventory: Dictionary, powerup_id: String) -> Dictionary:
	if not POWERUP_DEFINITIONS.has(powerup_id):
		return { "seeds": seeds, "inventory": inventory, "purchased": false }
	var cost: int = POWERUP_DEFINITIONS[powerup_id]["cost"]
	if seeds < cost:
		return { "seeds": seeds, "inventory": inventory, "purchased": false }
	return { "seeds": seeds - cost, "inventory": add_charge(inventory, powerup_id), "purchased": true }
