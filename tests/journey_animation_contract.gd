extends Node

var _failures: Array[String] = []

func _ready() -> void:
	var levels = load("res://scenes/levels_view.tscn").instantiate()
	add_child(levels)
	await get_tree().process_frame
	levels.camera.position_smoothing_enabled = false
	for tween in get_tree().get_processed_tweens():
		tween.kill()
	var manager: JourneyBackgroundMotion = levels._background_motion
	var kinds := [0, 0, 0]
	for slice in manager.get_children():
		for effect in slice.get_children():
			kinds[effect.effect_kind] += 1
			var player := effect.get_node("AnimationPlayer") as AnimationPlayer
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			player.play("cycle")
			player.seek(player.get_animation("cycle").length * 0.25, true)
			_check(is_equal_approx(effect.phase, 0.25), "native tracks must drive each painted effect's phase")
			var material := effect.get_node("Surface").material as ShaderMaterial
			_check(is_equal_approx(float(material.get_shader_parameter("phase")), 0.25), "scrubbing must update the effect material immediately")
	_check(kinds == [129, 54, 27], "authored motion must cover all traced waterfall, vine and cloud regions")
	levels.camera.position = Vector2(JourneyPanorama.SIZE.x * 0.5, 384)
	levels._refresh_backgrounds()
	manager.update_view(levels._region_backgrounds, false, true)
	var first := manager.get_node("Slice01/Waterfall01") as JourneyPaintedMotion
	_check(first.visible and first.get_node("Surface").texture == levels._region_backgrounds[0].texture, "waterfall overlays must register to the active panorama texture")
	manager.update_view(levels._region_backgrounds, true, true)
	_check(not manager.get_node("Slice01").visible and not first.get_node("AnimationPlayer").is_playing(), "reduced motion must hide overlays and pause their clocks")
	manager.update_view(levels._region_backgrounds, false, false)
	_check(first.get_node("Surface").texture == null, "disabled effects must release animated artwork references")
	manager.update_view(levels._region_backgrounds, false, true)
	var rig_count := 0
	for sprite in levels._depth_layers.sprites:
		var rig := sprite.get_node_or_null("MotionControls") as JourneySpriteMotion
		if rig:
			rig_count += 1
			var player := rig.get_node("AnimationPlayer") as AnimationPlayer
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			player.play("cycle")
			player.seek(player.get_animation("cycle").length * 0.25, true)
			_check(is_equal_approx(rig.phase, 0.25), "every parallax rig must respond to native timeline scrubbing")
			_check(is_equal_approx(float(sprite.material.get_shader_parameter("animation_phase")), TAU * 0.25), "parallax shader clocks must come from the node tracks")
	_check(rig_count > 100, "the saved parallax composition must contain its native motion rigs")
	levels._depth_layers.update_view(Vector2(609, 384), Vector2(1200, 768), 1.0, true, true, 0.1)
	for sprite in levels._depth_layers.sprites:
		var rig := sprite.get_node_or_null("MotionControls") as JourneySpriteMotion
		if rig:
			_check(not rig.get_node("AnimationPlayer").is_playing(), "reduced motion must pause parallax players")
	var original_frontier: int = GameState.data.highest_unlocked_level
	GameState.data.highest_unlocked_level = 131
	levels._rebuild()
	GameState.data.highest_unlocked_level = original_frontier
	manager = levels._background_motion
	_check(manager.get_child_count() == 52, "background animation nodes must extend into later panorama loops")
	var material_a := manager.get_node("Slice01/Waterfall01/Surface").material as ShaderMaterial
	var material_b := manager.get_node("Slice27/Waterfall01/Surface").material as ShaderMaterial
	_check(material_a != material_b, "later-loop effects must have independent editable material state")
	AudioManager._music_player.stop()
	levels.queue_free()
	await get_tree().process_frame
	for failure in _failures:
		push_error(failure)
	print("journey-animation-contract: ", "passed" if _failures.is_empty() else "failed")
	get_tree().quit(0 if _failures.is_empty() else 1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
