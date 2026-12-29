extends Node

var _failures: Array[String] = []

func _ready() -> void:
	TestHarness.check(_failures, PuzzleViewportPolicy.grid_cap(354.0) == 8, "grid cap at 354px should be 8")
	TestHarness.check(_failures, PuzzleViewportPolicy.grid_cap(394.0) == 10, "grid cap at 394px should be 10")
	TestHarness.check(_failures, PuzzleViewportPolicy.grid_cap(420.0) == 12, "grid cap at 420px should be 12")
	var limited := PuzzleViewportPolicy.limit_difficulty(RegionTuning.get_region_puzzle_difficulty(100, "standard"), 354.0)
	TestHarness.check(_failures, limited["grid_size"] == 8, "limited difficulty should cap grid size to 8")
	TestHarness.check(_failures, limited["target_count"] <= 7 and limited["max_word_length"] <= 8, "limited difficulty should cap target count and word length")
	var rng := RandomNumberGenerator.new()
	var fallback := PuzzleGenerator._emergency_fallback(["ALPHA", "BRAVO", "CHARLIE", "DELTA", "ECHO", "FOXTROT", "GOLF"], ["HOTEL", "INDIA", "JULIET"], limited, "Test", "standard", rng)
	TestHarness.check(_failures, fallback["grid_size"] <= 8 and fallback["target_words"].size() == 7, "emergency fallback should respect the limited grid size and target count")
	var screen: Control
	var shell: Control
	if OS.get_cmdline_user_args().has("--shell"):
		shell = load("res://scenes/main_shell.tscn").instantiate()
		add_child(shell)
		if OS.get_cmdline_user_args().has("--no-coachmark"):
			shell.coachmark_banner.hide()
		screen = shell.tab_instances["play"]
	else:
		screen = load("res://scenes/puzzle.tscn").instantiate()
		add_child(screen)
	await get_tree().process_frame
	for region in Regions.REGIONS:
		var region_filter := ""
		for argument in OS.get_cmdline_user_args():
			if argument.begins_with("--region="):
				region_filter = argument.trim_prefix("--region=")
		if not region_filter.is_empty() and region.id != region_filter:
			continue
		screen.load_level(region.start)
		await get_tree().process_frame
		await get_tree().process_frame
		TestHarness.check(_failures, screen.visual_theme.key == region.id, "%s: visual theme key should match region id" % region.id)
		TestHarness.check(_failures, screen.board_view._visual_set == screen.visual_theme.tiles, "%s: board view should use the region's tile visual set" % region.id)
		if get_viewport().get_visible_rect().size.x >= 900:
			screen.board_view.resize_board(600.0)
			TestHarness.check(_failures, screen.board_view.custom_minimum_size.x >= 590.0, "%s: board should resize to fill available width" % region.id)
		var board: PuzzleBoardView = screen.board_view
		for row in range(board.grid_size):
			for col in range(board.grid_size):
				TestHarness.check(_failures, board._cell_at(Vector2(col + 0.5, row + 0.5) * board.cell_size) == Vector2i(col, row), "%s: cell hit-testing should be consistent with layout" % region.id)
		for letter in "ABCDEFGHIJKLMNOPQRSTUVWXYZ":
			for tier in range(1, 4):
				var texture: AtlasTexture = screen.visual_theme.tiles.letter_texture(letter, float(tier))
				TestHarness.check(_failures, texture != null, "%s: letter_texture should never return null" % region.id)
				if region.id == "glowing-grove":
					TestHarness.check(_failures, texture.atlas.resource_path.ends_with("letters-alt-%dx.png" % tier), "glowing-grove should use the alternate letter atlas")
					var alternate_scale := Vector2(texture.atlas.get_size()) / TileVisualSet.ALT_BASE_ATLAS_SIZE
					TestHarness.check(_failures, texture.region.size.is_equal_approx(TileVisualSet.ALT_BASE_CELL_SIZE * alternate_scale), "glowing-grove alternate atlas region size should scale with the atlas")
				else:
					TestHarness.check(_failures, texture.region.size == Vector2.ONE * 96 * tier, "%s: default atlas region size should scale by tier" % region.id)
		var board_surface := screen.board_frame.get_theme_stylebox("panel") as StyleBoxFlat
		var word_list_surface := screen.get_node("Margin/Scroll/VBox/HBox/SidebarCard").get_theme_stylebox("panel") as StyleBoxFlat
		TestHarness.check(_failures, board_surface.bg_color.is_equal_approx(GlassBlur.PANEL_COLOR), "%s: board surface should use the shared panel color" % region.id)
		TestHarness.check(_failures, board_surface.border_color.is_equal_approx(GlassBlur.BORDER_COLOR), "%s: board surface should use the shared border color" % region.id)
		TestHarness.check(_failures, word_list_surface.bg_color.is_equal_approx(GlassBlur.PANEL_COLOR), "%s: word list surface should use the shared panel color" % region.id)
		TestHarness.check(_failures, word_list_surface.border_color.is_equal_approx(GlassBlur.BORDER_COLOR), "%s: word list surface should use the shared border color" % region.id)
		TestHarness.check(_failures, screen.board_frame.material is ShaderMaterial, "%s: board frame should have a shader material" % region.id)
		if shell != null:
			var header_surface := shell.header.get_theme_stylebox("panel") as StyleBoxFlat
			var sidebar_surface := shell.sidebar.get_theme_stylebox("panel") as StyleBoxFlat
			TestHarness.check(_failures, header_surface.bg_color.is_equal_approx(GlassBlur.PANEL_COLOR), "%s: header surface should use the shared panel color" % region.id)
			TestHarness.check(_failures, sidebar_surface.bg_color.is_equal_approx(GlassBlur.PANEL_COLOR), "%s: sidebar surface should use the shared panel color" % region.id)
			TestHarness.check(_failures, header_surface.border_color.is_equal_approx(GlassBlur.BORDER_COLOR), "%s: header surface should use the shared border color" % region.id)
			TestHarness.check(_failures, sidebar_surface.border_color.is_equal_approx(GlassBlur.BORDER_COLOR), "%s: sidebar surface should use the shared border color" % region.id)
		for orientation in [Vector2(1280, 720), Vector2(720, 1280)]:
			for tier in range(1, 4):
				var path := PuzzleRegionTheme.background_path(screen.visual_theme, orientation, float(tier))
				TestHarness.check(_failures, ResourceLoader.exists(path), "%s: background path should exist for tier %d" % [region.id, tier])
				TestHarness.check(_failures, path.contains("-%dx.png" % tier), "%s: background path should encode its tier" % region.id)
				TestHarness.check(_failures, path.begins_with("res://assets/backgrounds/puzzles/"), "%s: background path should live under the puzzles backgrounds folder" % region.id)
		if DisplayServer.get_name() != "headless":
			screen._resize_board_for_viewport()
			await get_tree().process_frame
			await get_tree().process_frame
			screen.get_node("Margin/Scroll").scroll_horizontal = 0
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("user://puzzle-%s.png" % region.id)
		# Dense board preview: inspect the artwork at its real 12x12 display size.
		var dense_grid: Array = []
		for row in range(12):
			var letters: Array = []
			for col in range(12):
				letters.append("ABCDEFGHIJKLMNOPQRSTUVWXYZ"[(row * 12 + col) % 26])
			dense_grid.append(letters)
		screen.board_view.setup(dense_grid, screen.visual_theme.tiles)
		await get_tree().process_frame
		screen._resize_board_for_viewport()
		TestHarness.check(_failures, screen.board_view.grid_size == 12, "%s: dense preview should render a 12x12 grid" % region.id)
		var last_center: Vector2 = Vector2.ONE * screen.board_view.cell_size * 11.5
		TestHarness.check(_failures, screen.board_view._cell_at(last_center) == Vector2i(11, 11), "%s: dense preview cell hit-testing should reach the last cell" % region.id)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("user://puzzle-%s-12x12.png" % region.id)
			if get_viewport().get_visible_rect().size.x < 900:
				TestHarness.check(_failures, screen.board_frame.get_global_rect().end.x <= screen.size.x, "%s: board frame should stay within the phone-width viewport" % region.id)
				TestHarness.check(_failures, screen.word_list.get_parent().get_parent().get_parent().get_parent().get_global_rect().end.x <= screen.size.x, "%s: word list should stay within the phone-width viewport" % region.id)
				await _test_touch_drag(screen)
	if shell != null:
		shell.queue_free()
	else:
		screen.queue_free()
	await get_tree().process_frame
	TestHarness.stop_music()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(TestHarness.report("puzzle-theme-contract", _failures, "passed (artwork tiers, phone caps, selection, layout)"))

func _test_touch_drag(screen: Control) -> void:
	var board: PuzzleBoardView = screen.board_view
	board.word_selected.disconnect(screen._on_word_selected)
	var selected: Array = []
	board.word_selected.connect(func(_word, path): selected.append(path))
	var scroll: ScrollContainer = screen.get_node("Margin/Scroll")
	var initial_scroll := scroll.scroll_vertical
	var start := board.global_position + Vector2.ONE * board.cell_size * 0.5
	var touch := InputEventScreenTouch.new()
	touch.index = 42
	touch.position = start
	touch.pressed = true
	get_viewport().push_input(touch)
	await get_tree().process_frame
	var drag := InputEventScreenDrag.new()
	drag.index = 42
	drag.position = start + Vector2(0, board.cell_size * 11)
	drag.relative = drag.position - start
	get_viewport().push_input(drag)
	await get_tree().process_frame
	touch.position = drag.position
	touch.pressed = false
	get_viewport().push_input(touch)
	await get_tree().process_frame
	TestHarness.check(_failures, selected.size() == 1 and selected[0].size() == 12, "touch drag should select exactly one full-length word")
	TestHarness.check(_failures, scroll.scroll_vertical == initial_scroll, "touch drag should not scroll the word list")
