class_name PlantAffliction
extends RefCounted

## Ported from the original WordSprout's src/plantAffliction.ts. Domain
## state for garden diseases/infestations -- deliberately separate from any
## art/presentation concern (PlantsCatalog stays presentation-only). Owns
## whether and why a plant is sick, never touches art.

const AFFLICTION_TYPES: Array[String] = ["blight", "mildew", "aphids", "slugs"]

const AFFLICTION_DEFINITIONS := {
	"blight": { "name": "Blight", "description": "Dark blotches are spreading across the leaves." },
	"mildew": { "name": "Powdery Mildew", "description": "A dusty white coating is dulling the leaves." },
	"aphids": { "name": "Aphids", "description": "Aphids have moved in and are multiplying." },
	"slugs": { "name": "Slugs", "description": "Slugs are chewing ragged holes through the leaves." },
}

const SEVERITY_LABELS := { 1: "At Risk", 2: "Struggling", 3: "Critical" }

## A plant is "neglected" -- and therefore eligible to fall sick -- once
## it's gone this many watering cooldowns without being watered.
const NEGLECT_WATER_MULTIPLIER := 3
## Per-puzzle-completion onset roll for each eligible neglected plant.
const ONSET_CHANCE := 0.15
## puzzles_since_onset thresholds for severity 1->2 and 2->3. Severity never
## advances past 3 -- consequences only ever land on puzzles actually
## played, never on elapsed real time.
const ESCALATE_AT := [3, 6]
## Flat Seed refund for deliberately composting a severity-3 plant. Always
## player-initiated -- a plant is never removed automatically.
const COMPOST_REFUND_SEEDS := 40

const GARDENING_CATEGORY_NAME := "Gardening"
static var _garden_vocabulary: Dictionary = {}

static func _ensure_garden_vocabulary_loaded() -> void:
	if not _garden_vocabulary.is_empty():
		return
	var category: Variant = CategoryLoader.get_category_by_name(GARDENING_CATEGORY_NAME)
	if category == null:
		return
	for word in category["words"]:
		_garden_vocabulary[String(word).to_upper()] = true

## The cure-trigger vocabulary IS the Gardening category's word list, reused
## directly rather than duplicated. Cures come from finding any of these
## words as a bonus word in ANY puzzle's category, not gated behind landing
## a Gardening-category puzzle specifically.
static func is_garden_vocabulary(word: String) -> bool:
	_ensure_garden_vocabulary_loaded()
	return _garden_vocabulary.has(word.to_upper())

static func create_affliction_state() -> Dictionary:
	return {}

## Called once per puzzle completion. Advances every untreated affliction
## (escalating severity at ESCALATE_AT, capped at 3) and rolls fresh onset
## for each eligible neglected plant that isn't already sick.
static func advance_afflictions_on_puzzle_complete(state: Dictionary, eligible_for_onset_plant_ids: Array, rng: RandomNumberGenerator) -> Dictionary:
	var next := {}
	for plant_id in state:
		var affliction: Dictionary = state[plant_id]
		var puzzles_since_onset: int = affliction["puzzles_since_onset"] + 1
		var severity: int = affliction["severity"]
		if severity == 1 and puzzles_since_onset >= ESCALATE_AT[0]:
			severity = 2
		if severity == 2 and puzzles_since_onset >= ESCALATE_AT[1]:
			severity = 3
		next[plant_id] = { "type": affliction["type"], "severity": severity, "puzzles_since_onset": puzzles_since_onset }
	for plant_id in eligible_for_onset_plant_ids:
		if next.has(plant_id):
			continue
		if rng.randf() < ONSET_CHANCE:
			var affliction_type: String = AFFLICTION_TYPES[rng.randi_range(0, AFFLICTION_TYPES.size() - 1)]
			next[plant_id] = { "type": affliction_type, "severity": 1, "puzzles_since_onset": 0 }
	return next

## Clears a plant's affliction. Shared by both the Treat and Compost
## actions -- the caller decides the seed-refund/growth-reset side effects
## for compost.
static func clear_affliction(state: Dictionary, plant_id: String) -> Dictionary:
	if not state.has(plant_id):
		return state
	var rest: Dictionary = state.duplicate()
	rest.erase(plant_id)
	return rest

static func is_neglected(last_watered: int, now: int, cooldown_ms: int) -> bool:
	return now - last_watered >= cooldown_ms * NEGLECT_WATER_MULTIPLIER
