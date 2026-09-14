extends SceneTree

## One-time migration of the existing parallax composition into editable nodes.
func _initialize() -> void:
	var scene := JourneyParallax.new()
	scene.name = "JourneyParallaxArt"
	scene.build(26, false)
	for sprite in scene.sprites:
		var art: String = sprite.get_meta("art")
		sprite.texture = load(art) as Texture2D
		var target: Vector2 = sprite.get_meta("target")
		sprite.display_size = target
		sprite.scale = Vector2.ONE * minf(target.x / sprite.texture.get_width(), target.y / sprite.texture.get_height())
		if sprite.get_meta("rooted"):
			var bottom: float = scene._painted_bottoms.get(art.trim_prefix(scene.ROOT), 1.0)
			sprite.position.y = 768.0 + maxf(28.0, float(sprite.get_meta("anchor_y")) - 768.0) + sprite.texture.get_height() * sprite.scale.y * (0.5 - bottom)
		elif sprite.get_meta("overhead"):
			sprite.position.y = float(sprite.get_meta("anchor_y")) + sprite.texture.get_height() * sprite.scale.y * 0.5
		if sprite.has_meta("hanging"):
			sprite.offset.y = sprite.texture.get_height() * 0.5
			var cord := sprite.get_node("SuspensionCord") as Line2D
			cord.points = PackedVector2Array([Vector2.ZERO, Vector2(0, -sprite.texture.get_height() * 2.5)])
			cord.width = 1.2 / sprite.scale.x
		(sprite.material as ShaderMaterial).set_shader_parameter("motion_strength", 1.0)
		# Editor-only preview script restores this; runtime retains texture streaming.
		sprite.texture = null
	for light in scene.lights:
		if light.has_meta("lantern_sprite"):
			light.set_meta("lantern_path", str(light.get_meta("lantern_sprite").name))
			light.remove_meta("lantern_sprite")
	var authored := Node2D.new()
	authored.name = "JourneyParallaxArt"
	authored.set_script(load("res://scripts/journey_parallax_editor.gd"))
	for child in scene.get_children():
		scene.remove_child(child)
		authored.add_child(child)
	_set_owner(authored, authored)
	var packed := PackedScene.new()
	var result := packed.pack(authored)
	if result == OK:
		result = ResourceSaver.save(packed, "res://scenes/journey_motion/parallax_art.tscn")
	print("saved-parallax-motion: ", result)
	authored.free()
	scene.free()
	call_deferred("quit", result)

func _set_owner(node: Node, scene: Node) -> void:
	for child in node.get_children():
		# Flatten rig instances into native nodes before packing; otherwise child
		# AnimationPlayers would be serialized a second time as new overrides.
		child.scene_file_path = ""
		child.owner = scene
		_set_owner(child, scene)
