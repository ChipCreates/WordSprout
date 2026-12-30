extends Node

var _failures: Array[String] = []

func _ready() -> void:
	_run()

func _run() -> void:
	_test_word_selection()
	await _test_unlisted_bonus_words()
	_test_shaped_progression()
	_test_presentation_order()
	_test_level_completion_and_replay()
	_test_region_rewards_are_exactly_once()
	_test_visual_theme_contract()
	_test_journey_path_contract()
	_test_accessibility_contract()
	_test_progression_schema_contract()
	_test_progression_modules_contract()
	_test_garden_discovery_xp_contract()
	_test_powerups_contract()
	_test_garden_boost_loadout_contract()
	_test_field_note_notification_contract()
	_test_reward_intensity_contract()
	_test_save_safety_contract()
	_test_legacy_web_save_import_contract()
	_test_hd_content_contract()
	await _test_puzzle_refresh()
	_test_journey_scenery_contract()
	_test_journey_resolution_contract()
	TestHarness.stop_music()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(TestHarness.report("gameplay-contract", _failures))

func _check(condition: bool, message: String) -> void:
	TestHarness.check(_failures, condition, message)

func _test_powerups_contract() -> void:
	var empty := Powerups.default_inventory()
	_check(empty.size() == 6 and empty["lumina-cyclone"] == 0, "powerup inventory should include all six tools")
	var purchased := Powerups.purchase_charge(100, empty, "lumina-cyclone")
	_check(purchased["purchased"] and purchased["seeds"] == 0 and purchased["inventory"]["lumina-cyclone"] == 1, "powerup purchase should spend seeds and add one charge")
	var consumed := Powerups.consume_charge(purchased["inventory"], "lumina-cyclone")
	_check(consumed["consumed"] and consumed["inventory"]["lumina-cyclone"] == 0, "powerup consumption should remove one charge")
	var rejected := Powerups.purchase_charge(99, empty, "lumina-cyclone")
	_check(not rejected["purchased"] and rejected["seeds"] == 99, "powerup purchase should reject insufficient seeds")
	var invalid := Powerups.purchase_charge(1000, empty, "unknown")
	_check(not invalid["purchased"], "unknown powerup ids should be rejected")
	var norm := Powerups.normalize_inventory({"lumina-cyclone": -3, "super-root": 2.9, "unknown": 9})
	_check(norm["lumina-cyclone"] == 0 and norm["super-root"] == 2 and not norm.has("unknown") and norm.size() == 6, "powerup inventory normalization should clamp negatives, floor floats, and drop unknowns")

func _test_garden_boost_loadout_contract() -> void:
	var defaults := GameState.default_data()
	_check(defaults["garden_boost_loadout"] == ["single-letter-sprout", "", "", "", "", ""], "fresh saves should start with Hint in slot one and five empty slots")
	var old_save := GameState._merge_with_defaults({"seeds": 12})
	_check(old_save["garden_boost_loadout"] == defaults["garden_boost_loadout"], "old saves missing the loadout should receive the starter default")
	var malformed := GameState.normalize_garden_boost_loadout(["lumina-cyclone", "lumina-cyclone", "unknown", "flora-spectrometer", "flora-spectrometer", "nitrogen-booster", "extra"])
	_check(malformed.size() == 6 and malformed[0] == "lumina-cyclone" and malformed[1] == "" and malformed[3] == "flora-spectrometer" and malformed[5] == "nitrogen-booster", "malformed loadouts should normalize to six unique known slots")
	GameState.data = defaults
	_check(GameState.assign_garden_boost(1, "lumina-cyclone"), "a Garden Boost should be assignable to an empty slot")
	_check(GameState.get_garden_boost_loadout()[1] == "lumina-cyclone", "assignment should update the selected slot")
	_check(GameState.assign_garden_boost(2, "lumina-cyclone") and GameState.get_garden_boost_loadout()[1] == "" and GameState.get_garden_boost_loadout()[2] == "lumina-cyclone", "reassigning a boost should remove its earlier duplicate slot")
	_check(GameState.swap_garden_boost_slots(0, 2) and GameState.get_garden_boost_loadout()[0] == "lumina-cyclone", "loadout slots should be reorderable")
	_check(GameState.remove_garden_boost(0) and GameState.get_garden_boost_loadout()[0] == "", "assigned boosts should be removable")
	var persisted := GameState._merge_with_defaults(JSON.parse_string(JSON.stringify(GameState.data)))
	_check(persisted["garden_boost_loadout"] == GameState.get_garden_boost_loadout(), "loadout should survive save serialization and reload normalization")
	GameState.data = defaults

func _test_field_note_notification_contract() -> void:
	GameState.data = GameState.default_data()
	var ready_ids: Array = []
	GameState.field_note_ready.connect(func(ids): ready_ids.append_array(ids), CONNECT_ONE_SHOT)
	GameState.record_field_note_event({"kind": "bonus_word_found"})
	_check(GameState.unread_field_note_count() == 0, "an incomplete Field Note should not be marked unread")
	GameState.record_field_note_event({"kind": "bonus_word_found"})
	_check(GameState.unread_field_note_count() == 1 and ready_ids == ["bonus-words"], "a newly completed Field Note should become unread exactly once")
	GameState.record_field_note_event({"kind": "bonus_word_found"})
	_check(GameState.unread_field_note_count() == 1, "repeated events after completion should not repeat the notification")
	GameState.open_field_kit()
	_check(GameState.unread_field_note_count() == 0, "opening Field Kit should clear the unread marker without claiming the note")
	GameState.record_field_note_event({"kind": "puzzle_completed", "is_frontier": true, "hint_used": false, "category": "Nature"})
	GameState.record_field_note_event({"kind": "word_found_reverse"})
	GameState.record_field_note_event({"kind": "bonus_word_found"})
	GameState.record_field_note_event({"kind": "bonus_word_found"})
	for note in FieldNotes.get_field_notes_view(GameState.data["field_notes_state"]):
		_check(GameState.claim_field_note(note["id"]) > 0, "completed Field Notes should remain claimable after notification state changes")
	_check(int(GameState.data["field_notes_state"]["expedition_index"]) == 1, "claiming all three current notes should rotate the expedition")

func _test_reward_intensity_contract() -> void:
	var achievement_ids: Array = []
	for achievement in Achievements.get_achievements():
		var intensity := RewardIntensity.get_achievement_intensity(achievement)
		_check(RewardIntensity.LEVELS.has(intensity), "every achievement must resolve to a reward intensity")
		achievement_ids.append(achievement["id"])
	_check(achievement_ids.size() == 28, "achievement intensity coverage should include the complete catalog")
	var xp_presentation := RewardIntensity.get_event_presentation({"kind": "xp-award"})
	_check(xp_presentation["intensity"] == "routine" and xp_presentation["particle_amount"] == 0, "XP awards should remain lightweight")
	var milestone_presentation := RewardIntensity.get_event_presentation({"kind": "milestone", "level": 100})
	_check(milestone_presentation["intensity"] == "major" and milestone_presentation["particle_amount"] > 0, "milestones should use a substantial celebration")
	_check(RewardIntensity.duration_seconds({"kind": "reward-summary"}) > 0.0, "every presentation event should have a duration")

func _test_save_safety_contract() -> void:
	var saved_data := GameState.data.duplicate(true)
	var saved_block := GameState.save_blocked_reason
	var test_path := "user://test_save_safety.json"
	var tmp_path := test_path + GameState.SAVE_TMP_SUFFIX
	var corrupt_path := test_path + GameState.SAVE_CORRUPT_SUFFIX

	# 1. Atomic write & round-trip load
	GameState.data = GameState.default_data()
	GameState.data["seeds"] = 432
	GameState.data["xp"] = 777
	_check(GameState.save_data(test_path), "atomic save_data to test path should succeed")
	_check(not FileAccess.file_exists(tmp_path), "atomic save should not leave behind a .tmp file")
	GameState.data = GameState.default_data()
	GameState.load_data(test_path)
	_check(int(GameState.data["seeds"]) == 432 and int(GameState.data["xp"]) == 777, "round-trip load should restore seeds and xp")

	# 2. Missing/older schema_version migrates forward to 1
	var migrated := GameState.migrate_data({"seeds": 88})
	_check(int(migrated["schema_version"]) == GameState.SCHEMA_VERSION and int(migrated["seeds"]) == 88, "migrate_data should backfill schema_version without losing fields")

	# 3. Corrupt JSON backs up original file and falls back to defaults
	var bad_file := FileAccess.open(test_path, FileAccess.WRITE)
	bad_file.store_string("{not valid json")
	bad_file.close()
	GameState.load_data(test_path)
	_check(FileAccess.file_exists(corrupt_path), "corrupt save should be backed up to .corrupt")
	_check(int(GameState.data["seeds"]) == 0, "corrupt save should fall back to default seeds")

	# 4. Future schema_version blocks writes to SAVE_PATH (preservation safety)
	var future_file := FileAccess.open(test_path, FileAccess.WRITE)
	future_file.store_string(JSON.stringify({"schema_version": GameState.SCHEMA_VERSION + 5, "seeds": 99}))
	future_file.close()
	GameState.load_data(test_path)
	_check(not GameState.save_blocked_reason.is_empty(), "future schema_version should set save_blocked_reason")
	_check(not GameState.save_data(GameState.SAVE_PATH), "save_data should refuse to overwrite SAVE_PATH when blocked by future schema_version")
	_check(int(GameState.data["seeds"]) == 99, "future schema_version save data should remain readable in memory")

	# Cleanup temp files and restore GameState
	for p in [test_path, tmp_path, corrupt_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	GameState.data = saved_data
	GameState.save_blocked_reason = saved_block

func _test_legacy_web_save_import_contract() -> void:
	var legacy_json := JSON.stringify({
		"version": 5,
		"level": 18,
		"highestUnlockedLevel": 22,
		"completedLevels": [1, 2, 3, 21],
		"totalPuzzleCompletions": 25,
		"seeds": 1450,
		"unlockedAchievements": ["night-bloomer", "petal-poet"],
		"categoriesSeen": ["Nature", "Gardening", "Birds"],
		"foundDiagonal": true,
		"ownedPlants": ["moss-sprout", "sun-fern"],
		"wateredTimestamps": {"moss-sprout": 1700000000},
		"growthByPlant": {"moss-sprout": 0.75},
		"bonusWordsFound": 14,
		"unlockedThemes": ["midnight"],
		"hasGoldenCrest": true,
		"difficultyMode": "challenging",
		"favoriteCategories": ["Nature"],
		"useFavorites": true,
		"themeMode": "midnight",
		"musicMuted": true,
		"musicVolume": 0.4,
		"sfxMuted": false,
		"sfxVolume": 0.8,
		"powerupInventory": {"lumina-cyclone": 3, "super-root": 1.9, "unknown": 5},
		"levelsCompletedWithoutHint": 9,
		"maxBonusWordsInLevel": 4,
		"reverseWordsFound": 7,
		"plantsBloomed": 3,
		"bloomedRarityTierIds": ["Common", "Uncommon"],
		"uniqueCategoriesCompleted": 6,
		"powerupsUsed": 5,
		"remedyCharges": 2,
		"claimedRegionRewards": ["glowing-grove:entry", "glowing-grove:completion"],
	})
	var parsed: Dictionary = JSON.parse_string(legacy_json)
	var imported := GameState.import_legacy_save_dict(parsed)
	_check(bool(imported.get("imported_legacy_web_save", false)), "legacy web import should set imported_legacy_web_save marker")
	_check(int(imported["highest_unlocked_level"]) == 22, "legacy highestUnlockedLevel should map cleanly")
	_check(imported["completed_levels"] == [1, 2, 3, 21] and int(imported["total_puzzle_completions"]) == 25, "legacy completedLevels and completions should carry over as ints")
	_check(int(imported["seeds"]) == 1450 and bool(imported["has_golden_crest"]), "legacy seeds and Golden Crest should carry over")
	_check(imported["owned_plants"] == ["moss-sprout", "sun-fern"] and int(imported["plants_bloomed"]) == 3, "legacy garden plants and bloom count should carry over")
	_check(imported["bloomed_rarity_tier_ids"] == ["Common", "Uncommon"] and int(imported["remedy_charges"]) == 2, "legacy rarity tier ids and remedy charges should carry over")
	_check(imported["unlocked_achievements"] == ["night-bloomer", "petal-poet"] and bool(imported["found_diagonal"]), "legacy achievements and diagonal stat should carry over")
	_check(int(imported["bonus_words_found"]) == 14 and int(imported["reverse_words_found"]) == 7 and int(imported["powerups_used"]) == 5, "legacy lifetime stats should carry over")
	_check(imported["powerup_inventory"]["lumina-cyclone"] == 3 and imported["powerup_inventory"]["super-root"] == 1 and not imported["powerup_inventory"].has("unknown"), "legacy powerup inventory should normalize safely")
	_check(imported["claimed_region_rewards"] == ["glowing-grove:entry", "glowing-grove:completion"], "legacy region reward claims should carry over")
	_check(imported["difficulty_mode"] == "challenging" and bool(imported["music_muted"]) and is_equal_approx(float(imported["music_volume"]), 0.4), "legacy preferences should carry over")
	_check(imported["garden_boost_loadout"] == GameState.default_garden_boost_loadout(), "Godot-only loadout field should backfill safely on legacy import")
	var empty_import := GameState.import_legacy_save_dict({})
	_check(int(empty_import["highest_unlocked_level"]) == 1 and int(empty_import["seeds"]) == 0, "empty legacy save should fall back cleanly to defaults")

func _test_unlisted_bonus_words() -> void:
	GameState.data = GameState.default_data()
	var view = load("res://scenes/puzzle.tscn").instantiate()
	add_child(view)
	await get_tree().process_frame
	view.puzzle = {"target_words": ["OTHER"], "bonus_words": ["CAT", "DOG"]}
	# Use a square board; each bonus is an actual three-letter row.
	view.puzzle["grid"] = [["C", "A", "T", "X"], ["D", "O", "G", "X"], ["S", "U", "N", "X"], ["C", "A", "R", "X"]]
	view.board_view.setup(view.puzzle["grid"], view.visual_theme.tiles)
	view._rebuild_word_list()
	var seeds_before := int(GameState.data["seeds"])
	var words := ["CAT", "DOG", "SUN", "CAR"]
	for row in range(words.size()):
		view._on_word_selected(words[row], [Vector2i(0, row), Vector2i(1, row), Vector2i(2, row)])
	_check(view.bonus_words_this_level == 4 and view.bonus_word_list.get_child_count() == 4, "all four bonus discoveries must count and appear even with only two initial hints")
	_check(int(GameState.data["seeds"]) == seeds_before + 4 * Economy.REWARDS["BONUS_WORD_SEEDS"], "unlisted bonuses must earn the same rewards")
	view._on_word_selected("SUN", [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)])
	_check(view.bonus_words_this_level == 4, "duplicate bonus selections must not earn rewards twice")
	_check(not view.level_complete, "bonus discoveries must not complete the target list")
	var reverse_match := WordSelection.classify("POOL", "LOOP", ["LOOP"], {"LOOP": "LOOP"}, {"POOL": true})
	_check(reverse_match["kind"] == "bonus-found" and reverse_match["word"] == "POOL", "a new bonus dragged in its own direction must still count")
	view.queue_free()
	await get_tree().process_frame

func _test_shaped_progression() -> void:
	_check(RegionTuning.get_region_puzzle_difficulty(2, "standard")["board_shape"] == "rectangle", "first two levels should remain square")
	for level in range(3, 25):
		var difficulty := RegionTuning.get_region_puzzle_difficulty(level, "standard")
		var allowed_shapes := ["rectangle", "diamond"] if level < 6 else ["rectangle", "diamond", "triangle"]
		_check(allowed_shapes.has(difficulty["board_shape"]), "basic shapes should use only the unlocked shape pool")
		var generated := PuzzleGenerator.generate_puzzle(["CAT", "DOG", "SUN"], [], "Test", level, "standard", _rng(level), difficulty)
		_check(PuzzleGenerator.validate_puzzle_invariants(generated, difficulty).is_empty(), "shaped campaign puzzles must contain legal solvable targets")
		var fallback := PuzzleGenerator._emergency_fallback(["CAT", "DOG", "SUN"], [], difficulty, "Test", "standard", _rng(level))
		_check(fallback["board"]["shape"] == difficulty["board_shape"] and PuzzleGenerator.validate_puzzle_invariants(fallback, difficulty).is_empty(), "fallback must preserve shape and targets")
	var previous := 0.0
	for level in range(1, 21):
		var difficulty := RegionTuning.get_region_puzzle_difficulty(level, "standard")
		_check(float(difficulty["diagonal_probability"]) > previous, "difficulty should increase each early level")
		previous = float(difficulty["diagonal_probability"])

func _test_journey_resolution_contract() -> void:
	var base := "res://assets/backgrounds/levels/glowing-grove-landscape.webp"
	_check(JourneyArtResolution.select_path(base, 1.0) == base, "standard resolution should use 1x painting")
	_check(JourneyArtResolution.select_path(base, 1.5).ends_with("-2x.webp"), "intermediate resolution should use 2x painting")
	_check(JourneyArtResolution.select_path(base, 2.6).ends_with("-3x.webp"), "4K resolution should use 3x painting")
	base = JourneyPanorama.art_path(0)
	_check(JourneyArtResolution.select_path(base, 1.0).ends_with("Slice-01-1x.png"), "panorama should use the explicit1x tier")
	_check(JourneyArtResolution.select_path(base, 1.5).ends_with("Slice-01-2x.png"), "panorama should select2x without stacking suffixes")
	_check(JourneyArtResolution.select_path(base, 2.6).ends_with("Slice-01-3x.png"), "panorama should select3x without stacking suffixes")

func _test_journey_scenery_contract() -> void:
	var levels = load("res://scenes/levels_view.tscn").instantiate()
	add_child(levels)
	var paths = levels.path_authoring.get_children()
	_check(paths.size() == 26, "approved panorama should have26 edge-to-edge panels")
	_check(levels._level_positions.size() == 130, "journey includes the campaign and30 extension levels")
	for index in range(1, paths.size()):
		var previous = paths[index - 1]
		var current = paths[index]
		var end: Vector2 = previous.position + previous.curve.get_point_position(previous.curve.point_count - 1)
		var start: Vector2 = current.position + current.curve.get_point_position(0)
		_check(end.is_equal_approx(start), "panorama routes must join exactly")
	for level in range(1, 130):
		_check(levels._level_positions[level].distance_to(levels._level_positions[level + 1]) > 68.0, "neighboring level stones must not overlap")
	for region in Regions.REGIONS:
		for level in range(region.start, region.end + 1):
			var panel := int(levels._level_positions[level].x / JourneyPanorama.SIZE.x)
			_check(Regions.REGIONS[JourneyPanorama.REGION_INDEX[panel]].id == region.id, "campaign artwork must retain region boundaries")
	levels._on_resized()
	var loaded := 0
	for background in levels._region_backgrounds:
		if background.texture != null:
			loaded += 1
			_check(background.material == null and not background.region_enabled, "new artwork must stay opaque and uncropped")
	_check(loaded > 0 and loaded < 8, "only nearby background textures should be resident")
	levels.camera.position.x = JourneyPanorama.SIZE.x * 22.5
	levels._refresh_backgrounds()
	_check(levels._region_backgrounds[22].texture != null, "scrolling must load the bioluminescent artwork")
	_check(levels._region_backgrounds[0].texture == null, "distant texture references must be released")
	var depth = levels._depth_layers
	_check(depth.planes.size() == 5, "journey should restore five independent parallax depths")
	var sizes := {}
	var heights := {}
	var mirrors := {}
	for sprite in depth.sprites:
		if sprite.get_meta("rooted"):
			sizes[sprite.get_meta("target")] = true
			heights[sprite.get_meta("anchor_y")] = true
			mirrors[sprite.flip_h] = true
	_check(sizes.size() >= 7 and heights.size() >= 7 and mirrors.size() == 2, "complete cutouts need varied scale, height and horizontal mirroring")
	_check(levels.LOCAL_SHOWERS.size() == 2, "rain should be restricted to two local scenes")
	var rock_art := {}
	var hanging_count := 0
	for sprite in depth.sprites:
		if sprite.get_meta("art").contains("summit/") or sprite.get_meta("art").contains("boulder-"):
			rock_art[sprite.get_meta("art")] = true
		if sprite.has_meta("hanging"):
			hanging_count += 1
			_check(not sprite.get_meta("art").contains("woodland-lantern"), "suspended lanterns must never use standing post artwork")
	_check(rock_art.size() == 5, "Cloudreach should use five distinct rock silhouettes")
	_check(hanging_count >= 5, "wooded scenes need suspended overhead lanterns")
	depth.update_view(Vector2(JourneyPanorama.SIZE.x * 12.5, 384), Vector2(1200, 768), 1.0, false, true, 0.1)
	var bank_count := 0
	for sprite in depth.sprites:
		if sprite.get_meta("panel") == 12 and sprite.get_meta("art").contains("alpine-bank-v2"):
			bank_count += 1
			_check(sprite.texture != null and not sprite.flip_h, "alpine bank must load with its authored lighting orientation")
			_check(sprite.texture.get_image().get_pixel(0, 0).a < 0.1, "alpine bank must have a transparent upper backdrop")
			var foot: float = sprite.position.y + sprite.texture.get_height() * sprite.scale.y * 0.5
			_check(foot >= 795.9, "connected meadow bank base must stay below the viewport")
	_check(bank_count == 1, "scene13 should use one connected foreground bank")
	depth._star_clock = 0.0
	depth.update_view(Vector2(JourneyPanorama.SIZE.x * 8.5, 384), Vector2(1200, 768), 1.0, false, true, 0.3)
	_check(depth._star.visible, "starry scenes should occasionally show a shooting star")
	depth.update_view(Vector2(JourneyPanorama.SIZE.x * 8.5, 384), Vector2(1200, 768), 1.0, true, true, 0.1)
	_check(not depth._star.visible, "reduced motion should suppress shooting stars")
	depth.update_view(Vector2(JourneyPanorama.SIZE.x * 4.5, 384), Vector2(1200, 768), 1.0, false, true, 0.1)
	_check(depth.planes[0].scroll_scale.x < depth.planes[2].scroll_scale.x and depth.planes[3].scroll_scale.x < depth.planes[4].scroll_scale.x, "depth planes should travel at distinct speeds")
	for sprite in depth.sprites:
		if sprite.texture != null:
			_check(sprite.texture.get_image().get_pixel(0, sprite.texture.get_height() - 1).a < 0.1, "parallax cutouts must not have opaque canvas backgrounds")
			if sprite.get_meta("rooted"):
				var bottom: float = depth._painted_bottoms.get(sprite.get_meta("art").trim_prefix(depth.ROOT), 1.0)
				var foot: float = sprite.position.y + sprite.texture.get_height() * sprite.scale.y * (bottom - 0.5)
				_check(foot >= 795.9, "painted ground contacts must remain occluded below the viewport edge")
		if sprite.has_meta("edge_anchor"):
			_check(sprite.get_meta("panel") % 26 in [0, 2, 4, 7, 9, 17, 21, 23, 25], "cropped canopy graphics need authored scene placements")
	depth.update_view(Vector2(5500, 384), Vector2(1200, 768), 2.0, true, true, 0.1)
	for plane in depth.planes:
		_check(plane.scroll_scale.x == 1.0, "reduced motion must stop parallax drift")
	depth.update_view(Vector2(5500, 384), Vector2(1200, 768), 1.0, false, false, 0.1)
	for light in depth.lights:
		_check(not light.enabled and light.range_item_cull_mask == 2, "environmental glow honors effects settings and excludes level stones")
	var old_frontier: int = GameState.data.highest_unlocked_level
	GameState.data.highest_unlocked_level = 131
	levels._rebuild()
	_check(levels._level_positions.has(131) and levels._panel_count == 52, "returning to Levels must refresh the frontier in the next loop")
	GameState.data.highest_unlocked_level = old_frontier
	var root := Node2D.new()
	JourneyPanorama.build_paths(root, 2)
	var loop_levels := JourneyPanorama.sample_levels(root.get_children(), 260)
	_check(loop_levels[131].is_equal_approx(loop_levels[1] + Vector2(JourneyPanorama.SIZE.x * 26, 0)), "progress beyond130 must continue at the next panorama loop")
	root.free()
	levels.queue_free()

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
		{"kind": "xp-award"},
	]
	var ordered := PresentationQueue.build_presentation_queue(events)
	var kinds: Array = ordered.map(func(event): return event["kind"])
	_check(kinds == ["level-complete", "rank-promotion", "milestone", "achievement", "reward-summary", "xp-award"], "presentation order should be canonical")

func _test_level_completion_and_replay() -> void:
	GameState.data = GameState.default_data()
	LevelFlow.promotion_queue.clear()
	LevelFlow.milestone_queue.clear()
	var first := LevelFlow.complete_level(1, "Nature", false, 0, 1, _rng(7))
	_check(first["seeds_earned"] == 0 and not first["stage_complete"], "game one must not grant the stage completion reward")
	_check(GameState.data["highest_unlocked_level"] == 1 and GameState.data["completed_levels"].is_empty(), "game one must keep the current level locked to its stage")
	var second := LevelFlow.complete_level(1, "Nature", false, 0, 1, _rng(7), 1)
	_check(not second["stage_complete"] and GameState.data["highest_unlocked_level"] == 1, "game two must not unlock the next level")
	var third := LevelFlow.complete_level(1, "Nature", false, 0, 1, _rng(7), 2)
	_check(third["seeds_earned"] == Economy.REWARDS["LEVEL_COMPLETE_SEEDS"] and third["stage_complete"], "game three must grant the stage completion reward")
	_check(GameState.data["completed_levels"].has(1), "first completion should record level")
	_check(GameState.data["highest_unlocked_level"] == 2, "frontier should advance after completion")
	_check(GameState.data["total_puzzle_completions"] == 3, "every game completion should bump total_puzzle_completions")
	var replay := LevelFlow.complete_level(1, "Nature", false, 0, 1, _rng(7))
	_check(replay["seeds_earned"] == Economy.REWARDS["REPLAY_COMPLETE_SEEDS"], "replay should use replay reward")
	_check(GameState.data["completed_levels"].size() == 1, "replay should not duplicate completed level")
	_check(GameState.data["total_puzzle_completions"] == 4, "replay should still count as a puzzle completion")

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

func _test_journey_path_contract() -> void:
	var panel_ids := ["01-glowing-grove", "02-grove-to-falls", "03-sunlit-falls", "04-falls-to-crystal", "05-crystal-conservatory", "06-crystal-to-hollows", "07-mosswood-hollows", "08-hollows-to-summit", "09-cloudreach-summit", "10-summit-to-beyond", "11-verdant-beyond"]
	var previous_end := Vector2.ZERO
	for index in range(panel_ids.size()):
		var curve := load("res://paths/panels/%s.tres" % panel_ids[index]) as Curve2D
		_check(curve != null and curve.point_count >= 2, "journey panel should have an editable authored curve: %s" % panel_ids[index])
		if curve == null or curve.point_count < 2:
			continue
		var world_offset := Vector2(index * 1100.0, 0)
		var start := world_offset + curve.get_point_position(0)
		if index > 0:
			_check(start.is_equal_approx(previous_end), "adjacent journey curves should share an exact endpoint: %s" % panel_ids[index])
			_check(curve.get_point_out(0).normalized().is_equal_approx(Vector2.RIGHT), "journey entry tangent should face right: %s" % panel_ids[index])
		previous_end = world_offset + curve.get_point_position(curve.point_count - 1)

func _test_accessibility_contract() -> void:
	var defaults := GameState.default_data()
	for preference in ["reduced_motion", "particles_enabled", "high_contrast", "color_blind_safe", "reading_friendly_text", "large_text", "no_timers"]:
		_check(defaults.has(preference), "accessibility preference should be persisted: %s" % preference)
	_check(PuzzleBoardView.CELL_SIZE >= 44.0, "board tiles should meet minimum touch target size")
	var tile_scene := load("res://scenes/board_tile.tscn") as PackedScene
	var tile: BoardTile = tile_scene.instantiate()
	add_child(tile)
	var authored_tile_visuals := VisualThemeManager.DEFAULT_THEME.tiles.duplicate(true) as TileVisualSet
	authored_tile_visuals.artwork_key = "glowing-grove"
	tile.configure("A", Vector2i.ZERO, authored_tile_visuals, 5)
	_check(tile.visual_root != null and tile.physics_mass > 0.0, "tile artwork should use an independent spring-physics body")
	tile.apply_physics_impulse(Vector2(12.0, -20.0), 0.5)
	_check(tile._physics_active, "tile impulses should activate acceleration and rotation simulation")
	var normal_texture := tile.artwork.texture as AtlasTexture
	var alternate_scale := Vector2(normal_texture.atlas.get_size()) / TileVisualSet.ALT_BASE_ATLAS_SIZE
	_check(normal_texture != null and normal_texture.region.position.is_equal_approx(TileVisualSet.ALT_BASE_STATE_ORIGINS["normal"] * alternate_scale), "Glowing Grove normal tiles must use the first authored alternate set")
	tile.set_found(Color("d99222"), "BONUS", "bonus")
	var bonus_glow_style := tile.found_glow.get_theme_stylebox("panel") as StyleBoxFlat
	var bonus_glow_color := bonus_glow_style.border_color
	var bonus_texture := tile.artwork.texture as AtlasTexture
	_check(bonus_texture != null and bonus_texture.region.position.is_equal_approx(TileVisualSet.ALT_BASE_STATE_ORIGINS["bonus"] * alternate_scale), "bonus tiles must use the third authored alternate set")
	tile.set_found(Color("39a85a"), "TARGET", "target")
	var target_glow_style := tile.found_glow.get_theme_stylebox("panel") as StyleBoxFlat
	var target_texture := tile.artwork.texture as AtlasTexture
	tile.set_found(Color("d99222"), "BONUS-OVERLAP", "bonus")
	_check(tile._found_kind == "target" and tile.found_glow.visible, "target underlay should take priority over a crossing bonus underlay")
	_check(tile.found_glow.z_index == 0 and tile.found_glow.get_index() < tile.background.get_index(), "found underlay must draw above the board surface but beneath the tile")
	_check(not bonus_glow_color.is_equal_approx(target_glow_style.border_color), "bonus tiles must use their distinct yellow/gold found underglow color")
	_check(target_texture != null and target_texture.region.position.is_equal_approx(TileVisualSet.ALT_BASE_STATE_ORIGINS["target"] * alternate_scale), "target tiles must use the second authored alternate set")
	_check(tile.artwork.material == null, "authored alternate tile states must not use a shader")
	for tier in range(1, 4):
		var sharp_texture := authored_tile_visuals.letter_texture("A", float(tier), "target") as AtlasTexture
		_check(sharp_texture.atlas.resource_path.ends_with("letters-alt-%dx.png" % tier), "alternate tile state must select its %dx density sheet" % tier)
	tile.queue_free()

func _test_progression_schema_contract() -> void:
	# Additive fields laid down ahead of the XP/Rank/Mastery redesign --
	# keep the persisted progression schema stable as those systems evolve.
	var defaults := GameState.default_data()
	_check(defaults.get("xp", -1) == 0, "xp should default to zero")
	_check(defaults.get("xp_granted_discovery_ids") is Array and defaults["xp_granted_discovery_ids"].is_empty(), "xp_granted_discovery_ids should default to an empty array")
	_check(defaults.get("stage_progress") is Dictionary and defaults["stage_progress"].is_empty(), "stage_progress should default to an empty dictionary")
	var merged := GameState._merge_with_defaults({"xp": 250})
	_check(merged["xp"] == 250, "an old save's xp should survive the backfill merge")
	_check(merged["stage_progress"] is Dictionary and merged["stage_progress"].is_empty(), "an old save missing stage_progress should backfill to an empty dictionary")
	var malformed := GameState._merge_with_defaults({"xp": "not-a-number", "xp_granted_discovery_ids": "not-an-array", "stage_progress": []})
	_check(malformed["xp"] == 0, "malformed xp should backfill to zero")
	_check(malformed["xp_granted_discovery_ids"] is Array and malformed["xp_granted_discovery_ids"].is_empty(), "malformed discovery grants should backfill to an empty array")
	_check(malformed["stage_progress"] is Dictionary and malformed["stage_progress"].is_empty(), "malformed stage progress should backfill to an empty dictionary")

func _test_progression_modules_contract() -> void:
	# Prove the pure progression modules and their persistence seam, matching the
	# progression redesign proposal's worked examples.
	var xp := PlayerProgression.calculate_xp({"bonus_words": 5, "no_hint": true, "seed_discoveries": 3})
	_check(xp == 180, "base+bonus+no_hint+seeds worked example should total 180 XP, got %d" % xp)
	var modified := PlayerProgression.calculate_xp({"bonus_words": 5, "no_hint": true, "seed_discoveries": 3}, 1.25)
	_check(modified == 225, "a 1.25 challenge modifier should scale the same breakdown to 225 XP, got %d" % modified)
	_check(PlayerProgression.get_rank(0)["title"] == "Seedling", "zero xp should be the first rank")
	_check(PlayerProgression.get_rank(499)["title"] == "Seedling", "rank boundary should keep 499 XP in Seedling")
	_check(PlayerProgression.get_rank(500)["title"] == "Sprout", "rank boundary should promote at 500 XP")
	_check(PlayerProgression.get_rank(1500)["title"] == "Sapling", "rank boundary should promote at 1500 XP")
	_check(PlayerProgression.get_rank(15000)["title"] == "Gardener", "rank boundary should promote at 15000 XP")
	_check(PlayerProgression.get_rank(75000)["title"] == "Botanist", "rank boundary should promote at 75000 XP")
	_check(PlayerProgression.get_rank(250000)["title"] == "Naturalist", "rank boundary should promote at 250000 XP")
	_check(PlayerProgression.get_rank(750000)["title"] == "Master Gardener", "rank boundary should promote at 750000 XP")
	_check(PlayerProgression.get_rank(1000000)["title"] == "Master Gardener", "very high xp should resolve to the terminal rank")
	_check(PlayerProgression.get_rank_progress(1000000) == 1.0, "the terminal rank should always report full progress")
	_check(PlayerProgression.get_rank_progress(-10) == 0.0, "negative XP should clamp rank progress to zero")
	_check(PlayerProgression.get_promotion(0, 0) == null, "no xp change should never report a promotion")
	var promotion: Variant = PlayerProgression.get_promotion(0, 500)
	_check(promotion != null and promotion["to"]["title"] == "Sprout", "crossing a rank boundary should report a promotion")
	_check(PlayerProgression.get_promotion(500, 1499) == null, "remaining inside a rank should not report a promotion")
	LevelFlow.promotion_queue.clear()
	LevelFlow.queue_xp_promotion(0, 500)
	_check(LevelFlow.promotion_queue.size() == 1 and LevelFlow.promotion_queue[0]["to"]["title"] == "Sprout", "XP rank promotion should use the shared presentation queue")

	var implicit_stage := Stages.get_stage(1)
	_check(implicit_stage["games"].size() == 3, "a standard level should synthesize three games")
	_check(bool(implicit_stage["games"][0]["required"]), "the implicit default game should be required")
	_check(not Stages.all_required_games_completed(implicit_stage, [0]), "one game should not satisfy a standard level")
	_check(Stages.all_required_games_completed(implicit_stage, [0, 1, 2]), "three games should satisfy a standard level")
	var expected_counts := {1: 3, 5: 3, 6: 5, 9: 5, 10: 5, 11: 10, 20: 10, 21: 20, 30: 20, 31: 30, 100: 90, 130: 120, 131: 130}
	for level in expected_counts:
		_check(Stages.get_stage(level)["games"].size() == expected_counts[level], "required games must grow with the level band, including beyond the campaign")
	_check(not Stages.all_required_games_completed(implicit_stage, []), "an unplayed implicit stage should not be satisfied")
	var multi_stage := {"level": 23, "games": [
		{"required": true}, {"required": true}, {"required": false}
	]}
	_check(not Stages.all_required_games_completed(multi_stage, [0]), "a multi-game stage should wait for every required game")
	_check(Stages.all_required_games_completed(multi_stage, [0, 1]), "optional games should not block stage completion")
	var pilot_stage := Stages.get_stage(23)
	_check(pilot_stage["games"].size() == 20, "pilot stage should preserve authored games and meet the progression floor")
	_check(pilot_stage["games"][0]["word_source"]["category_name"] == "Nature", "pilot game one should use its authored category")
	_check(pilot_stage["games"][1]["xp_multiplier"] == 1.25, "pilot game two should use its authored XP modifier")
	var authored_pilots := {10: "glowing-grove", 25: "sunlit-falls", 35: "crystal-conservatory", 45: "mosswood-hollows", 60: "cloudreach-summit", 80: "verdant-beyond"}
	for level in authored_pilots:
		var authored_stage := Stages.get_stage(level)
		_check(authored_stage["games"].size() == Stages.required_game_count_for_level(level), "authored pilot level %d should still meet its progression floor" % level)
		_check(authored_stage["games"][0]["visual_theme_key"] == authored_pilots[level], "authored pilot level %d should select its region theme" % level)
		_check(authored_stage["games"][1]["word_source"]["category_name"] == "Gardening", "authored pilot level %d should provide a second category" % level)
	var base_tuning := RegionTuning.get_region_puzzle_difficulty(23, "standard")
	var tuned_game := {"difficulty_override": {"grid_size_delta": 1}, "modifier": {"difficulty_bias": {"diagonal_probability_delta": 0.1}}}
	var tuned := Stages.apply_game_tuning(base_tuning, tuned_game)
	_check(tuned["grid_size"] == base_tuning["grid_size"] + 1, "authored difficulty overrides should apply to the active game")
	_check(float(tuned["diagonal_probability"]) > float(base_tuning["diagonal_probability"]), "authored modifier difficulty bias should apply after the game override")
	var themed := PuzzleRegionTheme.for_level(23, "sunlit-falls")
	_check(themed.key == "sunlit-falls", "authored visual theme keys should override the region theme")
	var progress := GameState.default_data()
	GameState.data = progress
	var first_game := GameState.record_game_completed(23, 0, 2, false)
	var duplicate_game := GameState.record_game_completed(23, 0, 4, false)
	_check(first_game["games_completed"] == [0] and duplicate_game["games_completed"] == [0], "stage game completion should be idempotent")
	_check(duplicate_game["bonus_words_found"] == 6, "stage progress should accumulate bonus words")
	GameState.data = GameState.default_data()
	LevelFlow.promotion_queue.clear()
	LevelFlow.milestone_queue.clear()
	var pilot_first := LevelFlow.complete_level(23, "Nature", false, 0, 1, _rng(11), 0)
	_check(not pilot_first["stage_complete"] and GameState.data["highest_unlocked_level"] == 1, "pilot game one should not advance the frontier early")
	var pilot_second := LevelFlow.complete_level(23, "Gardening", false, 0, 1, _rng(11), 1)
	_check(not pilot_second["stage_complete"], "two authored games must not bypass the progression floor")
	for index in range(2, 19):
		var intermediate := LevelFlow.complete_level(23, "Nature", false, 0, 1, _rng(11), index)
		_check(not intermediate["stage_complete"], "intermediate games must keep the level locked")
	var pilot_final := LevelFlow.complete_level(23, "Nature", false, 0, 1, _rng(11), 19)
	_check(pilot_final["stage_complete"] and GameState.data["highest_unlocked_level"] == 24, "all required games should complete the stage and advance the frontier")
	_check(GameState.data["completed_levels"] == [23], "pilot stage should record one completed level after its required games finish")

	var mastery_none := Mastery.compute_mastery(implicit_stage, {})
	_check(mastery_none["stars"] == 0 and not mastery_none["fully_mastered"], "an unplayed stage should have zero mastery")
	var mastery_full := Mastery.compute_mastery(implicit_stage, {"games_completed": [0, 1, 2]})
	_check(mastery_full["stars"] == 5 and mastery_full["fully_mastered"], "completing every game should fully master an implicit single-game stage")
	var first_claim: Variant = Mastery.claim_mastery_reward({}, "1", "mastery-5star", 50)
	_check(first_claim != null and first_claim["reward"] == 50, "an unclaimed mastery reward should be claimable")
	var second_claim: Variant = Mastery.claim_mastery_reward(first_claim["state"], "1", "mastery-5star", 50)
	_check(second_claim == null, "a mastery reward should not be claimable twice")
	var pilot_mastery := Mastery.compute_mastery(pilot_stage, {"games_completed": [0, 1, 2, 3, 4]})
	_check(pilot_mastery["stars"] == 1 and not pilot_mastery["fully_mastered"], "pilot mastery should show partial progress after five of twenty games")

func _test_garden_discovery_xp_contract() -> void:
	GameState.data = GameState.default_data()
	var xp_before := int(GameState.data["xp"])
	GardenManager.register_blooms(["Rare"])
	_check(int(GameState.data["xp"]) == xp_before + PlayerProgression.XP_SOURCES["new_rarity_tier"], "reaching a new rarity tier for the first time should grant a one-time XP bonus")
	var xp_after_first := int(GameState.data["xp"])
	GardenManager.register_blooms(["Rare"])
	_check(int(GameState.data["xp"]) == xp_after_first, "reaching the same rarity tier again should not grant XP twice")
	_check(int(GameState.data["plants_bloomed"]) == 2, "plants_bloomed should still count every bloom, not just new-tier ones")

func _test_puzzle_refresh() -> void:
	GameState.data = GameState.default_data()
	var view = load("res://scenes/puzzle.tscn").instantiate()
	add_child(view)
	await get_tree().process_frame
	await get_tree().process_frame
	var play_scroll := view.get_node("Margin/Scroll") as ScrollContainer
	_check(play_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_NEVER, "Play overflow should remain scrollable without drawing a visible scrollbar")
	var root_scrollbars: Array = view.get_children().filter(func(child): return child is VScrollBar)
	_check(root_scrollbars.is_empty(), "Play must not create a separate edge scrollbar that can bleed into other pages")
	view.size = Vector2(1200, 800)
	view._resize_board_for_viewport()
	# Target Words and Bonus Discoveries always stack as two full-width
	# sections now (see the reference redesign), not side-by-side columns;
	# bonus discoveries render as a wrapping HFlowContainer of chips, so they
	# no longer track an explicit column count either.
	_check(view.word_columns.vertical and view.word_list.columns == (2 if view.word_list.get_child_count() > view.WORD_ROWS_BEFORE_SPLIT else 1), "the found list should split into two columns only when its length needs it")
	while view.word_list.get_child_count() <= view.WORD_ROWS_BEFORE_SPLIT:
		view.word_list.add_child(Label.new())
	view._update_word_list_columns(1200.0)
	_check(view.word_list.columns == 2, "only the list exceeding six rows should expand to two columns")
	view.size = Vector2(720, 1000)
	view._resize_board_for_viewport()
	_check(view.word_columns.vertical and view.word_list.columns == 2, "mobile layouts should stack the groups and preserve independent, need-based column counts")
	view.size = Vector2(400, 900)
	view._resize_board_for_viewport()
	_check(view.word_columns.vertical and view.word_list.columns == 1, "narrow phones should fall back to one readable column per word group")
	view.size = get_viewport().get_visible_rect().size
	view._resize_board_for_viewport()
	view.load_level(23)
	_check(not view.board_view._in_bounds(Vector2i.ZERO), "diamond corner must not be selectable")
	_check(view.board_view._tiles.size() < view.board_view.grid_size * view.board_view.grid_size, "shape must be visible as empty cells inside the square grid")
	_check(view.stage_progress_label.text.contains("20 games remaining until Level 24"), "stage header should count required games before the next level")
	_check(not view.puzzle["target_words"].is_empty(), "pilot refresh must start with actual target words")
	var previous: Array = view.puzzle["target_words"].duplicate()
	var path: Array = view._path_for_word(previous[0])
	var board: PuzzleBoardView = view.board_view
	var board_surface := view.board_frame.get_theme_stylebox("panel") as StyleBoxFlat
	var word_sidebar := view.get_node("Margin/Scroll/VBox/HBox/SidebarCard") as PanelContainer
	var word_sidebar_surface := word_sidebar.get_theme_stylebox("panel") as StyleBoxFlat
	_check(board_surface.bg_color.is_equal_approx(GlassBlur.PANEL_COLOR) and word_sidebar_surface.bg_color.is_equal_approx(GlassBlur.PANEL_COLOR), "game board and word-list panel must share the glass background color")
	_check(board_surface.border_color.is_equal_approx(GlassBlur.BORDER_COLOR) and word_sidebar_surface.border_color.is_equal_approx(GlassBlur.BORDER_COLOR), "game board and word-list panel must share the glass border color")
	_check(view.board_frame.material is ShaderMaterial and view.summary_card.material is ShaderMaterial and word_sidebar.material is ShaderMaterial, "transparent puzzle panels must use the subtle background-blur material")
	# Reference redesign: found target rows keep the word fully readable (no
	# strike-through) and gain a small green checkmark badge in place of the
	## unfound letter-count tag; bonus chips gain a sparkle prefix and glow.
	var target_card := Label.new()
	target_card.text = "RUINS"
	view._style_word_card(target_card, false)
	_check(target_card.get_node_or_null("LengthTag") != null, "unfound target cards must show a letter-count tag")
	_check(target_card.custom_minimum_size.y < 60.0 and target_card.get_theme_font_size("font_size") >= 20, "word cards should pair compact height with large type")
	view._style_word_card_found(target_card, Color("39a85a"), false)
	_check(target_card.get_node_or_null("LengthTag") == null, "the letter-count tag must be removed once a target word is found")
	_check(target_card.get_node_or_null("FoundCheck") != null, "found target cards must show a checkmark badge")
	_check(target_card.text == "RUINS", "found target words must remain fully readable, not struck through")
	target_card.free()
	var bonus_card := Label.new()
	bonus_card.text = "BONUS"
	view._style_word_card(bonus_card, true)
	_check(bonus_card.text == "• BONUS", "bonus chips must carry the bullet prefix")
	view._style_word_card_found(bonus_card, Color(view.BONUS_COLOR), true)
	_check(bonus_card.get_node_or_null("FoundCheck") == null, "bonus chips do not use the target checkmark badge")
	bonus_card.free()
	var first_cell: Vector2i = board._tiles.keys()[0]
	board.selecting = true
	board.current_path = [first_cell]
	board._update_tile_selection()
	board._update_selection_feedback()
	_check(not board.selection_readout.visible and board.path_overlay.get("preview_active"), "dragging should use the tile animation and status halo without a separate selection readout")
	var diagonal_path := [Vector2i(0, 0), Vector2i(1, 1)]
	var diagonal_offsets: Dictionary = board._calculate_selection_offsets(diagonal_path)
	var diagonal_delta: Vector2 = (board._cell_center(diagonal_path[1]) + diagonal_offsets[diagonal_path[1]]) - (board._cell_center(diagonal_path[0]) + diagonal_offsets[diagonal_path[0]])
	var diagonal_clearance := board.cell_size * 1.5 + 4.0
	_check(diagonal_delta.length() >= diagonal_clearance - 0.01, "rotated diagonal tiles must retain a four-pixel gap along the word")
	_check(is_equal_approx(board._selection_rotation_for_path([Vector2i(0, 0), Vector2i(1, 1)]), deg_to_rad(45.0)), "down-right diagonal selections should rotate tile faces clockwise")
	_check(is_equal_approx(board._selection_rotation_for_path([Vector2i(0, 1), Vector2i(1, 0)]), deg_to_rad(-45.0)), "up-right diagonal selections should rotate tile faces counter-clockwise")
	_check(is_zero_approx(board._selection_rotation_for_path([Vector2i(0, 0), Vector2i(1, 0)])), "horizontal selections should keep tile faces upright")
	var actual_diagonal: Array = []
	for cell: Vector2i in board._tiles:
		var neighbor := cell + Vector2i.ONE
		if board._tiles.has(neighbor):
			actual_diagonal = [cell, neighbor]
			break
	_check(not actual_diagonal.is_empty(), "the puzzle board should expose a diagonal pair for selection feedback")
	if not actual_diagonal.is_empty():
		board.current_path = actual_diagonal
		board._update_tile_selection()
		await get_tree().create_timer(0.2).timeout
		_check(is_equal_approx(board._tiles[actual_diagonal[0]]._selection_rotation, deg_to_rad(45.0)), "diagonal tile faces should rotate while selected")
	board.selecting = false
	board.current_path.clear()
	board._update_tile_selection()
	board._update_selection_feedback()
	await get_tree().create_timer(0.2).timeout
	if not actual_diagonal.is_empty():
		_check(is_zero_approx(board._tiles[actual_diagonal[0]]._selection_rotation), "diagonal tile faces should rotate upright after release")
	_check(not board.path_overlay.get("preview_active"), "releasing the selection should clear the halo")
	board.show_hint([first_cell])
	_check(board.path_overlay.get("hint_cells") == [first_cell] and board._tiles[first_cell]._powerup_tint.a >= 0.6, "hints should show a bright route and strong tile tint")
	board.add_found_path(previous[0], path, Color.GREEN)
	await get_tree().create_timer(0.5).timeout
	board._update_tile_selection()
	_check(board._tiles[path.front()].found_glow.visible and board._tiles[path.front()].overlay.color.a == 0.0, "released selection must retain a found underglow without a foreground overlay")
	_check(board.path_overlay.get("paths").size() == 1, "found-word pill must survive selection release")
	board.resize_board(450.0)
	_check(board.path_overlay.get("paths").size() == 1 and board.path_overlay.get("cell_size") == board.cell_size, "persistent pills must rescale with the board")
	if not view.puzzle["bonus_words"].is_empty():
		var bonus_path: Array = view._path_for_word(view.puzzle["bonus_words"][0])
		board._begin_pointer(0, board._cell_center(bonus_path.front()))
		board._update_pointer(board._cell_center(bonus_path.back()))
		_check(board._tiles[bonus_path.front()]._selection_kind == "bonus", "a complete bonus drag should use the bonus tile treatment")
		board._end_pointer(0)
		_check(not board._tiles[bonus_path.front()]._selected, "bonus tiles should leave the selected state before their found animation starts")
		_check(board._tiles[bonus_path.front()]._scale_tween == null, "the bonus found animation must cancel the competing selection-release scale tween")
	GameState.record_game_completed(23, 0)
	view._refresh_stage_header(Stages.get_stage(23))
	_check(view.stage_progress_label.text.contains("19 games remaining until Level 24"), "stage counter should decrease after a required game completes")
	view._generate()
	_check(not view.puzzle["target_words"].any(func(word): return previous.has(word)), "regeneration should request fresh targets instead of reshuffling the last set")
	_check(view.word_list.get_child_count() == view.puzzle["target_words"].size(), "regeneration should replace the visible target list immediately")
	for index in range(view.word_list.get_child_count()):
		_check(view.word_list.get_child(index).text == view.puzzle["target_words"][index], "visible word labels must match the newly generated targets")
	view.load_level(7)
	_check(view.puzzle["target_words"].size() >= 3, "short-word region tuning must still produce targets for Board Games")
	GameState.data["highest_unlocked_level"] = 9
	view.load_level(9)
	_check(view.stage_progress_label.text.contains("5 games remaining until Level 10") and view.playing_game_index == 0, "entering level nine must show five games before level ten")
	GameState.record_game_completed(9, 0)
	GameState.data = GameState._merge_with_defaults(JSON.parse_string(JSON.stringify(GameState.data)))
	view.load_level(9)
	_check(view.playing_game_index == 1 and view.stage_progress_label.text.contains("4 games remaining until Level 10"), "saved game progress must resume at game two and show four games remaining")
	view.load_level(1)
	GameState.data["highest_unlocked_level"] = 2
	GameState.record_game_completed(1, 0)
	GameState.record_game_completed(1, 1)
	GameState.record_game_completed(1, 2)
	view._advance_pending = true
	view.level_complete = true
	var presentation = load("res://scripts/presentation_layer.gd").new()
	var center := CenterContainer.new()
	center.name = "Center"
	presentation.add_child(center)
	var corner := Control.new()
	corner.name = "CornerAnchor"
	presentation.add_child(corner)
	add_child(presentation)
	GameState.data["no_timers"] = true
	PresentationBus.emit_event("presentation_sequence", {"events": [{"kind": "level-complete", "level": 1}, {"kind": "xp-award", "xp_earned": 125}, {"kind": "reward-summary"}]})
	await get_tree().create_timer(2.0).timeout
	await get_tree().process_frame
	await get_tree().process_frame
	_check(view.playing_level == 2 and not view.level_complete, "completed presentation should generate the next level automatically")
	presentation.queue_free()
	var coach = load("res://scenes/coachmark_layer.tscn").instantiate()
	add_child(coach)
	_check(not coach.visible or coach._bubble.modulate.a == 0.0, "coachmark should stay hidden while wrapped text is being measured")
	for frame in range(4):
		await get_tree().process_frame
	_check(coach._bubble.size.y < 400.0, "coachmark should settle to its content height before appearing")
	coach.queue_free()
	view.queue_free()

func _test_hd_content_contract() -> void:
	_check(HDContent.is_valid_tier("2x") and HDContent.is_valid_tier("3x"), "HDContent should accept 2x and 3x tiers")
	_check(not HDContent.is_valid_tier("4x") and not HDContent.is_valid_tier(""), "HDContent should reject unknown tiers")
	_check(HDContent.pack_path("2x") == "user://packs/hd-2x.pck", "2x pack path should resolve inside user://packs")
	_check(HDContent.pack_path("3x") == "user://packs/hd-3x.pck", "3x pack path should resolve inside user://packs")
	_check(HDContent.pack_path("invalid") == "", "invalid tier pack path must be empty")
	_check(HDContent.tier_for_scale(1.0, false, false) == "", "1.0x desktop scale should stay on bundled 1x")
	_check(HDContent.tier_for_scale(2.0, false, false) == "2x", "2.0x desktop scale should recommend 2x")
	_check(HDContent.tier_for_scale(3.0, false, false) == "3x", "3.0x desktop scale should recommend 3x")
	_check(HDContent.tier_for_scale(3.0, true, false) == "2x", "Android should cap recommendation at 2x")
	_check(HDContent.tier_for_scale(3.0, false, true, false) == "", "Web without R2 must not recommend HD packs")
	_check(HDContent.tier_for_scale(2.0, false, true, true) == "2x", "Web with R2 should recommend 2x at 2.0x scale")
	_check(HDContent.tier_for_scale(3.0, false, true, true) == "3x", "Desktop Web with R2 should recommend 3x at 3.0x scale")
	_check(HDContent.tier_for_scale(3.0, true, true, true) == "2x", "Mobile Web with R2 should cap recommendation at 2x")
	_check(HDContent.format_bytes(512) == "512 B", "format_bytes should format bytes")
	_check(HDContent.format_bytes(1536) == "1.5 KB", "format_bytes should format kilobytes")
	_check(HDContent.format_bytes(5 * 1024 * 1024) == "5.0 MB", "format_bytes should format megabytes")
	var merged := GameState._merge_with_defaults({})
	_check(merged.has("hd_pack_prompt_dismissed") and merged["hd_pack_prompt_dismissed"] == false, "default save should include hd_pack_prompt_dismissed=false")
	var persisted := GameState._merge_with_defaults({"hd_pack_prompt_dismissed": true})
	_check(persisted["hd_pack_prompt_dismissed"] == true, "hd_pack_prompt_dismissed=true should survive merge")
	_check(not HDContent.should_prompt(), "headless test runs must never show the HD download prompt")

func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng
