class_name BotanistRanks
extends RefCounted

## Ported from the original WordSprout's src/botanistRanks.ts. A
## level-driven player title/avatar progression, separate from puzzle-region
## progression and gating nothing mechanically -- purely a status/identity
## display. Progression is a pure function of level (no separate XP
## currency); a promotion event fires only when crossing a rank boundary.

const RANKS: Array[Dictionary] = [
	{ "title": "Seedling Scout", "avatar_index": 0, "min_level": 1, "max_level": 3 },
	{ "title": "Moss Tender", "avatar_index": 1, "min_level": 4, "max_level": 6 },
	{ "title": "Fern Forager", "avatar_index": 2, "min_level": 7, "max_level": 9 },
	{ "title": "Moonlit Keeper", "avatar_index": 3, "min_level": 10, "max_level": 12 },
	{ "title": "Canopy Guide", "avatar_index": 4, "min_level": 13, "max_level": 16 },
	{ "title": "Glowgarden Warden", "avatar_index": 5, "min_level": 17, "max_level": 20 },
	{ "title": "Crystal Cultivator", "avatar_index": 6, "min_level": 21, "max_level": 25 },
	{ "title": "Starlight Sage", "avatar_index": 7, "min_level": 26, "max_level": 30 },
	{ "title": "Aurora Steward", "avatar_index": 8, "min_level": 31, "max_level": 40 },
	{ "title": "Cosmic Conservator", "avatar_index": 9, "min_level": 41, "max_level": -1 }, # -1 == no cap (terminal rank)
]

static func get_botanist_rank(level: int) -> Dictionary:
	var safe_level: int = max(1, int(floor(level)))
	for rank in RANKS:
		var max_level: int = rank["max_level"]
		if safe_level >= rank["min_level"] and (max_level == -1 or safe_level <= max_level):
			return rank
	return RANKS[0]

static func get_next_botanist_rank(level: int) -> Variant:
	var current: Dictionary = get_botanist_rank(level)
	for rank in RANKS:
		if rank["min_level"] > current["min_level"]:
			return rank
	return null

static func get_rank_progress(level: int) -> float:
	var rank: Dictionary = get_botanist_rank(level)
	var max_level: int = rank["max_level"]
	if max_level == -1:
		return 1.0
	var span: int = max_level - rank["min_level"] + 1
	var safe_level: int = max(1, int(floor(level)))
	return min(1.0, max(0.0, float(safe_level - rank["min_level"] + 1) / span))

## Detects a rank-up event between two levels, for triggering a promotion
## ceremony -- null if the rank didn't change.
static func get_botanist_promotion(previous_level: int, next_level: int) -> Variant:
	var from: Dictionary = get_botanist_rank(previous_level)
	var to: Dictionary = get_botanist_rank(next_level)
	if from["title"] == to["title"]:
		return null
	return { "from": from, "to": to, "level": max(1, int(floor(next_level))) }
