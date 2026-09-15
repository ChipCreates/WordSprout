extends Node

const WORDS := ["MINT", "BASIL", "ROSE", "SAGE", "THYME", "FERN", "MOSS", "LILY", "IRIS", "DAISY", "ASTER", "IVY"]
var failures: Array[String] = []

func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

func _check(condition: bool, message: String) -> void:
	if not condition and not failures.has(message):
		failures.append(message)

func _ready() -> void:
	# Same certification properties as the original puzzleGenerator.test.ts.
	for seed_value in range(1, 501):
		var mode: String = ["easy", "standard", "challenging"][seed_value % 3]
		var difficulty := PuzzleGenerator.get_puzzle_difficulty(seed_value % 100 + 1, mode)
		var eligible: Array = WORDS.filter(func(word): return word.length() <= difficulty["max_word_length"])
		var result := PuzzleGenerator.generate_puzzle(eligible, ["ROOT", "SEED", "BLOOM"], "Parity", seed_value % 100 + 1, mode, _rng(seed_value), difficulty)
		_check(PuzzleGenerator.validate_puzzle_invariants(result, difficulty).is_empty(), "all 500 boards must preserve legal targets and matching glyphs")
		_check(result["attempt_count"] <= PuzzleGenerator.MAX_GENERATION_ATTEMPTS, "generation must terminate within 20 attempts")
		_check(result["quality_score"] >= 0.0 and result["quality_score"] <= 1.0, "every board must report bounded quality")
		_check(ContentSafety.find_accidental_denied_strings(result["grid"], result["placements"]).is_empty(), "representative boards must pass content safety")
		for word in result["bonus_words"]:
			_check(not result["target_words"].has(word), "bonus words must be distinct from targets")
			var p: Dictionary = result["placements"][word]
			for index in range(word.length()):
				_check(result["grid"][p["row"] + index * p["dr"]][p["col"] + index * p["dc"]] == word[index], "every offered bonus must be present on the board")
		if seed_value % 50 == 0:
			await get_tree().process_frame
	var first := PuzzleGenerator.generate_puzzle(WORDS, [], "Repeat", 8, "standard", _rng(42))
	var second := PuzzleGenerator.generate_puzzle(WORDS, [], "Repeat", 8, "standard", _rng(42))
	_check(first == second, "seeded generation must reproduce the entire result")
	var defensive := PuzzleGenerator.generate_puzzle(["ALPHA", "alpha", "BETA", "DON'T", "12"], ["ALPHA", "DELTA"], "Defensive", 5, "standard", _rng(9))
	_check(defensive["target_words"] == ["ALPHA", "BETA"], "case duplicates and illegal characters must be removed")
	var tight := PuzzleGenerator.get_puzzle_difficulty(1, "standard", 3)
	var fallback := PuzzleGenerator.generate_puzzle(["SUNFLOWER", "DANDELION", "BLUEBELL"], ["CHRYSANTHEMUM"], "Fallback", 1, "standard", _rng(1), tight)
	_check(PuzzleGenerator.validate_puzzle_invariants(fallback, tight).is_empty() and fallback.has("fallback_reason"), "fallback must grow enough to preserve targets and long bonuses")
	for shape in ["rectangle", "diamond", "triangle"]:
		var difficulty := PuzzleGenerator.get_puzzle_difficulty(10, "standard", 9)
		difficulty["board_shape"] = shape
		difficulty["allowed_directions"] = [Vector2i.RIGHT]
		var result := PuzzleGenerator.generate_puzzle(["MINT", "ROSE", "SAGE"], [], "Shape", 10, "standard", _rng(24), difficulty)
		_check(result["board"]["shape"] == shape, "opt-in masked board should generate without emergency fallback")
		_check(PuzzleGenerator.validate_puzzle_invariants(result, difficulty).is_empty(), "masked boards must keep all paths within legal cells")
		for p in result["placements"].values():
			_check(p["dc"] == 1 and p["dr"] == 0, "configured direction restriction must be honored")
	var easy := _distribution("easy")
	var challenging := _distribution("challenging")
	print("generator-parity distributions: easy=", easy, " challenging=", challenging)
	_check(challenging["diagonal"] > easy["diagonal"] + 0.2, "challenging boards must be materially more diagonal")
	_check(challenging["reverse"] > easy["reverse"] + 0.15, "challenging boards must be materially more reversed")
	_check(challenging["overlap"] > easy["overlap"] + 0.02, "challenging boards must be materially more interconnected")
	for message in failures:
		push_error(message)
	print("generator-parity-contract: ", "passed (500 boards, determinism, fallback, shapes, directions, difficulty distributions)" if failures.is_empty() else "%d failures" % failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)

func _distribution(mode: String) -> Dictionary:
	var total := 0
	var diagonal := 0
	var reverse := 0
	var occupied_total := 0
	var overlap_total := 0
	for seed_value in range(1, 121):
		var difficulty := PuzzleGenerator.get_puzzle_difficulty(10, mode)
		var eligible: Array = WORDS.filter(func(word): return word.length() <= difficulty["max_word_length"])
		var result := PuzzleGenerator.generate_puzzle(eligible, [], "Distribution", 10, mode, _rng(seed_value), difficulty)
		var occupied := {}
		for word in result["placements"]:
			var p: Dictionary = result["placements"][word]
			total += 1
			if p["dc"] != 0 and p["dr"] != 0:
				diagonal += 1
			if p["dc"] < 0 or (p["dc"] == 0 and p["dr"] < 0):
				reverse += 1
			for index in range(word.length()):
				var cell := Vector2i(p["col"] + index * p["dc"], p["row"] + index * p["dr"])
				occupied_total += 1
				if occupied.has(cell):
					overlap_total += 1
				occupied[cell] = true
	return {"diagonal": float(diagonal) / total, "reverse": float(reverse) / total, "overlap": float(overlap_total) / occupied_total}
