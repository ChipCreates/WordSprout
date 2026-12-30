extends Node

## Port of WordSprout/scripts/audit-puzzles.ts (WSP-0.2).
## Runs thousands of seeded puzzle permutations across every mode, region,
## explicit grid size (3..12), and shaped board profile, reporting:
##   - validity failures & duplicate-target incidents
##   - hard fallbacks & quality misses
##   - diagonal / reverse shares & attempt distribution
##   - content-safety hits (dictionary + board)
##   - word-length distribution & Glowing Grove L1-5 profile

const BOARD_COUNT := 1000
const MODES := ["easy", "standard", "challenging"]
const EXPLICIT_GRID_SIZES := [3, 4, 5, 6, 7, 8, 9, 10, 11, 12]

func _ready() -> void:
	var start_ms := Time.get_ticks_msec()
	var boards_generated := 0
	var validity_failures: Array[String] = []
	var duplicate_incidents := 0
	var hard_fallbacks := 0
	var quality_misses := 0
	var shaped_fallbacks := 0
	var attempt_dist := {}
	var diagonal_count := 0
	var straight_dir_count := 0
	var reverse_count := 0
	var forward_count := 0
	var content_hits: Array[String] = []
	var denied_dict := {}
	var length_counts := {}
	var l1_5_length_counts := {}
	var l1_5_target_counts := {}
	var regions: Array = Regions.REGIONS

	for seed_value in range(1, BOARD_COUNT + 1):
		if seed_value % 200 == 0:
			print("  ...progress: %d/%d boards (%.1fs)" % [seed_value, BOARD_COUNT, float(Time.get_ticks_msec() - start_ms) / 1000.0])
		var mode: String = MODES[seed_value % MODES.size()]
		var region: Dictionary = regions[(seed_value / MODES.size()) % regions.size()]
		var level: int = int(region["start"]) + (seed_value % (int(region["end"]) - int(region["start"]) + 1))
		var grid_override: int = EXPLICIT_GRID_SIZES[seed_value % EXPLICIT_GRID_SIZES.size()] if seed_value % 5 == 0 else -1
		var difficulty: Dictionary = (
			PuzzleGenerator.get_puzzle_difficulty(level, mode, grid_override)
			if grid_override > 0
			else RegionTuning.get_region_puzzle_difficulty(level, mode, str(region["id"]))
		)

		var word_rng := RandomNumberGenerator.new()
		word_rng.seed = seed_value
		var request_words := {
			"tier": mode,
			"level": level,
			"count": int(difficulty["target_count"]) + mini(int(difficulty["target_count"]), int(difficulty["bonus_candidate_count"])),
			"min_length": int(difficulty["min_word_length"]),
			"max_length": int(difficulty["max_word_length"]),
			"max_length_fallback": int(difficulty["grid_size"]),
			"minimum_count": int(difficulty["target_count"]),
			"bias": RegionTuning.get_category_bias(str(region["id"])),
			"rng": word_rng,
		}
		var drawn := CategoryLoader.get_puzzle_words(request_words)
		var words: Array = drawn["words"]
		if words.is_empty():
			continue

		for raw_word in words:
			var word := str(raw_word)
			if denied_dict.has(word):
				continue
			if ContentSafety.is_denied_word(word):
				denied_dict[word] = true
				content_hits.append("[dictionary] seed %d (%s): %s" % [seed_value, drawn["category"], word])

		var target_words: Array = words.slice(0, int(difficulty["target_count"]))
		var bonus_words: Array = words.slice(int(difficulty["target_count"]))

		var place_rng := RandomNumberGenerator.new()
		place_rng.seed = seed_value
		var result := PuzzleGenerator.generate_puzzle(target_words, bonus_words, str(drawn["category"]), level, mode, place_rng, difficulty)
		boards_generated += 1

		var violations := PuzzleGenerator.validate_puzzle_invariants(result, difficulty)
		if violations.has("duplicate-target"):
			duplicate_incidents += 1
		var real_violations := violations.filter(func(v): return v != "duplicate-target")
		if not real_violations.is_empty():
			validity_failures.append("seed %d (L%d, %s, %dx%d): %s" % [seed_value, level, mode, int(result["grid_size"]), int(result["grid_size"]), ", ".join(real_violations)])

		var reason := str(result.get("fallback_reason", ""))
		if reason == "random placement retries exhausted":
			hard_fallbacks += 1
		elif reason.contains("shape-preserving"):
			shaped_fallbacks += 1
		elif float(result.get("quality_score", 0.0)) < PuzzleGenerator.QUALITY_THRESHOLD:
			quality_misses += 1

		var att := int(result.get("attempt_count", 0))
		attempt_dist[att] = int(attempt_dist.get(att, 0)) + 1

		var placements: Dictionary = result["placements"]
		for word in placements:
			var p: Dictionary = placements[word]
			if int(p["dc"]) != 0 and int(p["dr"]) != 0:
				diagonal_count += 1
			else:
				straight_dir_count += 1
			if int(p["dc"]) < 0 or (int(p["dc"]) == 0 and int(p["dr"]) < 0):
				reverse_count += 1
			else:
				forward_count += 1

		for t in result["target_words"]:
			var wlen: int = str(t).length()
			length_counts[wlen] = int(length_counts.get(wlen, 0)) + 1
			if level <= 5 and grid_override < 0:
				l1_5_length_counts[wlen] = int(l1_5_length_counts.get(wlen, 0)) + 1
		if level <= 5 and grid_override < 0:
			var tc: int = result["target_words"].size()
			l1_5_target_counts[tc] = int(l1_5_target_counts.get(tc, 0)) + 1

		for run in ContentSafety.find_accidental_denied_strings(result["grid"], placements):
			content_hits.append("[board] seed %d (L%d, %s): %s" % [seed_value, level, drawn["category"], run])

	var elapsed := float(Time.get_ticks_msec() - start_ms) / 1000.0
	var total_dir := diagonal_count + straight_dir_count
	var total_rev := reverse_count + forward_count
	print("Puzzle audit: %d/%d boards generated in %.2fs" % [boards_generated, BOARD_COUNT, elapsed])
	print("  Validity failures: %d" % validity_failures.size())
	print("  Duplicate-target incidents: %d" % duplicate_incidents)
	print("  Hard fallbacks (no legal board found): %d (%.2f%%)" % [hard_fallbacks, (100.0 * hard_fallbacks / maxf(1, boards_generated))])
	print("  Shaped fallbacks (expanded diamond/tri): %d (%.2f%%)" % [shaped_fallbacks, (100.0 * shaped_fallbacks / maxf(1, boards_generated))])
	print("  Quality misses (under threshold %.2f): %d (%.2f%%)" % [PuzzleGenerator.QUALITY_THRESHOLD, quality_misses, (100.0 * quality_misses / maxf(1, boards_generated))])
	print("  Diagonal share: %.1f%%" % (100.0 * diagonal_count / maxf(1, total_dir)))
	print("  Reverse share: %.1f%%" % (100.0 * reverse_count / maxf(1, total_rev)))
	print("  Content-safety hits: %d" % content_hits.size())
	for hit in content_hits.slice(0, 20):
		print("    " + hit)
	for f in validity_failures.slice(0, 20):
		print("    FAIL: " + f)

	var att_keys := attempt_dist.keys()
	att_keys.sort()
	var att_parts: Array[String] = []
	for k in att_keys:
		att_parts.append("%dx%d" % [int(k), int(attempt_dist[k])])
	print("  Attempt distribution: " + ", ".join(att_parts))

	var len_keys := length_counts.keys()
	len_keys.sort()
	var len_parts: Array[String] = []
	for k in len_keys:
		len_parts.append("%dL:%d" % [int(k), int(length_counts[k])])
	print("  Target word lengths (all boards): " + ", ".join(len_parts))

	var l15_keys := l1_5_length_counts.keys()
	l15_keys.sort()
	var l15_parts: Array[String] = []
	for k in l15_keys:
		l15_parts.append("%dL:%d" % [int(k), int(l1_5_length_counts[k])])
	print("  Target word lengths (L1-5 tuned): " + ", ".join(l15_parts))

	var tc_keys := l1_5_target_counts.keys()
	tc_keys.sort()
	var tc_parts: Array[String] = []
	for k in tc_keys:
		tc_parts.append("%dw:%d" % [int(k), int(l1_5_target_counts[k])])
	print("  Target counts per board (L1-5 tuned): " + ", ".join(tc_parts))

	TestHarness.stop_music()
	await get_tree().process_frame
	get_tree().quit(0 if validity_failures.is_empty() else 1)
