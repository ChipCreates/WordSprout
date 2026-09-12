extends Node

var _failures: Array[String] = []

func _ready() -> void:
	_run()

func _run() -> void:
	_test_word_selection()
	_test_presentation_order()
	_test_level_completion_and_replay()
	_test_region_rewards_are_exactly_once()
	_test_visual_theme_contract()
	_test_accessibility_contract()
	if _failures.is_empty():
		print("gameplay-contract: passed")
		get_tree().quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("gameplay-contract: %d failure(s)" % _failures.size())
		get_tree().quit(1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _test_word_selection() -> void:
	var targets := ["LOOP"]
	var bonus := {"POOL": true}
	var found := {}
	_check(WordSelection.classify("LOOP", "POOL", targets, found, bonus)["kind"] == "target-found", "forward target should win")
	_check(WordSelection.classify("POOL", "LOOP", targets, {}, {})["word"] == "LOOP", "reverse target should resolve")
	_check(WordSelection.classify("POOL", "LOOP", targets, {}, bonus)["kind"] == "bonus-found", "forward bonus should take direction priority")
	found["LOOP"] = true
	_check(WordSelection.classify("LOOP", "POOL", targets, found, bonus)["kind"] == "already-found", "duplicate target should be reported")
	_check(WordSelection.classify("POOL", "LOOP", targets, {}, bonus)["kind"] == "bonus-found", "bonus candidate should be accepted")
	_check(WordSelection.classify("ZINC", "CNIZ", targets, {}, bonus)["kind"] == "invalid", "unknown word should be invalid")
	_check(WordSelection.classify("AN", "NA", targets, {}, {"AN": true})["kind"] == "invalid", "short bonus should be rejected")

func _test_presentation_order() -> void:
	var events := [
		{"kind": "achievement"},
		{"kind": "milestone"},
		{"kind": "reward-summary"},
		{"kind": "level-complete"},
		{"kind": "rank-promotion"},
	]
	var ordered := PresentationQueue.build_presentation_queue(events)
	var kinds: Array = ordered.map(func(event): return event["kind"])
	_check(kinds == ["level-complete", "rank-promotion", "milestone", "achievement", "reward-summary"], "presentation order should be canonical")

func _test_level_completion_and_replay() -> void:
	GameState.data = GameState.default_data()
	LevelFlow.promotion_queue.clear()
	LevelFlow.milestone_queue.clear()
	var first := LevelFlow.complete_level(1, "Nature", false, 0, 1, _rng(7))
	_check(first["seeds_earned"] == Economy.REWARDS["LEVEL_COMPLETE_SEEDS"], "first completion reward should use level reward")
	_check(GameState.data["completed_levels"].has(1), "first completion should record level")
	_check(GameState.data["highest_unlocked_level"] == 2, "frontier should advance after completion")
	var replay := LevelFlow.complete_level(1, "Nature", false, 0, 1, _rng(7))
	_check(replay["seeds_earned"] == Economy.REWARDS["REPLAY_COMPLETE_SEEDS"], "replay should use replay reward")
	_check(GameState.data["completed_levels"].size() == 1, "replay should not duplicate completed level")

func _test_region_rewards_are_exactly_once() -> void:
	GameState.data = GameState.default_data()
	LevelFlow.milestone_queue.clear()
	LevelFlow._queue_region_rewards(20)
	var first_seed_total := int(GameState.data["seeds"])
	var first_event_count := LevelFlow.milestone_queue.size()
	LevelFlow._queue_region_rewards(20)
	_check(first_seed_total == 200, "region completion and next-region entry rewards should total 200 seeds")
	_check(first_event_count == 2, "region boundary should queue completion and entry events")
	_check(int(GameState.data["seeds"]) == first_seed_total, "region rewards should not repeat")
	_check(GameState.data["claimed_region_rewards"].has("glowing-grove:completion"), "completion claim should persist")
	_check(GameState.data["claimed_region_rewards"].has("sunlit-falls:entry"), "entry claim should persist")

func _test_visual_theme_contract() -> void:
	var default_theme = VisualThemeManager.DEFAULT_THEME
	var botanical_theme = VisualThemeManager.BOTANICAL_THEME
	var mystical_theme = VisualThemeManager.MYSTICAL_THEME
	_check(default_theme.background_portrait != null, "default theme should provide a portrait background")
	_check(botanical_theme.background_portrait != null, "botanical theme should provide a portrait background")
	_check(mystical_theme.background_portrait != null, "mystical theme should provide a portrait background")
	_check(RegionVisualManager.get_theme_for_region("glowing-grove").key == "botanical", "grove should use botanical map visuals")
	_check(RegionVisualManager.get_theme_for_region("crystal-conservatory").key == "mystical", "conservatory should use mystical map visuals")
	_check(VisualThemeManager.get_background(default_theme, Vector2(360, 640)) == default_theme.background_portrait, "portrait view should use portrait background")
	_check(VisualThemeManager.get_background(default_theme, Vector2(640, 360)) == default_theme.background, "landscape view should use landscape background")

func _test_accessibility_contract() -> void:
	var defaults := GameState.default_data()
	for preference in ["reduced_motion", "particles_enabled", "high_contrast", "color_blind_safe", "reading_friendly_text", "large_text", "no_timers"]:
		_check(defaults.has(preference), "accessibility preference should be persisted: %s" % preference)
	_check(PuzzleBoardView.CELL_SIZE >= 44.0, "board tiles should meet minimum touch target size")

func _rng(seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return rng
