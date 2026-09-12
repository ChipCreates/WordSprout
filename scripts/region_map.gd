class_name RegionMap
extends Control

signal level_selected(level: int)

var _region: Dictionary = {}
var _highest_unlocked := 1
var _completed: Array = []
var _node_positions: Array[Vector2] = []
var _route_progress := 1.0
var _background_texture: Texture2D

func setup(region: Dictionary, highest_unlocked: int, completed: Array) -> void:
	_region = region
	var region_theme = RegionVisualManager.get_theme_for_region(str(region.get("id", "")))
	_background_texture = region_theme.map_background
	_highest_unlocked = highest_unlocked
	_completed = completed
	for child in get_children():
		child.queue_free()
	_node_positions.clear()
	_route_progress = 1.0 if bool(GameState.data.get("reduced_motion", false)) else 0.0
	var count: int = int(region["end"]) - int(region["start"]) + 1
	var frontier_level: int = clampi(_highest_unlocked, int(region["start"]), int(region["end"]))
	var columns := 5
	var rows := ceili(float(count) / columns)
	custom_minimum_size = Vector2(620, rows * 66 + 58)
	for index in range(count):
		var level := int(region["start"]) + index
		var row := index / columns
		var column := index % columns
		if row % 2 == 1:
			column = columns - 1 - column
		var position := Vector2(42 + column * 128, 26 + row * 66)
		_node_positions.append(position + Vector2(22, 22))
		var button := Button.new()
		button.position = position
		button.custom_minimum_size = Vector2(48, 48)
		button.size = Vector2(48, 48)
		button.text = "✓" if _completed.has(level) else str(level)
		button.disabled = level > _highest_unlocked
		button.tooltip_text = "Level %d%s" % [level, " · Current frontier" if level == frontier_level else ""]
		if level == frontier_level and not button.disabled:
			button.add_theme_color_override("font_color", Color("#f0e442") if bool(GameState.data.get("color_blind_safe", false)) else Color("#f4c95d"))
		if not button.disabled:
			button.pressed.connect(level_selected.emit.bind(level))
		add_child(button)
	if not bool(GameState.data.get("reduced_motion", false)):
		var route_tween := create_tween()
		route_tween.tween_property(self, "_route_progress", 1.0, 0.65)
		for index in range(get_child_count()):
			var node_button: Button = get_child(index)
			node_button.modulate = Color(1, 1, 1, 0)
			node_button.scale = Vector2(0.82, 0.82)
			var reveal := create_tween()
			reveal.tween_interval(0.12 + index * 0.025)
			reveal.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			reveal.tween_property(node_button, "modulate", Color.WHITE, 0.16)
			reveal.parallel().tween_property(node_button, "scale", Vector2.ONE, 0.22)
	queue_redraw()

func _draw() -> void:
	if _background_texture != null:
		draw_texture_rect(_background_texture, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.24))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.08, 0.06, 0.18), true)
	if _node_positions.size() > 1:
		var route_color := Color("#ffffff") if bool(GameState.data.get("high_contrast", false)) else Color("#79a968")
		var visible_points := PackedVector2Array()
		var segment_count := _node_positions.size() - 1
		var visible_segments := clampf(_route_progress * segment_count, 0.0, float(segment_count))
		var whole_segments := int(floor(visible_segments))
		for index in range(whole_segments + 1):
			visible_points.append(_node_positions[index])
		if whole_segments < segment_count:
			var remainder := visible_segments - whole_segments
			visible_points.append(_node_positions[whole_segments].lerp(_node_positions[whole_segments + 1], remainder))
		if visible_points.size() > 1:
			draw_polyline(visible_points, route_color, 4.0, true)
	for index in range(_node_positions.size()):
		var node_color := Color("#ffffff") if bool(GameState.data.get("high_contrast", false)) else Color("#d5ae55")
		if int(_region["start"]) + index > _highest_unlocked:
			node_color = Color("#65706a")
		draw_circle(_node_positions[index], 6.0, node_color)
