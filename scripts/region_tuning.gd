class_name RegionTuning
extends RefCounted

## Ported from the original WordSprout's src/regionTuning.ts. Two parts:
## Part 1 layers a region's difficulty bias on top of the player's own
## easy/standard/challenging mode (never replacing it), clamped to sane
## absolute bounds. Part 2 is a weighted category-bias table consumed by
## CategoryLoader.pick_category_for_level.

const DIFFICULTY_CLAMP_BOUNDS := {
	"grid_size": { "min": 3, "max": 14 },
	"target_count": { "min": 3, "max": 18 },
	"min_word_length": { "min": 2, "max": 8 },
	"max_word_length": { "min": 3, "max": 14 },
	"reverse_word_probability": { "min": 0.0, "max": 1.0 },
	"diagonal_probability": { "min": 0.0, "max": 1.0 },
	"overlap_pressure": { "min": 0.0, "max": 1.0 },
	"bonus_candidate_count": { "min": 0, "max": 14 },
}

# One bias entry per region, matching the original's identities:
#   Glowing Grove        -- comfort: short words, few diagonals, generous boards
#   Sunlit Falls         -- confidence: more diagonals, slightly bigger boards
#   Crystal Conservatory  -- sophistication: longer words, rarer vocabulary
#                            (vocabulary rarity is the category-bias table below)
#   Mosswood Hollows      -- discovery: more reverses, richer bonus potential
#   Cloudreach Summit     -- mastery: density, long words, overlap pressure
#   Verdant Beyond        -- full mechanical vocabulary, moderate touch of every knob
const REGION_DIFFICULTY_BIAS := {
	"glowing-grove": {
		"diagonal_probability_delta": -0.15,
		"overlap_pressure_delta": -0.1, "grid_size_delta": 1,
		"max_word_length_delta": 1,
	},
	"sunlit-falls": {
		"diagonal_probability_delta": 0.1, "grid_size_delta": 1,
	},
	"crystal-conservatory": {
		"min_word_length_delta": 1, "max_word_length_delta": 1,
	},
	"mosswood-hollows": {
		"reverse_word_probability_delta": 0.15, "overlap_pressure_delta": 0.1,
		"bonus_candidate_count_delta": 2,
	},
	"cloudreach-summit": {
		"target_count_delta": 1, "max_word_length_delta": 1, "overlap_pressure_delta": 0.15,
	},
	"verdant-beyond": {
		"diagonal_probability_delta": 0.08, "reverse_word_probability_delta": 0.08,
		"overlap_pressure_delta": 0.05, "bonus_candidate_count_delta": 1, "max_word_length_delta": 1,
	},
}

static func _clamp(value: float, bounds: Dictionary) -> float:
	return min(bounds["max"], max(bounds["min"], value))

## Level ranges are the single source of truth in Regions -- delegated here
## rather than duplicated. (The original TS duplicated this table because
## regionTuning.ts and regions.ts were built concurrently in separate
## workstreams; a fresh Godot port with both files present from the start
## has no reason to keep two copies in sync by hand.)
static func region_id_for_level(level: int) -> String:
	return Regions.region_for_level(level)["id"]

## Applies a region's difficulty bias on top of an already-computed base
## difficulty (PuzzleGenerator.get_puzzle_difficulty), clamping every field
## to DIFFICULTY_CLAMP_BOUNDS afterward.
static func apply_region_difficulty_bias(base: Dictionary, bias: Dictionary) -> Dictionary:
	var grid_size: int = int(_clamp(base["grid_size"] + bias.get("grid_size_delta", 0), DIFFICULTY_CLAMP_BOUNDS["grid_size"]))
	var grid_delta: int = maxi(0, grid_size - int(base["grid_size"]))
	var target_count: int = int(_clamp(base["target_count"] + grid_delta + bias.get("target_count_delta", 0), DIFFICULTY_CLAMP_BOUNDS["target_count"]))
	var min_word_length: int = int(_clamp(base["min_word_length"] + bias.get("min_word_length_delta", 0), DIFFICULTY_CLAMP_BOUNDS["min_word_length"]))
	var max_word_length: int = int(_clamp(base["max_word_length"] + bias.get("max_word_length_delta", 0), DIFFICULTY_CLAMP_BOUNDS["max_word_length"]))
	# None of the six profiles above push these past each other, but swap
	# rather than leave an inverted range in case a future bias does.
	if min_word_length > max_word_length:
		var tmp := min_word_length
		min_word_length = max_word_length
		max_word_length = tmp

	var reverse_word_probability: float = _clamp(base["reverse_word_probability"] + bias.get("reverse_word_probability_delta", 0.0), DIFFICULTY_CLAMP_BOUNDS["reverse_word_probability"])
	var diagonal_probability: float = _clamp(base["diagonal_probability"] + bias.get("diagonal_probability_delta", 0.0), DIFFICULTY_CLAMP_BOUNDS["diagonal_probability"])
	var overlap_pressure: float = _clamp(base["overlap_pressure"] + bias.get("overlap_pressure_delta", 0.0), DIFFICULTY_CLAMP_BOUNDS["overlap_pressure"])
	var bonus_candidate_count: int = int(_clamp(base["bonus_candidate_count"] + bias.get("bonus_candidate_count_delta", 0), DIFFICULTY_CLAMP_BOUNDS["bonus_candidate_count"]))

	var result := base.duplicate()
	result["grid_size"] = grid_size
	result["target_count"] = target_count
	result["min_word_length"] = min_word_length
	result["max_word_length"] = max_word_length
	result["reverse_word_probability"] = reverse_word_probability
	result["diagonal_probability"] = diagonal_probability
	result["overlap_pressure"] = overlap_pressure
	result["bonus_candidate_count"] = bonus_candidate_count
	if bias.has("board_shape"):
		result["board_shape"] = bias["board_shape"]
		if bias["board_shape"] == "triangle":
			result["target_count"] = mini(int(result["target_count"]), maxi(3, grid_size - 2))
			result["max_word_length"] = mini(int(result["max_word_length"]), maxi(4, grid_size - 2))
		elif bias["board_shape"] == "diamond":
			result["target_count"] = mini(int(result["target_count"]), maxi(4, grid_size - 1))
			result["max_word_length"] = mini(int(result["max_word_length"]), maxi(4, grid_size - 1))
		if bias["board_shape"] != "rectangle":
			result["grid_size"] = maxi(7, int(result["grid_size"]))
	if bias.has("cell_geometry"):
		result["cell_geometry"] = bias["cell_geometry"]
	return result

## Convenience: computes the player's own mode-based difficulty, then layers
## the given region's bias on top of it, clamped. Ready to pass straight
## into PuzzleGenerator.generate_puzzle as a difficulty override.
static func get_region_puzzle_difficulty(level: int, mode: String, region_id: String = "", grid_size_override: int = -1) -> Dictionary:
	var resolved_region_id: String = region_id if region_id != "" else region_id_for_level(level)
	var base: Dictionary = PuzzleGenerator.get_puzzle_difficulty(level, mode, grid_size_override)
	var result := apply_region_difficulty_bias(base, REGION_DIFFICULTY_BIAS.get(resolved_region_id, {}))
	# Smooth per-level growth rather than waiting for a grid-size milestone.
	var growth := 1.0 - exp(-float(maxi(0, level - 1)) / 35.0)
	for key in ["diagonal_probability", "reverse_word_probability", "overlap_pressure", "distractor_density"]:
		result[key] = lerpf(float(result[key]), 0.95, growth)
	if level >= 3:
		# Non-rectangle shapes are introduced gradually as new *possibilities*
		# -- once unlocked they stay in the pool alongside rectangle and
		# earlier shapes, and each puzzle picks randomly among them, rather
		# than deterministically cycling by level parity (which could only
		# ever land on diamond or triangle, never rectangle, from here on).
		var shape_pool := ["rectangle", "diamond"]
		if level >= 6:
			shape_pool.append("triangle")
		var shape_rng := RandomNumberGenerator.new()
		shape_rng.randomize()
		var chosen_shape: String = shape_pool[shape_rng.randi_range(0, shape_pool.size() - 1)]
		result["board_shape"] = chosen_shape
		if chosen_shape != "rectangle":
			# Shapes have fewer cells: retain room for real targets without ballooning.
			result["grid_size"] = maxi(7, int(result["grid_size"]))
			var sg := int(result["grid_size"])
			if chosen_shape == "triangle":
				result["target_count"] = mini(int(result["target_count"]), maxi(3, sg - 2))
				result["max_word_length"] = mini(int(result["max_word_length"]), maxi(4, sg - 2))
			elif chosen_shape == "diamond":
				result["target_count"] = mini(int(result["target_count"]), maxi(4, sg - 1))
				result["max_word_length"] = mini(int(result["max_word_length"]), maxi(4, sg - 1))
	return result

# ---------------------------------------------------------------------------
# Part 2: category bias -- the favored-category lists live in
# data/region_category_bias.json, the single source of truth.
# ---------------------------------------------------------------------------

const CATEGORY_BIAS_PATH := "res://data/region_category_bias.json"
static var _category_bias: Dictionary = {}

static func _ensure_category_bias_loaded() -> void:
	if not _category_bias.is_empty():
		return
	var file := FileAccess.open(CATEGORY_BIAS_PATH, FileAccess.READ)
	if file == null:
		return
	var raw: Variant = JSON.parse_string(file.get_as_text())
	if raw is Dictionary:
		for region_id in raw:
			var entry: Dictionary = raw[region_id]
			_category_bias[region_id] = {
				"favored_categories": entry.get("favoredCategories", []),
				"weight": entry.get("weight", 1.0),
			}

## Returns {"favored_categories": Array[String], "weight": float} for a
## region, or {} if unknown -- shaped for CategoryLoader.pick_category_for_level.
static func get_category_bias(region_id: String) -> Dictionary:
	_ensure_category_bias_loaded()
	return _category_bias.get(region_id, {})
