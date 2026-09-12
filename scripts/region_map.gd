class_name RegionMap
extends Control

signal level_selected(level: int)

var _region: Dictionary = {}
var _highest_unlocked := 1
var _completed: Array = []
var _node_positions: Array[Vector2] = []

func setup(region: Dictionary, highest_unlocked: int, completed: Array) -> void:
	_region = region
	_highest_unlocked = highest_unlocked
	_completed = completed
	for child in get_children():
		child.queue_free()
	_node_positions.clear()
	var count: int = int(region["end"]) - int(region["start"]) + 1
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
		button.custom_minimum_size = Vector2(44, 44)
		button.size = Vector2(44, 44)
		button.text = "✓" if _completed.has(level) else str(level)
		button.disabled = level > _highest_unlocked
		button.tooltip_text = "Level %d" % level
		if not button.disabled:
			button.pressed.connect(level_selected.emit.bind(level))
		add_child(button)
	queue_redraw()

func _draw() -> void:
	if _node_positions.size() > 1:
		var route_color := Color("#ffffff") if bool(GameState.data.get("high_contrast", false)) else Color("#79a968")
		draw_polyline(PackedVector2Array(_node_positions), route_color, 4.0, true)
	for index in range(_node_positions.size()):
		var node_color := Color("#ffffff") if bool(GameState.data.get("high_contrast", false)) else Color("#d5ae55")
		if int(_region["start"]) + index > _highest_unlocked:
			node_color = Color("#65706a")
		draw_circle(_node_positions[index], 6.0, node_color)
