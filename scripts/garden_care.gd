class_name GardenCare
extends RefCounted

## Ported from the original WordSprout's src/gardenCare.ts: a single,
## generic "your garden needs attention" signal, deliberately not a
## per-plant breakdown -- a player with many plants sharing the same
## cooldown could otherwise come back to a wall of individual lines. This
## stays the same size regardless of garden size; purely informational.
##
## GARDEN_WATERING_COOLDOWN_MS lives here rather than a ported
## gameMechanics.gd -- the original defines it in src/gameMechanics.ts
## (a general "game mechanics constants" grab-bag alongside unrelated things
## like letter-fill frequency, most of which already live in
## puzzle_generator.gd in this port). This is its canonical home in the
## Godot port; PlantAffliction's neglect check and the Garden scene's water
## action both reference it from here.

const GARDEN_WATERING_COOLDOWN_MS := 2 * 60 * 60 * 1000 # 2 hours

## `check` fields: owned_plants (Array[String]), growth_by_plant
## (Dictionary), watered_timestamps (Dictionary), afflictions (Dictionary),
## seeds (int), now (int, ms).
static func garden_needs_tending(check: Dictionary) -> bool:
	var owned_plants: Array = check["owned_plants"]
	var growth_by_plant: Dictionary = check["growth_by_plant"]
	var afflictions: Dictionary = check["afflictions"]
	var watered_timestamps: Dictionary = check["watered_timestamps"]
	var now: int = check["now"]
	var seeds: int = check["seeds"]

	var growing_unafflicted: Array = []
	for plant in PlantsCatalog.PLANTS:
		var plant_id: String = plant["id"]
		if not owned_plants.has(plant_id):
			continue
		if growth_by_plant.get(plant_id, 0) >= 100:
			continue
		if afflictions.has(plant_id):
			continue
		growing_unafflicted.append(plant)

	# The same "ready to water again" threshold water_all_ready itself uses
	# -- NOT PlantAffliction.is_neglected, which requires several times
	# longer (it's judging affliction-onset risk, a stricter and unrelated
	# question from "is it due for a routine watering").
	for plant in growing_unafflicted:
		var plant_id: String = plant["id"]
		if now - int(watered_timestamps.get(plant_id, 0)) >= GARDEN_WATERING_COOLDOWN_MS:
			return true

	for plant in growing_unafflicted:
		if seeds >= Economy.get_plant_economy(plant)["fertilizer_cost"]:
			return true
	return false
