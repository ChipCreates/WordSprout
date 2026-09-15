class_name Stages
extends RefCounted

## Required games grow with progression, including beyond the campaign.
## Sparse authored stages customize games within the same progression floor.

const STAGES_PATH := "res://data/stages.json"
static func required_game_count_for_level(level: int) -> int:
	if level <= 5:
		return 3
	if level <= 10:
		return 5
	return 10 * floori(float(level - 1) / 10.0)

static var _stages_by_level: Dictionary = {}
static var _loaded := false

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(STAGES_PATH):
		return
	var file := FileAccess.open(STAGES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		_stages_by_level = parsed

## Returns {"level": int, "games": Array[Dictionary]}. Sparse on purpose --
## data/stages.json only needs entries for levels with authored multi-game
## content; every level gets at least its progression-band required count.
static func get_stage(level: int) -> Dictionary:
	_ensure_loaded()
	var key := str(level)
	var games: Array = _stages_by_level.get(key, []).duplicate(true)
	var required_count := 0
	for game in games:
		if bool(game.get("required", true)):
			required_count += 1
	while required_count < required_game_count_for_level(level):
		games.append(_default_game(level, games.size()))
		required_count += 1
	return { "level": level, "games": games }

static func _default_game(level: int, index: int = 0) -> Dictionary:
	return {
		"id": "%d-%d" % [level, index],
		"kind": "standard",
		"required": true,
		"word_source": {} if index == 0 else {"level": level + index},
		"difficulty_override": {} if index == 0 else {"diagonal_probability_delta": minf(0.2, 0.05 * index)},
		"visual_theme_key": null,
		"modifier": null,
		"xp_multiplier": 1.0 + minf(0.4, 0.1 * index),
		"mastery_weight": 1.0,
	}

## True once every `required` game in `stage["games"]` has its index present
## in `games_completed`. XP rank promotions never bypass this level gate.
static func all_required_games_completed(stage: Dictionary, games_completed: Array) -> bool:
	var games: Array = stage.get("games", [])
	for index in range(games.size()):
		var game: Dictionary = games[index]
		if bool(game.get("required", true)) and not games_completed.has(index):
			return false
	return true

static func next_required_game_index(stage: Dictionary, games_completed: Array) -> int:
	for index in range(stage["games"].size()):
		if bool(stage["games"][index].get("required", true)) and not games_completed.has(index):
			return index
	return 0

## Applies an authored game's difficulty override and optional modifier in a
## deterministic order. Modifiers may be a direct RegionTuning-style bias or
## {"difficulty_bias": Dictionary} for future semantic modifier metadata.
static func apply_game_tuning(base: Dictionary, game: Dictionary) -> Dictionary:
	var result: Dictionary = base.duplicate(true)
	var difficulty_override: Variant = game.get("difficulty_override", {})
	if difficulty_override is Dictionary and not difficulty_override.is_empty():
		result = RegionTuning.apply_region_difficulty_bias(result, difficulty_override)
	var modifier: Variant = game.get("modifier", null)
	if modifier is Dictionary:
		var modifier_bias: Variant = modifier.get("difficulty_bias", modifier)
		if modifier_bias is Dictionary and not modifier_bias.is_empty():
			result = RegionTuning.apply_region_difficulty_bias(result, modifier_bias)
	return result
