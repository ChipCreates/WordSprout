extends Node

var _failures: Array[String] = []

func _ready() -> void:
	GameState.data = GameState.default_data()
	GameState.data["highest_unlocked_level"] = 10
	var shell = load("res://scenes/main_shell.tscn").instantiate()
	add_child(shell)
	var view = shell.tab_instances["play"]
	view.load_level(10)
	for frame in range(8):
		await get_tree().process_frame
	view._resize_board_for_viewport()
	for frame in range(4):
		await get_tree().process_frame
	TestHarness.check(_failures, view.status_label.size.x > 200, "status text must have a real wrapping width")
	TestHarness.check(_failures, view.summary_card.size.y < 420, "summary must not expand into a giant column")
	TestHarness.check(_failures, view.board_view.cell_size >= 30, "tiles must remain readable")
	if get_viewport().size.x >= 1100:
		TestHarness.check(_failures, shell.header.get_parent() == shell and shell.nav_bar.get_parent() == shell.desktop_nav, "desktop navigation must be in the full-width header")
		TestHarness.check(_failures, shell.header.size.y <= 120, "logo and navigation must preserve enlarged header height")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/play-panel-preview-%d.png" % get_viewport().size.x)
	if OS.get_cmdline_user_args().has("--resize-check"):
		for width in [780, 1912]:
			get_window().size = Vector2i(width, 1128)
			for frame in range(12):
				await get_tree().process_frame
			TestHarness.check(_failures, shell.nav_bar.get_parent() == (shell.desktop_nav if width >= 1100 else shell.nav_surface), "resizing must preserve navigation")
			TestHarness.check(_failures, view.summary_card.size.y < 420, "resizing must preserve summary layout")
	TestHarness.stop_music()
	get_tree().quit(TestHarness.report("play-panel-render", _failures))
