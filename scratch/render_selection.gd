extends Node

func _ready() -> void:
	get_window().size = Vector2i(1400, 900)
	GameState.data = GameState.default_data()
	GameState.data["highest_unlocked_level"] = 25
	GameState.data["onboarding_seen"] = {"version": 1, "dismissed": {"play-basics": true, "seeds": true, "bonus": true, "garden": true, "store": true}}
	var shell = load("res://scenes/main_shell.tscn").instantiate()
	add_child(shell)
	var view = shell.tab_instances["play"]
	view.load_level(25)
	for frame in range(15):
		await get_tree().process_frame
	view._resize_board_for_viewport()
	for frame in range(15):
		await get_tree().process_frame
	
	var board = view.board_view
	print("Board grid size: ", board.grid_size, " cell size: ", board.cell_size)
	print("Puzzle placements: ", view.puzzle.get("placements", {}).keys())
	print("Puzzle target_words: ", view.puzzle.get("target_words", []))
	print("Puzzle bonus_words: ", view.puzzle.get("bonus_words", []))
	
	# Find a bonus word
	var bonus_word := ""
	var bonus_path: Array = []
	for candidate in view.puzzle.get("placements", {}).keys():
		if not view.puzzle["target_words"].has(candidate):
			bonus_word = candidate
			bonus_path = view._path_for_word(candidate)
			break
	print("Found bonus word candidate: ", bonus_word, " path: ", bonus_path)
	
	# Select the bonus word METRO
	var path = bonus_path
	print("Selecting word: ", bonus_word, " path: ", path)
	
	# Simulate drag selection across the bonus word
	var start_pos = board._cell_center(path.front())
	var end_pos = board._cell_center(path.back())
	board._begin_pointer(0, start_pos)
	board._update_pointer(end_pos)
	
	for frame in range(15):
		await get_tree().process_frame
	
	var halo: Panel = board.path_overlay.get_node("PreviewHalo")
	var tile0: BoardTile = board._tiles[path.front()]
	print("board pos: ", board.global_position)
	print("tile0 pos: ", tile0.global_position, " size: ", tile0.size, " visual_root scale: ", tile0.visual_root.scale, " selection_kind: ", tile0._selection_kind)
	print("halo pos: ", halo.global_position, " size: ", halo.size, " visible: ", halo.visible, " z_index: ", halo.z_index)
	var halo_style = halo.get_theme_stylebox("panel") as StyleBoxFlat
	if halo_style:
		print("halo border_color: ", halo_style.border_color)
	
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	img.save_png("res://scratch/active_bonus_selection.png")
	print("Saved scratch/active_bonus_selection.png")
	
	# Now finish selection
	board._end_pointer(0)
	for frame in range(25):
		await get_tree().process_frame
	
	await RenderingServer.frame_post_draw
	var img2 = get_viewport().get_texture().get_image()
	img2.save_png("res://scratch/found_bonus_word.png")
	print("Saved scratch/found_bonus_word.png")
	
	get_tree().quit(0)
