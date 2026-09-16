@tool
extends Node2D

@export var show_stones := true
@export var show_route := true

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()

func _draw() -> void:
	var paths_root := get_parent().get_node_or_null("Paths")
	if paths_root == null:
		return
	var paths := paths_root.get_children()
	if paths.size() != 11 and paths.size() != 15 and paths.size() != 26:
		return
	if show_route:
		for path in paths:
			var points := PackedVector2Array()
			for point in path.curve.get_baked_points():
				points.append(path.position + point)
			draw_polyline(points, Color(0.95, 0.87, 0.45, 0.85), 5.0, true)
	if show_stones:
		var font := ThemeDB.fallback_font
		var levels := JourneyPanorama.sample_levels(paths, 130) if paths.size() == 26 else JourneyPathLayout.sample_levels(paths)
		for level in levels:
			var point: Vector2 = levels[level]
			draw_circle(point, 34.0, Color(0.06, 0.13, 0.09, 0.85))
			draw_arc(point, 34.0, 0, TAU, 48, Color(1, 0.92, 0.6), 2.0, true)
			var text := str(level)
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
			draw_string(font, point + Vector2(-width * 0.5, 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color.WHITE)
