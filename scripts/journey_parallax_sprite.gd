@tool
class_name JourneyParallaxSprite
extends Sprite2D

## Authored parallax sprite. Artwork streams at runtime; editor shows the 1x art.
@export_file("*.png") var source_art := "":
	set(value):
		source_art = value
		if Engine.is_editor_hint() and is_inside_tree():
			_preview_art()
@export var display_size := Vector2(500, 350):
	set(value):
		display_size = value
		if Engine.is_editor_hint() and texture:
			scale = Vector2.ONE * minf(display_size.x / texture.get_width(), display_size.y / texture.get_height())
@export_range(0.0, 1.0) var base_opacity := 1.0

func _ready() -> void:
	if Engine.is_editor_hint():
		_preview_art()

func _preview_art() -> void:
	texture = load(source_art) as Texture2D if not source_art.is_empty() else null
	if texture:
		scale = Vector2.ONE * minf(display_size.x / texture.get_width(), display_size.y / texture.get_height())
