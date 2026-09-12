class_name PuzzleBoardView
extends Control

## Renders a word-search grid and handles click-drag selection along the 8
## legal straight-line directions (horizontal, vertical, diagonal). Emits
## word_selected with the dragged letters and the cell path so the owning
## screen can classify it via WordSelection.

signal word_selected(word: String, path: Array)

const CELL_SIZE := 48.0
const FONT_SIZE := 22

var grid: Array = []
var grid_size: int = 0
var found_paths: Array = []
var selecting := false
var start_cell: Vector2i
var current_path: Array = []

func setup(new_grid: Array) -> void:
	grid = new_grid
	grid_size = grid.size()
	found_paths = []
	current_path = []
	selecting = false
	custom_minimum_size = Vector2(grid_size * CELL_SIZE, grid_size * CELL_SIZE)
	queue_redraw()

func add_found_path(word: String, path: Array, color: Color) -> void:
	found_paths.append({ "word": word, "cells": path, "color": color })
	queue_redraw()

func _cell_at(local_pos: Vector2) -> Vector2i:
	var col := int(floor(local_pos.x / CELL_SIZE))
	var row := int(floor(local_pos.y / CELL_SIZE))
	return Vector2i(col, row)

func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < grid_size and cell.y >= 0 and cell.y < grid_size

## Builds the straight-line cell path from start to end, in one of the 8
## legal directions. If end isn't aligned with start on any of those, the
## previous path is kept (drag simply doesn't extend/shrink this frame).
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
		path.append(start + step * i)
	return path

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var cell := _cell_at(event.position)
			if _in_bounds(cell):
				selecting = true
				start_cell = cell
				current_path = [cell]
				queue_redraw()
		elif selecting:
			selecting = false
			if current_path.size() > 0:
				word_selected.emit(_path_word(current_path), current_path.duplicate())
			current_path = []
			queue_redraw()
	elif event is InputEventMouseMotion and selecting:
		var cell := _cell_at(event.position)
		if _in_bounds(cell):
			current_path = _line_path(start_cell, cell)
			queue_redraw()

func _path_word(path: Array) -> String:
	var s := ""
	for cell in path:
		s += grid[cell.y][cell.x]
	return s

func _draw() -> void:
	var font := ThemeDB.fallback_font
	for row in range(grid_size):
		for col in range(grid_size):
			var rect := Rect2(col * CELL_SIZE, row * CELL_SIZE, CELL_SIZE, CELL_SIZE)
			draw_rect(rect, Color(0.11, 0.18, 0.13, 1.0), true)
			draw_rect(rect, Color(0.3, 0.42, 0.32, 1.0), false, 1.0)

	for found in found_paths:
		_draw_path_highlight(found["cells"], found["color"])
	if selecting and current_path.size() > 0:
		_draw_path_highlight(current_path, Color(1, 1, 1, 0.35))

	for row in range(grid_size):
		for col in range(grid_size):
			var letter: String = grid[row][col]
			var pos := Vector2(col * CELL_SIZE + CELL_SIZE * 0.32, row * CELL_SIZE + CELL_SIZE * 0.68)
			draw_string(font, pos, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)

func _draw_path_highlight(cells: Array, color: Color) -> void:
	for cell in cells:
		var rect := Rect2(cell.x * CELL_SIZE, cell.y * CELL_SIZE, CELL_SIZE, CELL_SIZE)
		draw_rect(rect, color, true)
