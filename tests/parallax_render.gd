extends Node

func _ready() -> void:
	var levels = load("res://scenes/levels_view.tscn").instantiate()
	add_child(levels)
	await get_tree().process_frame
	await get_tree().process_frame
	levels.camera.position_smoothing_enabled = false
	for tween in get_tree().get_processed_tweens():
		tween.kill()
	var overhead_only := OS.get_cmdline_user_args().has("--overhead-only")
	var alpine_only := OS.get_cmdline_user_args().has("--alpine-only")
	for panel in ([12] if alpine_only else ([7, 23] if overhead_only else range(26))):
		await _capture(levels, (panel + 0.5) * JourneyPanorama.SIZE.x, "Scene-%02d.png" % (panel + 1))
	for panel in ([12] if alpine_only else ([7] if overhead_only else [4, 7, 11, 21])):
		for frame in range(28):
			var x: float = (panel + 0.5) * JourneyPanorama.SIZE.x + (float(frame) / 27.0 - 0.5) * 500.0
			await _capture(levels, x, "Working/Motion-%02d-%02d.png" % [panel + 1, frame])
	levels._depth_layers._star_clock = 0.0
	var star_x := JourneyPanorama.SIZE.x * 8.5
	levels.camera.position = Vector2(star_x, 384)
	levels._depth_layers.update_view(Vector2(star_x, 384), Vector2(1200, 768), 1.0, false, true, 0.35)
	await _capture(levels, star_x, "Shooting-star.png")
	AudioManager._music_player.stop()
	await get_tree().process_frame
	print("parallax-render: passed")
	get_tree().quit(0)

func _capture(levels: Control, x: float, filename: String) -> void:
	levels.camera.position = Vector2(x, 384)
	levels._clamp_camera()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = levels.world_viewport.get_texture().get_image()
	var result := image.save_png("C:/Users/chips/Panorma Slices/Parallax Upgrade/" + filename)
	if result != OK:
		push_error("Unable to save parallax preview")
		get_tree().quit(1)
