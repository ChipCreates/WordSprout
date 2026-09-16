class_name GardenManager
extends RefCounted

## Godot equivalent of the garden-related mutation logic that lives in the
## original WordSprout's src/hooks/useWordSearchGame.ts and
## src/components/GardenView.tsx (handleWaterPlant, handleFertilizePlant,
## treatPlant, compostAfflictedPlant, waterAllReady, registerBlooms). The
## pure domain modules (PlantAffliction, GardenCare, BloomEvents,
## PlantsCatalog, Economy) stay data/logic-only exactly like their
## originals; this is the one place that actually mutates GameState.data,
## same role the hook plays for React state.

const GROWTH_INCREMENT := 25

## Ephemeral bloom-presentation queue -- NOT persisted (the original keeps
## this in React component state, not SaveData, since it's a one-shot
## celebration cue, not save-worthy progress). A Garden screen reads and
## dismisses from this.
static var bloom_event_queue: Array = []

static func _now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000)

## Increments the lifetime bloom count and tracks which distinct rarity
## tiers have ever bloomed (for achievement purposes) -- the single
## implementation every bloom-triggering path goes through, mirroring
## registerBlooms in the original.
static func register_blooms(tiers: Array) -> void:
	if tiers.is_empty():
		return
	GameState.data["plants_bloomed"] = int(GameState.data.get("plants_bloomed", 0)) + tiers.size()
	var tier_ids: Array = GameState.data.get("bloomed_rarity_tier_ids", [])
	var granted_ids: Array = GameState.data.get("xp_granted_discovery_ids", [])
	for tier in tiers:
		if not tier_ids.has(tier):
			tier_ids.append(tier)
			# One-time XP grant for reaching a rarity tier for the first
			# time -- a discovery, not passive ownership, so it's granted
			# once ever and never again for the same tier.
			var discovery_id := "rarity-tier:%s" % tier
			if not granted_ids.has(discovery_id):
				granted_ids.append(discovery_id)
				GameState.data["xp"] = int(GameState.data.get("xp", 0)) + int(PlayerProgression.XP_SOURCES.get("new_rarity_tier", 50))
	GameState.data["bloomed_rarity_tier_ids"] = tier_ids
	GameState.data["xp_granted_discovery_ids"] = granted_ids

## `bloom`: {"plant_id", "plant_name", "tier", "bounty"}.
static func record_plant_bloom(bloom: Dictionary) -> void:
	register_blooms([bloom["tier"]])
	bloom_event_queue.append_array(BloomEvents.make_bloom_events([bloom]))
	GameState.record_field_note_event({ "kind": "plant_bloomed" })

static func dismiss_bloom_event(event_id: String) -> void:
	for i in range(bloom_event_queue.size()):
		if bloom_event_queue[i]["id"] == event_id:
			bloom_event_queue.remove_at(i)
			return

static func _current_growth(plant_id: String) -> float:
	return GameState.data.get("growth_by_plant", {}).get(plant_id, 0)

## Returns {"success": bool, "message": String, "bloomed": bool}.
static func water_plant(plant_id: String, plant_name: String, now: int = -1) -> Dictionary:
	if now < 0:
		now = _now_ms()
	var watered_timestamps: Dictionary = GameState.data.get("watered_timestamps", {})
	var last_watered: int = int(watered_timestamps.get(plant_id, 0))
	if now - last_watered < GardenCare.GARDEN_WATERING_COOLDOWN_MS:
		return { "success": false, "message": "This plant is already hydrated. Come back in 2 hours!", "bloomed": false }
	AudioManager.play_event("watering")

	var current_growth: float = _current_growth(plant_id)
	var new_growth: float = min(100, current_growth + GROWTH_INCREMENT)
	watered_timestamps[plant_id] = now
	GameState.data["watered_timestamps"] = watered_timestamps
	var growth_by_plant: Dictionary = GameState.data.get("growth_by_plant", {})
	growth_by_plant[plant_id] = new_growth
	GameState.data["growth_by_plant"] = growth_by_plant

	return _apply_bloom_if_crossed(plant_id, plant_name, current_growth, new_growth, "💧 %s grew 25%%. Keep nurturing it toward bloom!" % plant_name)

## Returns {"success": bool, "message": String, "bloomed": bool}.
static func fertilize_plant(plant_id: String, plant_name: String) -> Dictionary:
	var current_growth: float = _current_growth(plant_id)
	if current_growth >= 100:
		return { "success": false, "message": "This plant is already fully bloomed!", "bloomed": false }

	var plant: Variant = PlantsCatalog.get_plant_by_id(plant_id)
	var fertilizer_cost: int = Economy.get_plant_economy(plant)["fertilizer_cost"] if plant != null else Economy.MIN_FERTILIZER_COST
	if int(GameState.data.get("seeds", 0)) < fertilizer_cost:
		return { "success": false, "message": "Not enough Seeds for Botanical Fertilizer! (Costs %d Seeds) 🌱" % fertilizer_cost, "bloomed": false }
	AudioManager.play_event("fertilizing")
	GameState.data["seeds"] = int(GameState.data["seeds"]) - fertilizer_cost

	var new_growth: float = min(100, current_growth + GROWTH_INCREMENT)
	var growth_by_plant: Dictionary = GameState.data.get("growth_by_plant", {})
	growth_by_plant[plant_id] = new_growth
	GameState.data["growth_by_plant"] = growth_by_plant

	return _apply_bloom_if_crossed(plant_id, plant_name, current_growth, new_growth, "🧪 Fertilized! %s growth boosted by 25%%!" % plant_name)

## `batch`: deliberate, explicit opt-out of the per-plant presentation side
## effects (record_plant_bloom's field-note event, the "bloom" audio cue,
## and the major-bloom signature) for water_all_ready's use only. That
## caller is bulk-processing several plants as a single player action and
## already fires those same cues once for the whole batch afterward (see
## water_all_ready) -- BloomEvents.make_bloom_events is documented to stamp
## a batch's ids together rather than one at a time, so per-plant callers
## (water_plant/fertilize_plant, batch == false) keep doing it here exactly
## as before, while the batch caller collects the bloom occurrence fields
## from the returned Dictionary and applies the shared side effects itself.
static func _apply_bloom_if_crossed(plant_id: String, plant_name: String, previous_growth: float, new_growth: float, growth_message: String, batch: bool = false) -> Dictionary:
	if new_growth == 100 and previous_growth < 100:
		var plant: Variant = PlantsCatalog.get_plant_by_id(plant_id)
		var tier: String = plant["tier"] if plant != null else "Common"
		var bounty: int = Economy.get_plant_economy(plant)["bloom_bounty"] if plant != null else Economy.STARTER_BLOOM_BOUNTY
		GameState.data["seeds"] = int(GameState.data.get("seeds", 0)) + bounty
		if not batch:
			record_plant_bloom({ "plant_id": plant_id, "plant_name": plant_name, "tier": tier, "bounty": bounty })
			AudioManager.play_event("bloom")
			if BloomEvents.bloom_intensity(tier) == "exceptional":
				AudioManager.play_signature("major-bloom")
		return { "success": true, "message": "🎉 %s bloomed! +%d Seeds" % [plant_name, bounty], "bloomed": true, "plant_id": plant_id, "plant_name": plant_name, "tier": tier, "bounty": bounty }
	return { "success": true, "message": growth_message, "bloomed": false }

## Cures are never Seed-purchasable -- the only way to earn a charge is
## finding a gardening-related bonus word during play. Treating and
## composting are both deliberate player actions; neither ever happens
## automatically.
static func treat_plant(plant_id: String) -> bool:
	var remedy_charges: int = int(GameState.data.get("remedy_charges", 0))
	var afflictions: Dictionary = GameState.data.get("afflictions", {})
	if remedy_charges <= 0 or not afflictions.has(plant_id):
		return false
	GameState.data["remedy_charges"] = max(0, remedy_charges - 1)
	GameState.data["afflictions"] = PlantAffliction.clear_affliction(afflictions, plant_id)
	AudioManager.play_event("remedy-applied")
	return true

static func compost_plant(plant_id: String) -> bool:
	var afflictions: Dictionary = GameState.data.get("afflictions", {})
	var affliction: Dictionary = afflictions.get(plant_id, {})
	if affliction.is_empty() or affliction["severity"] < 3:
		return false
	GameState.data["afflictions"] = PlantAffliction.clear_affliction(afflictions, plant_id)
	var growth_by_plant: Dictionary = GameState.data.get("growth_by_plant", {})
	growth_by_plant[plant_id] = 0
	GameState.data["growth_by_plant"] = growth_by_plant
	GameState.data["seeds"] = int(GameState.data.get("seeds", 0)) + PlantAffliction.COMPOST_REFUND_SEEDS
	return true

## Waters every owned, growing plant past its cooldown in one action.
## Returns {"watered": int, "bloomed": int, "seeds": int}.
static func water_all_ready(now: int = -1) -> Dictionary:
	if now < 0:
		now = _now_ms()
	var owned_plants: Array = GameState.data.get("owned_plants", [])
	var growth_by_plant: Dictionary = GameState.data.get("growth_by_plant", {})
	var watered_timestamps: Dictionary = GameState.data.get("watered_timestamps", {})

	var ready_plants: Array = []
	for plant in PlantsCatalog.PLANTS:
		var plant_id: String = plant["id"]
		if not owned_plants.has(plant_id) or growth_by_plant.get(plant_id, 0) >= 100:
			continue
		if now - int(watered_timestamps.get(plant_id, 0)) >= GardenCare.GARDEN_WATERING_COOLDOWN_MS:
			ready_plants.append(plant)
	if ready_plants.is_empty():
		return { "watered": 0, "bloomed": 0, "seeds": 0 }

	var bloom_count := 0
	var total_bounty := 0
	var bloomed_occurrences: Array = []
	for plant in ready_plants:
		var plant_id: String = plant["id"]
		var current_growth: float = growth_by_plant.get(plant_id, 0)
		var new_growth: float = min(100, current_growth + GROWTH_INCREMENT)
		watered_timestamps[plant_id] = now
		growth_by_plant[plant_id] = new_growth
		# batch == true: this call already adds the bloom bounty to
		# GameState.data["seeds"] (same net total as the old inline
		# `+= total_bounty` below, just accrued per-plant instead of once
		# at the end) but skips record_plant_bloom/audio -- those fire once
		# for the whole batch after the loop instead of once per plant.
		var bloom_result: Dictionary = _apply_bloom_if_crossed(plant_id, plant["name"], current_growth, new_growth, "", true)
		if bloom_result["bloomed"]:
			bloom_count += 1
			total_bounty += int(bloom_result["bounty"])
			bloomed_occurrences.append({ "plant_id": bloom_result["plant_id"], "plant_name": bloom_result["plant_name"], "tier": bloom_result["tier"], "bounty": bloom_result["bounty"] })

	GameState.data["watered_timestamps"] = watered_timestamps
	GameState.data["growth_by_plant"] = growth_by_plant
	GameState.record_field_note_event({ "kind": "plant_watered" })
	AudioManager.play_event("watering")
	if bloom_count > 0:
		var tiers: Array = []
		for occurrence in bloomed_occurrences:
			tiers.append(occurrence["tier"])
		register_blooms(tiers)
		bloom_event_queue.append_array(BloomEvents.make_bloom_events(bloomed_occurrences))
		GameState.record_field_note_event({ "kind": "plant_bloomed" })
		AudioManager.play_event("bloom")
		for tier in tiers:
			if BloomEvents.bloom_intensity(tier) == "exceptional":
				AudioManager.play_signature("major-bloom")
				break

	return { "watered": ready_plants.size(), "bloomed": bloom_count, "seeds": total_bounty }

## Called once per puzzle completion (never on elapsed real time): escalates
## any already-sick plant and rolls fresh onset for owned, growing,
## unafflicted plants that have gone unwatered for a while. Returns the id
## of a newly-afflicted plant, or "" if none.
static func advance_puzzle_completion_afflictions(rng: RandomNumberGenerator, now: int = -1) -> String:
	if now < 0:
		now = _now_ms()
	var owned_plants: Array = GameState.data.get("owned_plants", [])
	var growth_by_plant: Dictionary = GameState.data.get("growth_by_plant", {})
	var afflictions: Dictionary = GameState.data.get("afflictions", {})
	var watered_timestamps: Dictionary = GameState.data.get("watered_timestamps", {})

	var eligible_for_onset: Array = []
	for plant_id in owned_plants:
		if growth_by_plant.get(plant_id, 0) >= 100:
			continue
		if afflictions.has(plant_id):
			continue
		if PlantAffliction.is_neglected(int(watered_timestamps.get(plant_id, 0)), now, GardenCare.GARDEN_WATERING_COOLDOWN_MS):
			eligible_for_onset.append(plant_id)

	var next: Dictionary = PlantAffliction.advance_afflictions_on_puzzle_complete(afflictions, eligible_for_onset, rng)
	var newly_afflicted_id := ""
	for plant_id in next:
		if not afflictions.has(plant_id):
			newly_afflicted_id = plant_id
			break
	GameState.data["afflictions"] = next
	return newly_afflicted_id

## True if `word` was earned as a garden-remedy charge (a gardening-category
## bonus word found during play).
static func maybe_earn_remedy_from_bonus_word(word: String) -> bool:
	if not PlantAffliction.is_garden_vocabulary(word):
		return false
	GameState.data["remedy_charges"] = int(GameState.data.get("remedy_charges", 0)) + 1
	return true
