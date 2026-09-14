extends Node

func _ready() -> void:
	var levels = load("res://scenes/levels_view.tscn").instantiate()
	add_child(levels)
	await get_tree().process_frame
	await get_tree().process_frame
	levels.camera.position_smoothing_enabled = false
	levels.camera.reset_smoothing()
	# Disable the initial arrival tween before positioning the inspection camera.
	for tween in get_tree().get_processed_tweens():
		tween.kill()
	for panel in range(26):
		levels.camera.position = Vector2((panel + 0.5) * JourneyPanorama.SIZE.x, 384)
		levels._clamp_camera()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var screenshot: Image = levels.world_viewport.get_texture().get_image()
		var output := "C:/Users/chips/Panorma Slices/Game Integration/In-game-%02d.png" % (panel + 1)
		if screenshot.save_png(output) != OK:
			push_error("Could not save panorama inspection")
			get_tree().quit(1)
			return
	print("panorama-render: passed")
	AudioManager._music_player.stop()
	await get_tree().process_frame
	get_tree().quit(0)
