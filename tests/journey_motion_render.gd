extends Node

const OUTPUT := "C:/Users/chips/Panorma Slices/Parallax Upgrade/MotionNodes/"
var _failures: Array[String] = []

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	await _audit_waterfalls()
	await _capture_motion()
	AudioManager._music_player.stop()
	await get_tree().process_frame
	for failure in _failures:
		push_error(failure)
	print("journey-motion-render: ", "passed" if _failures.is_empty() else "failed")
	get_tree().quit(0 if _failures.is_empty() else 1)

func _audit_waterfalls() -> void:
	var authored: Node2D = load("res://scenes/journey_motion/background_animations.tscn").instantiate()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1218, 768)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var artwork := Sprite2D.new()
	artwork.centered = false
	viewport.add_child(artwork)
	var audit := []
	for slice in authored.get_children():
		for effect in slice.get_children():
			if effect.effect_kind != 0:
				continue
			var label: String = str(slice.name) + "/" + str(effect.name)
			_clear_owners(effect)
			effect.owner = null
			slice.remove_child(effect)
			viewport.add_child(effect)
			var texture := load(effect.source_art) as Texture2D
			artwork.texture = texture
			artwork.scale = JourneyPanorama.SIZE / Vector2(texture.get_size())
			effect.set_source_texture(texture)
			var player := effect.get_node("AnimationPlayer") as AnimationPlayer
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			player.play("cycle")
			var length := player.get_animation("cycle").length
			player.seek(length * 0.13, true)
			var first := await _image(viewport)
			player.seek(length * 0.63, true)
			var second := await _image(viewport)
			var points: PackedVector2Array = effect.get_node("Surface").polygon
			var bounds := Rect2(points[0], Vector2.ZERO)
			for point in points:
				bounds = bounds.expand(point)
			var changed := 0
			for y in range(maxi(0, int(bounds.position.y)), mini(768, int(bounds.end.y)), 2):
				for x in range(maxi(0, int(bounds.position.x)), mini(1218, int(bounds.end.x)), 2):
					var a := first.get_pixel(x, y)
					var b := second.get_pixel(x, y)
					if absf(a.r-b.r) + absf(a.g-b.g) + absf(a.b-b.b) > 0.012:
						changed += 1
			audit.append({"node": label, "changed_samples": changed})
			if changed < 2:
				_failures.append(label + " did not visibly animate")
			effect.queue_free()
			await get_tree().process_frame
	var audit_file := FileAccess.open(OUTPUT + "waterfall-audit.json", FileAccess.WRITE)
	audit_file.store_string(JSON.stringify(audit, "\t"))
	audit_file.close()
	print("waterfall-render-audit: ", audit.size(), " individual drops checked")
	authored.free()
	viewport.queue_free()
	await get_tree().process_frame

func _clear_owners(node: Node) -> void:
	for child in node.get_children():
		child.owner = null
		_clear_owners(child)

func _capture_motion() -> void:
	var levels = load("res://scenes/levels_view.tscn").instantiate()
	add_child(levels)
	await get_tree().process_frame
	await get_tree().process_frame
	levels.camera.position_smoothing_enabled = false
	for tween in get_tree().get_processed_tweens():
		tween.kill()
	levels.set_process(false)
	levels.atmosphere_layer.visible = false
	var players: Array[AnimationPlayer] = []
	_collect_players(levels, players)
	for player in players:
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for panel in [2, 6, 12, 18, 21]:
		levels.camera.position = Vector2((panel + 0.5) * JourneyPanorama.SIZE.x, 384)
		levels._clamp_camera()
		levels._refresh_backgrounds()
		levels._background_motion.update_view(levels._region_backgrounds, false, true)
		levels._depth_layers.update_view(levels.camera.position, Vector2(1200, 768), 1.0, false, true, 0.0)
		for frame in range(36):
			for player in players:
				if player.has_animation("cycle"):
					player.play("cycle")
					player.seek(fposmod(frame * 0.18, player.get_animation("cycle").length), true)
			var capture := await _image(levels.world_viewport)
			capture.save_png(OUTPUT + "Slice-%02d-%02d.png" % [panel + 1, frame])
	levels.queue_free()
	await get_tree().process_frame

func _collect_players(node: Node, players: Array[AnimationPlayer]) -> void:
	for child in node.get_children():
		if child is AnimationPlayer:
			players.append(child as AnimationPlayer)
		else:
			_collect_players(child, players)

func _image(viewport: SubViewport) -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()
