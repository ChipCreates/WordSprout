@tool
extends Node2D

@export var live_preview := true

func _ready() -> void:
	if not Engine.is_editor_hint():
		return
	var reference := Node2D.new()
	reference.name = "EditorReferencePanorama"
	add_child(reference)
	move_child(reference, 0)
	for panel in range(26):
		var art := Sprite2D.new()
		art.centered = false
		art.position.x = panel * JourneyPanorama.SIZE.x
		art.texture = load(JourneyPanorama.art_path(panel)) as Texture2D
		art.scale = JourneyPanorama.SIZE / Vector2(art.texture.get_size())
		reference.add_child(art)

func _process(delta: float) -> void:
	if Engine.is_editor_hint() and live_preview:
		for plane in get_children():
			if plane is Parallax2D:
				for sprite in plane.get_children():
					var player := sprite.get_node_or_null("MotionControls/AnimationPlayer") as AnimationPlayer
					if player:
						if not player.is_playing():
							player.play("cycle")
						player.advance(delta)
