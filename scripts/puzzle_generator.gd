class_name PuzzleGenerator
extends RefCounted

## Word-search grid generator, ported from the original WordSprout's
## src/puzzleGenerator.ts. Places target/bonus words on a grid in one of the
## 8 straight-line directions, scores the result against the difficulty
## profile, sanitizes filler letters via ContentSafety, and falls back to a
## guaranteed-valid (if plain) layout if no board clears the quality bar
## within the attempt budget.

const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1),
]

const MAX_GENERATION_ATTEMPTS := 20
const MAX_QUALITY_ATTEMPTS := 6
const QUALITY_THRESHOLD := 0.45

const ENGLISH_LETTER_FREQ := {
	"E": 12, "T": 9, "A": 8, "O": 8, "I": 7, "N": 7, "S": 6, "H": 6, "R": 6,
	"D": 4, "L": 4, "C": 3, "U": 3, "M": 3, "W": 2, "F": 2, "G": 2, "Y": 2,
	"P": 2, "B": 2, "V": 1, "K": 1, "J": 1, "X": 1, "Q": 1, "Z": 1,
}
static var _letter_pool: Array = []

static func _ensure_letter_pool() -> void:
	if _letter_pool.is_empty():
		for letter in ENGLISH_LETTER_FREQ:
			for i in range(ENGLISH_LETTER_FREQ[letter]):
				_letter_pool.append(letter)

## "hard" (Challenging) starts one cell bigger than "normal" (Standard) and
## caps two higher; "easy" starts smaller, caps lower, grows slower.
static func calculate_grid_size(level: int, mode: String = "normal") -> int:
	var base_size: int = 5 if mode == "hard" else (3 if mode == "easy" else 4)
	var cap: int = 12 if mode == "hard" else (8 if mode == "easy" else 10)
	var growth_every: int = 6 if mode == "easy" else 5
	return min(cap, base_size + int(floor(float(level - 1) / growth_every)))

static func get_puzzle_difficulty(level: int, mode: String, grid_size_override: int = -1) -> Dictionary:
	var size_mode := "hard" if mode == "challenging" else ("easy" if mode == "easy" else "normal")
	var grid_size: int = grid_size_override if grid_size_override > 0 else calculate_grid_size(level, size_mode)
	return {
		"grid_size": grid_size,
		"target_count": 3 if grid_size <= 3 else max(4, grid_size),
		"min_word_length": 3,
		"max_word_length": grid_size if grid_size <= 4 else grid_size - 1,
		"allowed_directions": DIRECTIONS,
		"board_shape": "rectangle",
		"cell_geometry": "square",
		"topology": "square-8",
		"path_turns": 0,
		"glyph_rotation_probability": 0.0,
		"reverse_word_probability": 0.2 if mode == "easy" else (0.55 if mode == "challenging" else 0.35),
		"diagonal_probability": 0.2 if mode == "easy" else (0.65 if mode == "challenging" else 0.52),
		"overlap_pressure": 0.25 if mode == "easy" else (0.75 if mode == "challenging" else 0.5),
		"bonus_candidate_count": min(grid_size, 8),
		"distractor_density": 0.25 if mode == "easy" else (0.75 if mode == "challenging" else 0.5),
	}

## Modest optional bonus goal from difficulty and usable board room.
static func get_bonus_goal_count(mode: String, grid_size: int, empty_cell_count: int, candidate_count: int) -> int:
	var difficulty_allowance: int = 1 if mode == "easy" else (2 if mode == "standard" else 3)
	var size_allowance: int = int(floor(float(max(0, grid_size - 4)) / 4.0))
	var space_per_bonus: int = max(3, int(ceil(grid_size * 0.75)))
	var space_allowance: int = int(floor(float(max(0, empty_cell_count)) / space_per_bonus))
	return max(0, min(candidate_count, difficulty_allowance + size_allowance, space_allowance))

static func get_random_fill_letter(placed_words: Array, rng: RandomNumberGenerator) -> String:
	_ensure_letter_pool()
	if placed_words.size() > 0 and rng.randf() < 0.4:
		var all_letters: String = "".join(PackedStringArray(placed_words)).to_upper()
		if all_letters.length() > 0:
			return all_letters[rng.randi_range(0, all_letters.length() - 1)]
	return _letter_pool[rng.randi_range(0, _letter_pool.size() - 1)]

static func _empty_grid(size: int) -> Array:
	var grid := []
	for r in range(size):
		var row := []
		row.resize(size)
		row.fill("")
		grid.append(row)
	return grid

static func _is_legal_cell(shape: String, row: int, col: int, size: int) -> bool:
	if row < 0 or row >= size or col < 0 or col >= size:
		return false
	if shape == "diamond":
		return absf(row - (size - 1) / 2.0) + absf(col - (size - 1) / 2.0) <= size / 1.35
	if shape == "triangle":
		return col >= floori((size - 1 - row) / 2.0) and col <= ceili((size - 1 + row) / 2.0)
	return true

static func _can_place(grid: Array, word: String, row: int, col: int, direction: Vector2i, shape: String = "rectangle") -> bool:
	var size: int = grid.size()
	for i in range(word.length()):
		var r: int = row + i * direction.y
		var c: int = col + i * direction.x
		if not _is_legal_cell(shape, r, c, size):
			return false
		var cell: String = grid[r][c]
		if cell != "" and cell != word[i]:
			return false
	return true

static func _overlap_score(grid: Array, word: String, row: int, col: int, direction: Vector2i) -> int:
	var score := 0
	for i in range(word.length()):
		var r: int = row + i * direction.y
		var c: int = col + i * direction.x
		if grid[r][c] == word[i]:
			score += 1
	return score

static func _is_diagonal(direction: Vector2i) -> bool:
	return direction.x != 0 and direction.y != 0

static func _is_reverse(direction: Vector2i) -> bool:
	return direction.x < 0 or (direction.x == 0 and direction.y < 0)

static func _placement_preference_score(score: int, direction: Vector2i, word_length: int, difficulty: Dictionary) -> float:
	var diagonal_probability: float = difficulty["diagonal_probability"]
	var reverse_probability: float = difficulty["reverse_word_probability"]
	var overlap_pressure: float = difficulty["overlap_pressure"]
	var diagonal_fit: float = diagonal_probability if _is_diagonal(direction) else 1.0 - diagonal_probability
	var reverse_fit: float = reverse_probability if _is_reverse(direction) else 1.0 - reverse_probability
	var overlap_ratio: float = float(score) / word_length
	return (diagonal_fit * 3.0) + (reverse_fit * 2.0) + (overlap_ratio * (0.25 + overlap_pressure * 3.5))

static func _place_word(grid: Array, word: String, rng: RandomNumberGenerator, difficulty: Dictionary) -> Variant:
	var candidates := []
	var size: int = grid.size()
	for configured_direction in difficulty.get("allowed_directions", DIRECTIONS):
		var candidate_direction: Vector2i = configured_direction if configured_direction is Vector2i else Vector2i(int(configured_direction[0]), int(configured_direction[1]))
		if not DIRECTIONS.has(candidate_direction):
			continue
		for row in range(size):
			for col in range(size):
				if _can_place(grid, word, row, col, candidate_direction, str(difficulty.get("board_shape", "rectangle"))):
					candidates.append({
						"row": row, "col": col, "direction": candidate_direction,
						"score": _overlap_score(grid, word, row, col, candidate_direction),
					})
	if candidates.is_empty():
		return null

	for c in candidates:
		c["preference_score"] = _placement_preference_score(c["score"], c["direction"], word.length(), difficulty)
	candidates.sort_custom(func(a, b): return a["preference_score"] > b["preference_score"])
	var top_score: float = candidates[0]["preference_score"]
	var preferred: Array = candidates.filter(func(c): return c["preference_score"] >= top_score - 0.75)
	var selected: Dictionary = preferred[rng.randi_range(0, preferred.size() - 1)]
	var selected_direction: Vector2i = selected["direction"]
	for i in range(word.length()):
		grid[selected["row"] + i * selected_direction.y][selected["col"] + i * selected_direction.x] = word[i]
	return { "row": selected["row"], "col": selected["col"], "dc": selected_direction.x, "dr": selected_direction.y }

static func _fill_grid(grid: Array, words: Array, rng: RandomNumberGenerator, shape: String = "rectangle") -> void:
	var size: int = grid.size()
	for row in range(size):
		for col in range(size):
			if grid[row][col] == "" and _is_legal_cell(shape, row, col, size):
				grid[row][col] = get_random_fill_letter(words, rng)

static func score_puzzle_quality(placements: Dictionary, bonus_word_count: int, bonus_goal_count: int, difficulty: Dictionary) -> Dictionary:
	if placements.is_empty():
		return { "direction_score": 0.0, "reverse_score": 0.0, "overlap_score": 0.0, "bonus_density": 0.0, "total": 0.0 }

	var diagonal_count := 0
	var reverse_count := 0
	var placed_cells := 0
	var overlap_cells := 0
	var occupied := {}
	for word in placements:
		var p: Dictionary = placements[word]
		var direction := Vector2i(p["dc"], p["dr"])
		if _is_diagonal(direction):
			diagonal_count += 1
		if _is_reverse(direction):
			reverse_count += 1
		for i in range(word.length()):
			var key := "%d,%d" % [p["row"] + i * p["dr"], p["col"] + i * p["dc"]]
			occupied[key] = occupied.get(key, 0) + 1
			placed_cells += 1
	for count in occupied.values():
		if count > 1:
			overlap_cells += count - 1

	var entry_count: int = placements.size()
	var actual_diagonal_ratio: float = float(diagonal_count) / entry_count
	var actual_reverse_ratio: float = float(reverse_count) / entry_count
	var actual_overlap_ratio: float = float(overlap_cells) / placed_cells if placed_cells > 0 else 0.0

	var diagonal_probability: float = difficulty["diagonal_probability"]
	var reverse_probability: float = difficulty["reverse_word_probability"]
	var overlap_pressure: float = difficulty["overlap_pressure"]

	var direction_score: float = 1.0 - min(1.0, abs(actual_diagonal_ratio - diagonal_probability))
	var reverse_score: float = 1.0 - min(1.0, abs(actual_reverse_ratio - reverse_probability))
	var target_overlap: float = 0.08 + overlap_pressure * 0.22
	var overlap_score_value: float = 1.0 - min(1.0, abs(actual_overlap_ratio - target_overlap) / max(target_overlap, 0.1))
	var bonus_density: float = (min(1.0, float(bonus_word_count) / bonus_goal_count) if bonus_goal_count > 0 else 1.0)

	var total: float = (direction_score + reverse_score + overlap_score_value + bonus_density) / 4.0
	return { "direction_score": direction_score, "reverse_score": reverse_score, "overlap_score": overlap_score_value, "bonus_density": bonus_density, "total": total }

static func _dedupe_words(words: Array) -> Array:
	var seen := {}
	var result := []
	for word in words:
		var key: String = String(word).to_upper()
		if seen.has(key):
			continue
		seen[key] = true
		result.append(String(word).to_upper())
	return result

static func _is_placeable_word(word: String) -> bool:
	if word.length() == 0:
		return false
	for i in range(word.length()):
		var code := word.unicode_at(i)
		if code < 65 or code > 90:
			return false
	return true

## Every cell any placed word (target or bonus) occupies, as "row,col" keys.
static func _placed_cell_set(placements: Dictionary) -> Dictionary:
	var cells := {}
	for word in placements:
		var p: Dictionary = placements[word]
		for i in range(word.length()):
			cells["%d,%d" % [p["row"] + i * p["dr"], p["col"] + i * p["dc"]]] = true
	return cells

## `difficulty_override`, when non-empty, is used verbatim instead of
## deriving a difficulty from level/mode/grid_size -- the caller's job to
## build it FROM get_puzzle_difficulty(level, mode) first (see
## RegionTuning.get_region_puzzle_difficulty), so region tuning stays a
## modifier on the player's own mode, never a second difficulty system this
## generator has to know anything about.
static func generate_puzzle(target_words: Array, bonus_words: Array, category: String, level: int, mode: String, rng: RandomNumberGenerator = null, difficulty_override: Dictionary = {}) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var difficulty: Dictionary = difficulty_override if not difficulty_override.is_empty() else get_puzzle_difficulty(level, mode)
	var target_count: int = difficulty["target_count"]
	var grid_size: int = difficulty["grid_size"]

	var requested_targets: Array = _dedupe_words(target_words).filter(func(w): return _is_placeable_word(w))
	requested_targets = requested_targets.slice(0, target_count)
	var target_set := {}
	for w in requested_targets:
		target_set[w] = true

	var bonus_candidate_count: int = difficulty["bonus_candidate_count"]
	var bonus_candidates: Array = _dedupe_words(bonus_words).filter(func(w): return _is_placeable_word(w) and not target_set.has(w))
	bonus_candidates = bonus_candidates.slice(0, bonus_candidate_count)

	var best = null
	var valid_attempts := 0

	for attempt in range(1, MAX_GENERATION_ATTEMPTS + 1):
		var grid := _empty_grid(grid_size)
		var placements := {}
		var sorted_targets: Array = requested_targets.duplicate()
		sorted_targets.sort_custom(func(a, b): return a.length() > b.length())
		var placed_all := true
		var place_diff := difficulty
		if attempt > 10:
			place_diff = difficulty.duplicate()
			place_diff["overlap_pressure"] = 1.0
		for word in sorted_targets:
			var placement = _place_word(grid, word, rng, place_diff)
			if placement == null:
				placed_all = false
				break
			placements[word] = placement
		if not placed_all:
			continue

		var shape := str(difficulty.get("board_shape", "rectangle"))
		var empty_cell_count := 0
		for r in range(grid_size):
			for c in range(grid_size):
				if grid[r][c] == "" and _is_legal_cell(shape, r, c, grid_size):
					empty_cell_count += 1
		var bonus_goal_count: int = get_bonus_goal_count(mode, grid_size, empty_cell_count, bonus_candidates.size())
		var placed_bonus_words := []
		for word in bonus_candidates:
			if placed_bonus_words.size() >= bonus_goal_count:
				break
			var placement = _place_word(grid, word, rng, difficulty)
			if placement != null:
				placements[word] = placement
				placed_bonus_words.append(word)

		_fill_grid(grid, requested_targets, rng, str(difficulty.get("board_shape", "rectangle")))
		var placed_cells: Dictionary = _placed_cell_set(placements)
		ContentSafety.sanitize_accidental_denied_strings(grid, placements, func(r, c): return placed_cells.has("%d,%d" % [r, c]), rng)
		# The one thing sanitize can't fix without corrupting a legitimate
		# placed word: two separately-placed words sitting adjacently such
		# that their own letters, read together, spell a denied term -- every
		# cell there already belongs to a real word, nothing safe to mutate.
		# Discard the whole candidate and let the outer loop try a different
		# layout, same as a failed placement.
		if not ContentSafety.find_accidental_denied_strings(grid, placements).is_empty():
			continue

		valid_attempts += 1
		var score: float = score_puzzle_quality(placements, placed_bonus_words.size(), bonus_goal_count, difficulty)["total"]
		if best == null or score > best["score"]:
			best = { "grid": grid, "placements": placements, "bonus_words": placed_bonus_words, "score": score }

		if score >= QUALITY_THRESHOLD or valid_attempts >= MAX_QUALITY_ATTEMPTS:
			return _build_result(best, requested_targets, difficulty, category, attempt)

	if best != null:
		return _build_result(best, requested_targets, difficulty, category, MAX_GENERATION_ATTEMPTS)

	return _emergency_fallback(requested_targets, bonus_candidates, difficulty, category, mode, rng)

static func _build_result(candidate: Dictionary, requested_targets: Array, difficulty: Dictionary, category: String, attempt_count: int) -> Dictionary:
	var result := {
		"grid": candidate["grid"], "target_words": requested_targets, "bonus_words": candidate["bonus_words"],
		"placements": candidate["placements"], "category": category, "grid_size": difficulty["grid_size"],
		"attempt_count": attempt_count, "quality_score": candidate["score"],
		"board": _build_board(candidate["grid"], candidate["placements"], str(difficulty.get("board_shape", "rectangle")), str(difficulty.get("cell_geometry", "square"))),
	}
	if candidate["score"] < QUALITY_THRESHOLD:
		result["fallback_reason"] = "quality threshold not met within retry bound; used best-scoring valid board"
	return result

## Deliberately grows the board rather than ever dropping a promised target.
static func _emergency_fallback(requested_targets: Array, bonus_candidates: Array, difficulty: Dictionary, category: String, mode: String, rng: RandomNumberGenerator) -> Dictionary:
	if str(difficulty.get("board_shape", "rectangle")) != "rectangle":
		return _shaped_fallback(requested_targets, bonus_candidates, difficulty, category, mode, rng)
	var grid_size: int = difficulty["grid_size"]
	var fallback_bonus_cap: int = get_bonus_goal_count(mode, grid_size, grid_size * grid_size, bonus_candidates.size())
	if difficulty.has("grid_size_cap"):
		# Reserve fallback rows for every target without exceeding the phone cap.
		fallback_bonus_cap = mini(fallback_bonus_cap, maxi(0, int(difficulty["grid_size_cap"]) - requested_targets.size()))
	var fallback_grid_size: int = grid_size
	for w in requested_targets:
		fallback_grid_size = max(fallback_grid_size, w.length())
	# Also cover bonus words -- the original TS version only checks target
	# lengths here, which is safe there only because JS arrays silently grow
	# on an out-of-bounds write; GDScript's fixed-size arrays would crash on
	# a bonus word longer than every target, so this fixed-size port checks
	# both.
	for w in bonus_candidates.slice(0, fallback_bonus_cap):
		fallback_grid_size = max(fallback_grid_size, w.length())
	fallback_grid_size = max(fallback_grid_size, requested_targets.size() + fallback_bonus_cap)

	var placed_bonus_words: Array = bonus_candidates.slice(0, fallback_bonus_cap)
	var all_fb_words: Array = requested_targets.duplicate()
	all_fb_words.append_array(placed_bonus_words)
	var grid := []
	var placements := {}
	var row_indices: Array = []
	for i in range(fallback_grid_size):
		row_indices.append(i)
	for _order_attempt in range(12):
		grid = _empty_grid(fallback_grid_size)
		placements = {}
		var order: Array = row_indices.duplicate()
		if _order_attempt > 0:
			for i in range(order.size() - 1, 0, -1):
				var j: int = rng.randi_range(0, i)
				var tmp = order[i]
				order[i] = order[j]
				order[j] = tmp
		for index in range(all_fb_words.size()):
			var word: String = all_fb_words[index]
			var row_index: int = order[index]
			var max_col: int = maxi(0, fallback_grid_size - word.length())
			var col_offset: int = 0 if _order_attempt == 0 else rng.randi_range(0, max_col)
			for col in range(word.length()):
				grid[row_index][col_offset + col] = word[col]
			placements[word] = { "row": row_index, "col": col_offset, "dc": 1, "dr": 0 }
		_fill_grid(grid, requested_targets, rng)
		var placed_cells: Dictionary = _placed_cell_set(placements)
		ContentSafety.sanitize_accidental_denied_strings(grid, placements, func(r, c): return placed_cells.has("%d,%d" % [r, c]), rng)
		if ContentSafety.find_accidental_denied_strings(grid, placements).is_empty():
			break

	return {
		"grid": grid, "target_words": requested_targets, "bonus_words": placed_bonus_words,
		"placements": placements, "category": category, "grid_size": fallback_grid_size,
		"attempt_count": MAX_GENERATION_ATTEMPTS, "fallback_reason": "random placement retries exhausted",
		"quality_score": 0.0,
		"board": _build_board(grid, placements, "rectangle", str(difficulty.get("cell_geometry", "square"))),
	}

## Mirrors the original's canonical Board contract; campaign defaults remain
## square cells on a rectangular surface. Masked boards are opt-in content.
static func _shaped_fallback(targets: Array, bonus_candidates: Array, difficulty: Dictionary, category: String, mode: String, rng: RandomNumberGenerator) -> Dictionary:
	var shape := str(difficulty["board_shape"])
	var size := int(difficulty["grid_size"])
	var bonus_cap: int = get_bonus_goal_count(mode, size, size * size, bonus_candidates.size())
	var placed_bonus_words: Array = bonus_candidates.slice(0, bonus_cap)
	var words := targets.duplicate()
	words.append_array(placed_bonus_words)
	words.sort_custom(func(a, b): return a.length() > b.length())
	# Widest rows first guarantee straight legal paths without dropping targets.
	while size <= 24:
		var rows: Array = []
		for row in range(size):
			var columns: Array = []
			for col in range(size):
				if _is_legal_cell(shape, row, col, size):
					columns.append(col)
			rows.append({"row": row, "columns": columns})
		rows.sort_custom(func(a, b): return a["columns"].size() > b["columns"].size())
		var fits := words.size() <= rows.size()
		if fits:
			for index in range(words.size()):
				if words[index].length() > rows[index]["columns"].size():
					fits = false
		if not fits:
			if difficulty.has("grid_size_cap") and size >= int(difficulty["grid_size_cap"]):
				var rect_diff := difficulty.duplicate(true)
				rect_diff["board_shape"] = "rectangle"
				return _emergency_fallback(targets, bonus_candidates, rect_diff, category, mode, rng)
			size += 1
			continue
		var grid := []
		var placements := {}
		for _sfb_attempt in range(8):
			grid = _empty_grid(size)
			placements = {}
			for index in range(words.size()):
				var word: String = words[index]
				var row_cols: Array = rows[index]["columns"]
				var row: int = rows[index]["row"]
				var max_shift: int = maxi(0, row_cols.size() - word.length())
				var col_idx: int = 0 if _sfb_attempt == 0 else rng.randi_range(0, max_shift)
				var col: int = row_cols[col_idx]
				for offset in range(word.length()):
					grid[row][col + offset] = word[offset]
				placements[word] = {"row": row, "col": col, "dr": 0, "dc": 1}
			_fill_grid(grid, targets, rng, shape)
			var occupied := _placed_cell_set(placements)
			ContentSafety.sanitize_accidental_denied_strings(grid, placements, func(r, c): return occupied.has("%d,%d" % [r, c]), rng)
			if ContentSafety.find_accidental_denied_strings(grid, placements).is_empty():
				break
		var adjusted := difficulty.duplicate(true)
		adjusted["grid_size"] = size
		var result := _build_result({"grid": grid, "placements": placements, "bonus_words": placed_bonus_words, "score": 0.0}, targets, adjusted, category, MAX_GENERATION_ATTEMPTS)
		result["fallback_reason"] = "shape-preserving guaranteed target placement"
		return result
	var fallback_rect := difficulty.duplicate(true)
	fallback_rect["board_shape"] = "rectangle"
	return _emergency_fallback(targets, bonus_candidates, fallback_rect, category, mode, rng)

static func _build_board(grid: Array, placements: Dictionary, shape: String, geometry: String) -> Dictionary:
	var cells: Array = []
	var size := grid.size()
	for row in range(size):
		for col in range(size):
			if not _is_legal_cell(shape, row, col, size):
				continue
			var neighbors: Array[String] = []
			for direction in DIRECTIONS:
				if _is_legal_cell(shape, row + direction.y, col + direction.x, size):
					neighbors.append("cell-%d-%d" % [row + direction.y, col + direction.x])
			neighbors.sort()
			cells.append({"id": "cell-%d-%d" % [row, col], "row": row, "column": col, "glyph": grid[row][col], "orientation": 0, "geometry": geometry, "neighbor_ids": neighbors})
	var word_paths: Array = []
	for word in placements:
		var p: Dictionary = placements[word]
		var cell_ids: Array[String] = []
		for index in range(word.length()):
			cell_ids.append("cell-%d-%d" % [p["row"] + index * p["dr"], p["col"] + index * p["dc"]])
		word_paths.append({"word": word, "cell_ids": cell_ids})
	return {"version": 1, "shape": shape, "size": size, "topology": "square-8", "cells": cells, "word_paths": word_paths}

## Independent audit includes matching the promised letters, not just bounds.
static func validate_puzzle_invariants(result: Dictionary, difficulty: Dictionary) -> Array[String]:
	var violations: Array[String] = []
	var seen := {}
	var grid: Array = result["grid"]
	for word in result["target_words"]:
		if seen.has(word):
			violations.append("duplicate-target")
		seen[word] = true
		if not _is_placeable_word(word):
			violations.append("target-illegal-characters")
		if not result["placements"].has(word):
			violations.append("missing-target")
			continue
		var p: Dictionary = result["placements"][word]
		for index in range(word.length()):
			var row: int = p["row"] + index * p["dr"]
			var col: int = p["col"] + index * p["dc"]
			if not _is_legal_cell(str(result["board"]["shape"]), row, col, int(result["grid_size"])):
				violations.append("target-out-of-bounds")
			elif grid[row][col] != word[index]:
				violations.append("target-letter-mismatch")
	if not result.has("fallback_reason") and result["grid_size"] != difficulty["grid_size"]:
		violations.append("board-size-mismatch")
	return violations
