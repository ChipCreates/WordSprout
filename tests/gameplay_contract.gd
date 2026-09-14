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
	_test_journey_path_contract()
	_test_accessibility_contract()
	_test_journey_scenery_contract()
	_test_journey_resolution_contract()
	AudioManager._music_player.stop()
	await get_tree().process_frame
	await get_tree().process_frame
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

func _rng(seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return rng
