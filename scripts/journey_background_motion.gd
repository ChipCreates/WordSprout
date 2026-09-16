@tool
class_name JourneyBackgroundMotion
extends Node2D

@export var live_preview := true

var _slices: Array[Node2D] = []
var _active := {}

func _ready() -> void:
	if Engine.is_editor_hint():
		for slice in get_children():
			var art := Sprite2D.new()
			art.name = "EditorReferenceArtwork"
			art.centered = false
			art.texture = load(JourneyPanorama.art_path(int(slice.name.trim_prefix("Slice")) - 1)) as Texture2D
			art.scale = JourneyPanorama.SIZE / Vector2(art.texture.get_size())
			slice.add_child(art)
			slice.move_child(art, 0)
		return
	for child in get_children():
		child.visible = false
		_slices.append(child as Node2D)
		var region: int = JourneyPanorama.REGION_INDEX[posmod(int(child.name.trim_prefix("Slice")) - 1, JourneyPanorama.PANEL_COUNT)]
		var tint: Color = JourneyPanorama.REGION_WATER_TINTS[region]
		for effect in child.get_children():
			var player := effect.get_node("AnimationPlayer") as AnimationPlayer
			if player == null:
				push_warning("JourneyBackgroundMotion: missing AnimationPlayer on %s" % effect.name)
				continue
			player.pause()
			if effect is JourneyPaintedMotion and effect.effect_kind == 0:
				effect.water_tint = tint

func _process(delta: float) -> void:
	if Engine.is_editor_hint() and live_preview:
		for slice in get_children():
			for effect in slice.get_children():
				if effect is JourneyPaintedMotion:
					var player := effect.get_node("AnimationPlayer") as AnimationPlayer
					JourneyEditorPreviewHelper.advance_cycle_preview(player, delta)

func update_view(backgrounds: Array[Sprite2D], reduced: bool, effects_enabled: bool) -> void:
	for index in range(_slices.size()):
		var texture := backgrounds[index].texture
		var active := texture != null and not reduced and effects_enabled
		var slice := _slices[index]
		slice.visible = active
		if _active.get(index, null) == active and slice.get_meta("texture_path", "") == (texture.resource_path if texture else ""):
			continue
		_active[index] = active
		slice.set_meta("texture_path", texture.resource_path if texture else "")
		for effect in slice.get_children():
			var motion := effect as JourneyPaintedMotion
			motion.set_source_texture(texture if active else null)
			var player := motion.get_node("AnimationPlayer") as AnimationPlayer
			if player == null:
				push_warning("JourneyBackgroundMotion: missing AnimationPlayer on %s" % motion.name)
				continue
			if active:
				player.play(JourneyEditorPreviewHelper.CYCLE_ANIMATION_NAME)
			else:
				player.pause()

func append_loops(loops: int) -> void:
	# Called before entering the tree. Duplicate authored nodes for later journeys.
	var originals := get_children()
	for loop in range(1, loops):
		for original in originals:
			var slice := original.duplicate() as Node2D
			for effect in slice.get_children():
				var surface := effect.get_node("Surface") as Polygon2D
				surface.material = surface.material.duplicate(true)
			slice.name = "Slice%02d" % (int(original.name.trim_prefix("Slice")) + loop * 26)
			slice.position.x += loop * 26 * JourneyPanorama.SIZE.x
			add_child(slice)
