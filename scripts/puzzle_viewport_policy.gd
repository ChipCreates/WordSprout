class_name PuzzleViewportPolicy
extends RefCounted

# Comfortable small-phone cells are ~44px. Wide phones can fit a tighter
# 12x12 board with ~34px cells. Use logical UI space, never raw pixel count.
static func grid_cap(usable_width: float) -> int:
	if usable_width >= 408.0:
		return 12
	if usable_width >= 360.0:
		return 10
	return 8

static func limit_difficulty(difficulty: Dictionary, usable_width: float) -> Dictionary:
	var result := difficulty.duplicate(true)
	var limit := grid_cap(usable_width)
	result["grid_size_cap"] = limit
	result["grid_size"] = mini(int(result["grid_size"]), limit)
	var size := int(result["grid_size"])
	result["max_word_length"] = mini(int(result["max_word_length"]), size)
	result["target_count"] = mini(int(result["target_count"]), maxi(3, size - 1))
	result["bonus_candidate_count"] = mini(int(result["bonus_candidate_count"]), size)
	return result
