class_name Achievements
extends RefCounted

## Ported from the original WordSprout's src/achievements.ts. 28
## achievements (12 "legacy" ones with no family/tier, plus 16 newer tiered
## ones across 7 families) evaluated as pure predicates over a lifetime
## stats snapshot.
##
## `stats` Dictionary fields (snake_case of AchievementStats): levels_completed,
## seeds, categories_seen, found_diagonal (bool), total_categories,
## bonus_words_found, levels_completed_without_hint, max_bonus_words_in_level,
## reverse_words_found, plants_bloomed, bloomed_rarity_tiers (count of
## DISTINCT tiers ever bloomed, not a raw bloom counter), unique_categories_completed,
## powerups_used.
##
## Each achievement: {id, name, description, icon, image (optional),
## max_progress, get_progress: Callable(stats)->int, family (optional),
## tier (optional), actionable_copy (optional)}. Built lazily since GDScript
## `const` can't hold Callables/lambdas.

static var _achievements: Array = []

static func _capped(value: float, max_value: float) -> float:
	return min(max_value, value)

static func _ensure_built() -> void:
	if not _achievements.is_empty():
		return
	_achievements = [
		{ "id": "night-bloomer", "name": "First Bloom", "description": "Complete your first puzzle level", "icon": "🌙", "image": "night-bloomer.png", "max_progress": 1, "get_progress": func(s): return 1 if s["levels_completed"] >= 1 else 0 },
		{ "id": "petal-poet", "name": "Petal Poet", "description": "Discover 8 unique word categories", "icon": "🍁", "image": "petal-poet.png", "max_progress": 8, "get_progress": func(s): return _capped(s["categories_seen"], 8) },
		{ "id": "midnight-sun", "name": "Diagonal Detective", "description": "Find a word placed diagonally on the board", "icon": "↗️", "image": "midnight-sun.png", "max_progress": 1, "get_progress": func(s): return 1 if s["found_diagonal"] else 0 },
		{ "id": "sunlight-harvester", "name": "Sunlight Harvester", "description": "Discover 5 bonus words that were not on the list", "icon": "☀️", "image": "sunlight-harvester.png", "max_progress": 5, "get_progress": func(s): return _capped(s["bonus_words_found"], 5) },
		{ "id": "bloom-herald", "name": "Bloom Herald", "description": "Reach a balance of 1,000 Seeds", "icon": "🌱", "image": "bloom-herald.png", "max_progress": 1000, "get_progress": func(s): return _capped(s["seeds"], 1000) },
		{ "id": "nimble-planter", "name": "Nimble Planter", "description": "Complete 5 levels without using a hint", "icon": "🌱", "image": "nimble-planter.png", "max_progress": 5, "get_progress": func(s): return _capped(s["levels_completed_without_hint"], 5) },
		{ "id": "word-weaver", "name": "Word Weaver", "description": "Find 3 bonus words in a single level", "icon": "🕸️", "image": "word-weaver.png", "max_progress": 3, "get_progress": func(s): return _capped(s["max_bonus_words_in_level"], 3) },
		{ "id": "root-master", "name": "Root Master", "description": "Find a word in reverse", "icon": "🌳", "image": "root-master.png", "max_progress": 1, "get_progress": func(s): return 1 if s["reverse_words_found"] > 0 else 0 },
		{ "id": "solar-scribe", "name": "Solar Scribe", "description": "Bloom the starter plant", "icon": "☀️", "image": "solar-scribe.png", "max_progress": 1, "get_progress": func(s): return 1 if s["plants_bloomed"] > 0 else 0 },
		{ "id": "verdant-voyager", "name": "Verdant Voyager", "description": "Bloom plants from 3 rarity tiers", "icon": "🌲", "image": "world-traveler.png", "max_progress": 3, "get_progress": func(s): return _capped(s["bloomed_rarity_tiers"], 3) },
		{ "id": "moss-mystic", "name": "Moss Mystic", "description": "Use a tactical power-up successfully", "icon": "🔮", "image": "moss-mystic.png", "max_progress": 1, "get_progress": func(s): return 1 if s["powerups_used"] > 0 else 0 },
		{ "id": "categories-completed-10", "name": "Garden Cartographer", "description": "Complete levels in 10 unique categories", "icon": "💧", "image": "daily-dew.png", "max_progress": 10, "get_progress": func(s): return _capped(s["unique_categories_completed"], 10) },

		{ "id": "level-clears-10", "name": "Pathfinder", "description": "Complete 10 puzzle levels", "icon": "🌿", "image": "level-clears-10.png", "max_progress": 10, "get_progress": func(s): return _capped(s["levels_completed"], 10), "family": "level-clears", "tier": "bronze", "actionable_copy": "Complete 10 levels." },
		{ "id": "level-clears-25", "name": "Grove Walker", "description": "Complete 25 puzzle levels", "icon": "🌿", "image": "level-clears-25.png", "max_progress": 25, "get_progress": func(s): return _capped(s["levels_completed"], 25), "family": "level-clears", "tier": "silver", "actionable_copy": "Complete 25 levels." },
		{ "id": "level-clears-50", "name": "Zenith Climber", "description": "Complete 50 puzzle levels", "icon": "⛰️", "image": "level-clears-50.png", "max_progress": 50, "get_progress": func(s): return _capped(s["levels_completed"], 50), "family": "level-clears", "tier": "gold", "actionable_copy": "Complete 50 levels." },
		{ "id": "level-clears-100", "name": "Canopy Legend", "description": "Complete 100 puzzle levels", "icon": "🌿", "image": "level-clears-100.png", "max_progress": 100, "get_progress": func(s): return _capped(s["levels_completed"], 100), "family": "level-clears", "tier": "exceptional", "actionable_copy": "Complete 100 levels." },
		{ "id": "bonus-words-25", "name": "Wildword Collector", "description": "Discover 25 bonus words", "icon": "✨", "image": "bonus-words-25.png", "max_progress": 25, "get_progress": func(s): return _capped(s["bonus_words_found"], 25), "family": "bonus-words", "tier": "silver", "actionable_copy": "Find 25 words that are not on the list." },
		{ "id": "bonus-words-100", "name": "Bonus Botanist", "description": "Discover 100 bonus words", "icon": "✨", "image": "bonus-words-100.png", "max_progress": 100, "get_progress": func(s): return _capped(s["bonus_words_found"], 100), "family": "bonus-words", "tier": "gold", "actionable_copy": "Find 100 bonus words." },
		{ "id": "categories-30", "name": "World Rooted", "description": "Explore 30 unique word categories", "icon": "🗺️", "image": "categories-30.png", "max_progress": 30, "get_progress": func(s): return _capped(s["categories_seen"], 30), "family": "categories", "tier": "silver", "actionable_copy": "Explore 30 categories." },
		{ "id": "categories-all", "name": "Flora Atlas", "description": "Explore every available word category", "icon": "🗺️", "image": "categories-all.png", "max_progress": 1, "get_progress": func(s): return 1 if s["total_categories"] > 0 and s["categories_seen"] >= s["total_categories"] else 0, "family": "categories", "tier": "exceptional", "actionable_copy": "Explore every available category." },
		{ "id": "hint-free-20", "name": "Quiet Gardener", "description": "Complete 20 levels without using a hint", "icon": "🌱", "image": "hint-free-20.png", "max_progress": 20, "get_progress": func(s): return _capped(s["levels_completed_without_hint"], 20), "family": "hint-free", "tier": "silver", "actionable_copy": "Complete 20 levels without hints." },
		{ "id": "hint-free-50", "name": "Instinctive Cultivator", "description": "Complete 50 levels without using a hint", "icon": "🌱", "image": "hint-free-50.png", "max_progress": 50, "get_progress": func(s): return _capped(s["levels_completed_without_hint"], 50), "family": "hint-free", "tier": "gold", "actionable_copy": "Complete 50 levels without hints." },
		{ "id": "plants-bloomed-5", "name": "Garden Tender", "description": "Bloom 5 plants", "icon": "🌸", "image": "plants-bloomed-5.png", "max_progress": 5, "get_progress": func(s): return _capped(s["plants_bloomed"], 5), "family": "plants-bloomed", "tier": "silver", "actionable_copy": "Bloom 5 plants." },
		{ "id": "plants-bloomed-20", "name": "Conservatory Keeper", "description": "Bloom 20 plants", "icon": "🌸", "image": "plants-bloomed-20.png", "max_progress": 20, "get_progress": func(s): return _capped(s["plants_bloomed"], 20), "family": "plants-bloomed", "tier": "gold", "actionable_copy": "Bloom 20 plants." },
		{ "id": "powerups-used-10", "name": "Toolwise", "description": "Use 10 tactical power-ups", "icon": "🧰", "image": "powerups-used-10.png", "max_progress": 10, "get_progress": func(s): return _capped(s["powerups_used"], 10), "family": "powerups-used", "tier": "silver", "actionable_copy": "Use 10 tactical power-ups." },
		{ "id": "powerups-used-50", "name": "Field Master", "description": "Use 50 tactical power-ups", "icon": "🧰", "image": "powerups-used-50.png", "max_progress": 50, "get_progress": func(s): return _capped(s["powerups_used"], 50), "family": "powerups-used", "tier": "gold", "actionable_copy": "Use 50 tactical power-ups." },
		{ "id": "reverse-words-10", "name": "Root Reverser", "description": "Find 10 words in reverse", "icon": "↩️", "image": "reverse-words-10.png", "max_progress": 10, "get_progress": func(s): return _capped(s["reverse_words_found"], 10), "family": "reverse-words", "tier": "silver", "actionable_copy": "Find 10 words in reverse." },
		{ "id": "reverse-words-50", "name": "Mirror Grove", "description": "Find 50 words in reverse", "icon": "↩️", "image": "reverse-words-50.png", "max_progress": 50, "get_progress": func(s): return _capped(s["reverse_words_found"], 50), "family": "reverse-words", "tier": "gold", "actionable_copy": "Find 50 words in reverse." },
	]

static func get_achievements() -> Array:
	_ensure_built()
	return _achievements

static func get_achievement_by_id(achievement_id: String) -> Variant:
	_ensure_built()
	for achievement in _achievements:
		if achievement["id"] == achievement_id:
			return achievement
	return null

## Returns the ids of every achievement whose progress has reached its
## max_progress for the given stats snapshot -- the currently-unlockable
## set. The caller diffs against previously-unlocked ids to detect new
## unlocks (see GameState.data["unlocked_achievements"]).
static func evaluate_achievements(stats: Dictionary) -> Array:
	_ensure_built()
	var unlocked := []
	for achievement in _achievements:
		var progress: float = achievement["get_progress"].call(stats)
		if progress >= achievement["max_progress"]:
			unlocked.append(achievement["id"])
	return unlocked
