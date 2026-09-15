class_name PuzzleBoardView
extends Control

## Scene-backed word-search board. It preserves the old adapter API while
## making each cell an addressable Tile scene with its own feedback hooks.

signal word_selected(word: String, path: Array)

const CELL_SIZE := 48.0
var cell_size := CELL_SIZE

var grid: Array = []
var grid_size := 0
var found_paths: Array = []
var selecting := false
var start_cell := Vector2i.ZERO
var current_path: Array = []
var _pointer_id := -1
var _tiles: Dictionary = {}
var _visual_set: TileVisualSet = preload("res://resources/visuals/default_tile_visual_set.tres")
var _tile_scene: PackedScene = preload("res://scenes/board_tile.tscn")
var path_overlay: Control
var selection_readout: Label
var _hover_cell := Vector2i(-1, -1)
var _hint_generation := 0

@onready var tile_grid: GridContainer = $TileGrid

func _ready() -> void:
	mouse_exited.connect(_clear_hover)
	_build_selection_readout()

func _build_selection_readout() -> void:
	selection_readout = Label.new()
	selection_readout.name = "SelectionReadout"
	selection_readout.visible = false
	selection_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selection_readout.z_index = 30
	selection_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	selection_readout.add_theme_font_override("font", AppFonts.headline(800))
	selection_readout.add_theme_font_size_override("font_size", 20)
	selection_readout.add_theme_color_override("font_color", Color("f7ffe9"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.075, 0.055, 0.96)
	style.border_color = Color("b8f28f")
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	selection_readout.add_theme_stylebox_override("normal", style)
	add_child(selection_readout)

func setup(new_grid: Array, next_visual_set: TileVisualSet = null) -> void:
	grid = new_grid
	if next_visual_set != null:
		_visual_set = next_visual_set
	grid_size = grid.size()
	found_paths = []
	current_path = []
	selecting = false
	_pointer_id = -1
	_hover_cell = Vector2i(-1, -1)
	_tiles.clear()
	for child in tile_grid.get_children():
		tile_grid.remove_child(child)
		child.queue_free()
	if path_overlay == null:
		path_overlay = Control.new()
		path_overlay.set_script(preload("res://scripts/word_path_overlay.gd"))
		path_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(path_overlay)
	path_overlay.set("paths", found_paths)
	path_overlay.call("clear_preview")
	path_overlay.call("clear_hint")
	path_overlay.queue_redraw()
	tile_grid.columns = grid_size
	# Keep visual spacing inside each cell so hit testing stays on the 48px grid.
	tile_grid.add_theme_constant_override("h_separation", 0)
	tile_grid.add_theme_constant_override("v_separation", 0)
	custom_minimum_size = Vector2(grid_size * CELL_SIZE, grid_size * CELL_SIZE)
	tile_grid.custom_minimum_size = custom_minimum_size
	for row in range(grid_size):
		for col in range(grid_size):
			if str(grid[row][col]).is_empty():
				var spacer := Control.new()
				spacer.custom_minimum_size = Vector2.ONE * CELL_SIZE
				spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
				tile_grid.add_child(spacer)
				continue
			var tile: BoardTile = _tile_scene.instantiate()
			tile_grid.add_child(tile)
			tile.configure(str(grid[row][col]), Vector2i(col, row), _visual_set, grid_size)
			_tiles[Vector2i(col, row)] = tile

func add_found_path(word: String, path: Array, color: Color, found_kind: String = "target") -> void:
	for existing in found_paths:
		if existing["word"] == word:
			return
	found_paths.append({"word": word, "cells": path.duplicate(), "color": color})
	path_overlay.queue_redraw()
	for index in range(path.size()):
		var tile: BoardTile = _tiles.get(path[index])
		if tile == null:
			continue
		var delay := _visual_set.found_stagger_seconds * index
		if delay > 0.0:
			get_tree().create_timer(delay).timeout.connect(tile.set_found.bind(color, word, found_kind), CONNECT_ONE_SHOT)
		else:
			tile.set_found(color, word, found_kind)
	if not path.is_empty():
		var final_tile: BoardTile = _tiles.get(path.back())
		if final_tile != null:
			var final_delay: float = _visual_set.found_stagger_seconds * max(0, path.size() - 1)
			if final_delay > 0.0:
				get_tree().create_timer(final_delay).timeout.connect(final_tile.play_found_final, CONNECT_ONE_SHOT)
			else:
				final_tile.play_found_final()

func show_hint(path: Array) -> void:
	_hint_generation += 1
	var generation := _hint_generation
	path_overlay.call("set_hint", path, Color("ffd75e"))
	for cell in path:
		var tile: BoardTile = _tiles.get(cell)
		if tile != null:
			tile.show_powerup(Color("ffd75e"), "hint")
	get_tree().create_timer(3.2).timeout.connect(func():
		if generation != _hint_generation:
			return
		path_overlay.call("clear_hint")
		clear_powerup_cells(path)
	, CONNECT_ONE_SHOT)

func show_powerup_cells(cells: Array, color: Color, animation: String = "hint") -> void:
	for cell in cells:
		var tile: BoardTile = _tiles.get(cell)
		if tile != null:
			tile.show_powerup(color, animation)

func clear_powerup_cells(cells: Array) -> void:
	for cell in cells:
		var tile: BoardTile = _tiles.get(cell)
		if tile != null:
			tile.clear_powerup()

## Rotates the board 180 degrees. Every placed word remains valid, while the
## player receives a genuine board reorientation and found paths are retained.
## Returns transformed found paths for PuzzleView state synchronization.
func rotate_board() -> Dictionary:
	var old_grid := grid.duplicate(true)
	var old_found := found_paths.duplicate(true)
	var next_grid: Array = []
	for row in range(grid_size):
		var next_row: Array = []
		for col in range(grid_size):
			next_row.append(old_grid[grid_size - 1 - row][grid_size - 1 - col])
		next_grid.append(next_row)
	var transformed_found: Array = []
	for entry in old_found:
		var path: Array = []
		for cell in entry["cells"]:
			path.append(Vector2i(grid_size - 1 - cell.x, grid_size - 1 - cell.y))
		transformed_found.append({"word": entry["word"], "cells": path, "color": entry["color"]})
	setup(next_grid, _visual_set)
	for entry in transformed_found:
		add_found_path(entry["word"], entry["cells"], entry["color"])
	return {"grid": next_grid, "found_paths": transformed_found}

func _cell_at(local_pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(local_pos.x / cell_size)), int(floor(local_pos.y / cell_size)))

func resize_board(side: float, pixel_scale: float = 1.0) -> void:
	if grid_size == 0:
		return
	cell_size = floorf(side / grid_size)
	custom_minimum_size = Vector2.ONE * cell_size * grid_size
	tile_grid.custom_minimum_size = custom_minimum_size
	tile_grid.size = custom_minimum_size
	for tile: BoardTile in _tiles.values():
		tile.resize_cell(cell_size, pixel_scale, grid_size)
	for child in tile_grid.get_children():
		if not child is BoardTile:
			child.custom_minimum_size = Vector2.ONE * cell_size
	path_overlay.size = custom_minimum_size
	path_overlay.set("cell_size", cell_size)
	path_overlay.queue_redraw()
	_position_selection_readout()

func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < grid_size and cell.y >= 0 and cell.y < grid_size and _tiles.has(cell)

func _line_path(start: Vector2i, end: Vector2i) -> Array:
	var dr := end.y - start.y
	var dc := end.x - start.x
	if dr == 0 and dc == 0:
		return [start]
	var is_line: bool = dr == 0 or dc == 0 or abs(dr) == abs(dc)
	if not is_line:
		return current_path
	var steps: int = max(abs(dr), abs(dc))
	var step := Vector2i(sign(dc), sign(dr))
	var path := []
	for i in range(steps + 1):
		var cell := start + step * i
		if not _in_bounds(cell):
			return current_path
		path.append(cell)
	return path

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_pointer(0, event.position)
		else:
			_end_pointer(0)
	elif event is InputEventMouseMotion and selecting and _pointer_id == 0:
		_update_pointer(event.position)
	elif event is InputEventMouseMotion:
		_update_hover(event.position)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_begin_pointer(event.index, event.position)
		elif selecting and _pointer_id == event.index:
			_end_pointer(event.index)
	elif event is InputEventScreenDrag and selecting and _pointer_id == event.index:
		_update_pointer(event.position)
	# Touch drags over the grid belong to word selection; scroll the cards outside it.
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		accept_event()

func _begin_pointer(pointer_id: int, pointer_position: Vector2) -> void:
	if selecting:
		return
	var cell := _cell_at(pointer_position)
	if not _in_bounds(cell):
		return
	selecting = true
	_pointer_id = pointer_id
	start_cell = cell
	current_path = [cell]
	_update_tile_selection()
	_update_selection_feedback()

func _update_pointer(pointer_position: Vector2) -> void:
	if not selecting:
		return
	var cell := _cell_at(pointer_position)
	if _in_bounds(cell):
		current_path = _line_path(start_cell, cell)
		_update_tile_selection()
		_update_selection_feedback()

func _end_pointer(pointer_id: int) -> void:
	if not selecting or _pointer_id != pointer_id:
		return
	selecting = false
	_pointer_id = -1
	if not current_path.is_empty():
		word_selected.emit(_path_word(current_path), current_path.duplicate())
	current_path = []
	_update_tile_selection()
	_update_selection_feedback()

func _update_tile_selection() -> void:
	for cell in _tiles:
		var tile: BoardTile = _tiles[cell]
		tile.set_selected(selecting and current_path.has(cell))

func _path_word(path: Array) -> String:
	var result := ""
	for cell in path:
		result += str(grid[cell.y][cell.x])
	return result

func reject_path(path: Array, is_duplicate: bool = false) -> void:
	for index in range(path.size()):
		var tile: BoardTile = _tiles.get(path[index])
		if tile == null:
			continue
		var delay := minf(0.18, float(index) * 0.025)
		var direction := -1.0 if index % 2 == 0 else 1.0
		var callback := tile.play_duplicate if is_duplicate else tile.play_invalid.bind(direction)
		if delay > 0.0:
			get_tree().create_timer(delay).timeout.connect(callback, CONNECT_ONE_SHOT)
		else:
			callback.call()

func _update_hover(pointer_position: Vector2) -> void:
	var next_cell := _cell_at(pointer_position)
	if not _in_bounds(next_cell):
		next_cell = Vector2i(-1, -1)
	if next_cell == _hover_cell:
		return
	var previous: BoardTile = _tiles.get(_hover_cell)
	if previous != null:
		previous.set_hovered(false)
	_hover_cell = next_cell
	var next: BoardTile = _tiles.get(_hover_cell)
	if next != null:
		next.set_hovered(true)

func _clear_hover() -> void:
	var tile: BoardTile = _tiles.get(_hover_cell)
	if tile != null:
		tile.set_hovered(false)
	_hover_cell = Vector2i(-1, -1)

func _update_selection_feedback() -> void:
	var word := _path_word(current_path)
	path_overlay.call("set_preview", current_path, _visual_set.found_color.lightened(0.28))
	selection_readout.visible = selecting and not word.is_empty()
	selection_readout.text = "%s   ·   %d" % [word, word.length()]
	selection_readout.tooltip_text = "Current selection: %s, %d letters." % [word, word.length()]
	if selection_readout.visible and not bool(GameState.data.get("reduced_motion", false)):
		selection_readout.scale = Vector2(0.96, 0.96)
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(selection_readout, "scale", Vector2.ONE, 0.1)
	_position_selection_readout()

func _position_selection_readout() -> void:
	if selection_readout == null:
		return
	selection_readout.reset_size()
	selection_readout.position = Vector2((custom_minimum_size.x - selection_readout.size.x) * 0.5, -selection_readout.size.y - 8.0)
	selection_readout.pivot_offset = selection_readout.size * 0.5
