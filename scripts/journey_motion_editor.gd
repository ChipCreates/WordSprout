@tool
extends Node2D

## Disable live_preview before scrubbing a track in the Animation panel.
@export var live_preview := true
@export_range(1, 26) var focus_slice := 1:
	set(value):
		focus_slice = value
		if is_inside_tree():
			$Camera2D.position.x = (focus_slice - 0.5) * JourneyPanorama.SIZE.x

func _ready() -> void:
	$Camera2D.position.x = (focus_slice - 0.5) * JourneyPanorama.SIZE.x
	if not Engine.is_editor_hint():
		for slice in $BackgroundAnimations.get_children():
			slice.visible = true
			for effect in slice.get_children():
				effect.set_source_texture(load(effect.source_art) as Texture2D)
				effect.get_node("AnimationPlayer").play(JourneyEditorPreviewHelper.CYCLE_ANIMATION_NAME)
		for plane in $ParallaxGraphics.get_children():
			if plane is Parallax2D:
				for sprite in plane.get_children():
					if sprite is JourneyParallaxSprite:
						sprite._preview_art()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_RIGHT:
			focus_slice = mini(26, focus_slice + 1)
		elif event.keycode == KEY_LEFT:
			focus_slice = maxi(1, focus_slice - 1)

func _process(delta: float) -> void:
	if Engine.is_editor_hint() and live_preview:
		_preview_players(self, delta)

func _preview_players(node: Node, delta: float) -> void:
	for child in node.get_children():
		if child is AnimationPlayer:
			JourneyEditorPreviewHelper.advance_cycle_preview(child, delta)
		else:
			_preview_players(child, delta)
