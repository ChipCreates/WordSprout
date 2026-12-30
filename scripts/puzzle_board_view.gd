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
var path_overlay: WordPathOverlay
var selection_readout: Label
var word_classifier: Callable
var _hover_cell := Vector2i(-1, -1)
var _hint_generation := 0

@onready var tile_grid: GridContainer = $TileGrid

func _ready() -> void:
	mouse_exited.connect(_clear_hover)
	_build_selection_readout()

func _build_selection_readout() -> void:
	selection_readout = Label.new()
	selection_readout.name = "SelectionReadout"
	# Selection is communicated by the tile animation and the Play status strip;
	# keep this compatibility node hidden for older callers.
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
		path_overlay = WordPathOverlay.new()
		path_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Above every tile, including ones raised to z_index 8 while selected,
		# so the selection halo's border always draws on top of the tiles it
		# wraps rather than underneath their edges.
		path_overlay.z_index = 16
		add_child(path_overlay)
	path_overlay.paths = found_paths
	path_overlay.clear_preview()
	path_overlay.clear_hint()
	path_overlay.queue_redraw()
	tile_grid.columns = grid_size
	_apply_cell_metrics(CELL_SIZE)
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
	path_overlay.set_hint(path, Color("ffd75e"))
	for cell in path:
		var tile: BoardTile = _tiles.get(cell)
		if tile != null:
			tile.show_powerup(Color("ffd75e"), "hint")
	get_tree().create_timer(3.2).timeout.connect(func():
		if generation != _hint_generation:
			return
		path_overlay.clear_hint()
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
		transformed_found.append({"word": entry["word"], "cells": path, "color": entry["color"], "kind": entry.get("kind", "target")})
	setup(next_grid, _visual_set)
	for entry in transformed_found:
		add_found_path(entry["word"], entry["cells"], entry["color"], str(entry.get("kind", "target")))
	return {"grid": next_grid, "found_paths": transformed_found}

## Plays a celebratory diagonal wave across every tile when a level completes.
## Uses each tile's existing spring physics impulse and scale pop, with a
## brief golden shimmer, and respects the reduced_motion accessibility flag.
func play_completion_flourish() -> void:
	if bool(GameState.data.get("reduced_motion", false)) or _tiles.is_empty():
		return
	for cell in _tiles:
		var tile: BoardTile = _tiles[cell]
		if tile == null or not is_instance_valid(tile):
			continue
		var delay := float(cell.x + cell.y) * 0.045
		var is_found := not tile._found_kind.is_empty()
		var tween := create_tween()
		tween.tween_interval(delay)
		tween.tween_callback(func():
			if not is_instance_valid(tile):
				return
			tile.apply_physics_impulse(Vector2(0.0, -210.0 if is_found else -130.0), randf_range(-1.6, 1.6))
			if is_found:
				tile.play_found_final()
			else:
				tile.play_found()
		)
		if is_found:
			tween.tween_property(tile, "modulate", Color(1.25, 1.18, 0.92, 1.0), 0.12)
			tween.tween_property(tile, "modulate", Color.WHITE, 0.28)
	_spawn_completion_fx()

## Spawns lightweight, zero-asset completion FX above the board: jagged
## bioluminescent lightning bolts zipping letter-to-letter along each found
## word path, plus drifting shimmering orbs bursting across the grid.
func _spawn_completion_fx() -> void:
	var fx := _CompletionFlourishFx.new()
	fx.name = "CompletionFlourishFx"
	fx.z_index = 20
	var paths_data: Array = []
	for entry in found_paths:
		var pts: PackedVector2Array = []
		for cell in entry["cells"]:
			pts.append(_cell_center(cell))
		if pts.size() >= 2:
			paths_data.append({
				"points": pts,
				"color": Color(entry.get("color", Color("9ed94f"))),
			})
	var orbs: Array = []
	for cell in _tiles:
		var center := _cell_center(cell)
		var tile: BoardTile = _tiles[cell]
		var orb_color := Color("f6d96c") if (tile != null and tile._found_kind == "bonus") else Color("a8ff78")
		for _i in range(2):
			var angle := randf() * TAU
			var speed := randf_range(28.0, 96.0)
			orbs.append({
				"pos": center + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)),
				"vel": Vector2(cos(angle), sin(angle) - 0.6) * speed,
				"radius": randf_range(3.5, 9.5),
				"delay": float(cell.x + cell.y) * 0.04,
				"life": randf_range(0.55, 0.95),
				"color": orb_color,
				"phase": randf() * TAU,
			})
	fx.configure(paths_data, orbs)
	add_child(fx)

class _CompletionFlourishFx extends Node2D:
	var _paths: Array = []
	var _orbs: Array = []
	var _elapsed := 0.0
	var _duration := 1.4

	func configure(paths: Array, orbs: Array) -> void:
		_paths = paths
		_orbs = orbs

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		# 1. Jagged lightning bolts zipping along each found word path
		for i in range(_paths.size()):
			var entry: Dictionary = _paths[i]
			var pts: PackedVector2Array = entry["points"]
			var base_col: Color = entry["color"]
			var start_t := float(i) * 0.09
			var local_t := _elapsed - start_t
			if local_t < 0.0 or local_t > 0.72:
				continue
			var alpha := sin(clampf(local_t / 0.72, 0.0, 1.0) * PI)
			var progress := clampf(local_t / 0.24, 0.0, 1.0)
			var max_seg := progress * float(pts.size() - 1)
			for s in range(pts.size() - 1):
				if float(s) > max_seg:
					break
				var a: Vector2 = pts[s]
				var b: Vector2 = pts[s + 1]
				var seg_frac := clampf(max_seg - float(s), 0.0, 1.0)
				b = a.lerp(b, seg_frac)
				var bolt := _jagged_segment(a, b, i * 31 + s * 7)
				draw_polyline(bolt, Color(base_col.lightened(0.25), alpha * 0.55), 8.0, true)
				draw_polyline(bolt, Color(1.0, 0.99, 0.88, alpha * 0.95), 2.4, true)

		# 2. Shimmering drifting orbs
		for orb in _orbs:
			var t := _elapsed - float(orb["delay"])
			var life := float(orb["life"])
			if t < 0.0 or t > life:
				continue
			var frac := t / life
			var pos: Vector2 = orb["pos"] + orb["vel"] * t
			var shimmer := 0.72 + 0.28 * sin(_elapsed * 14.0 + float(orb["phase"]))
			var alpha := (1.0 - frac * frac) * shimmer
			var r: float = float(orb["radius"]) * (1.0 - 0.35 * frac)
			var col: Color = orb["color"]
			draw_circle(pos, r * 2.2, Color(col, alpha * 0.22))
			draw_circle(pos, r, Color(col.lightened(0.35), alpha * 0.75))
			draw_circle(pos, r * 0.42, Color(1.0, 1.0, 0.95, alpha))

	func _jagged_segment(a: Vector2, b: Vector2, seed_id: int) -> PackedVector2Array:
		var out: PackedVector2Array = [a]
		var diff := b - a
		var length := diff.length()
		if length < 2.0:
			out.append(b)
			return out
		var perp := Vector2(-diff.y, diff.x).normalized()
		var steps := 4
		for k in range(1, steps):
			var frac := float(k) / float(steps)
			var jitter := sin(float(seed_id * 13 + k * 29) + _elapsed * 32.0) * minf(12.0, length * 0.16)
			out.append(a.lerp(b, frac) + perp * jitter)
		out.append(b)
		return out

func _cell_at(local_pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(local_pos.x / cell_size)), int(floor(local_pos.y / cell_size)))

## Center of a cell in board-local pixels.
func _cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * cell_size

func _apply_cell_metrics(next_cell_size: float) -> void:
	cell_size = next_cell_size
	# Keep visual spacing inside each cell so hit testing stays on the grid.
	tile_grid.add_theme_constant_override("h_separation", 0)
	tile_grid.add_theme_constant_override("v_separation", 0)
	custom_minimum_size = Vector2.ONE * cell_size * grid_size
	tile_grid.custom_minimum_size = custom_minimum_size

func resize_board(side: float, pixel_scale: float = 1.0) -> void:
	if grid_size == 0:
		return
	_apply_cell_metrics(floorf(side / grid_size))
	tile_grid.size = custom_minimum_size
	for tile: BoardTile in _tiles.values():
		tile.resize_cell(cell_size, pixel_scale, grid_size)
	for child in tile_grid.get_children():
		if not child is BoardTile:
			child.custom_minimum_size = Vector2.ONE * cell_size
	path_overlay.size = custom_minimum_size
	path_overlay.cell_size = cell_size
	path_overlay.selected_scale = _visual_set.selected_scale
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
	var submitted_path := current_path.duplicate()
	var submitted_word := _path_word(submitted_path)
	selecting = false
	_pointer_id = -1
	current_path = []
	_update_tile_selection()
	_update_selection_feedback()
	# Finish the selection-release tweens before listeners start the found-word
	# animation. Both effects write VisualRoot.scale; emitting first allowed the
	# release tween to overwrite most of the pop, especially on short bonuses.
	if not submitted_path.is_empty():
		word_selected.emit(submitted_word, submitted_path)

## Publicly cancels a pending drag without regenerating the board or emitting a
## word result. This is used by Play's Reset Selection action.
func cancel_selection() -> void:
	selecting = false
	_pointer_id = -1
	current_path.clear()
	_update_tile_selection()
	_update_selection_feedback()

func _update_tile_selection() -> void:
	var word := _path_word(current_path)
	var selection_kind := ""
	if selecting and not word.is_empty() and word_classifier.is_valid():
		selection_kind = str(word_classifier.call(word))
	var path_offsets := _calculate_selection_offsets(current_path)
	var selection_rotation := _selection_rotation_for_path(current_path)
	for cell in _tiles:
		var tile: BoardTile = _tiles[cell]
		var is_selected: bool = selecting and current_path.has(cell)
		tile.set_selected(is_selected, selection_kind if is_selected else "")
		if is_selected:
			tile.set_selection_offset(path_offsets.get(cell, Vector2.ZERO))
			tile.set_selection_rotation(selection_rotation)
		else:
			tile.set_selection_offset(Vector2.ZERO)
			tile.set_selection_rotation(0.0)
	_update_preview_halo(path_offsets, selection_kind)

## A diagonal word tips every selected face into the same diamond orientation.
## Opposite slopes use opposite rotations; horizontal and vertical words stay
## upright. The logical tile controls remain unrotated for stable hit-testing.
func _selection_rotation_for_path(path: Array) -> float:
	if not selecting or path.size() <= 1:
		return 0.0
	var delta: Vector2i = path.back() - path.front()
	if delta.x == 0 or delta.y == 0 or abs(delta.x) != abs(delta.y):
		return 0.0
	return deg_to_rad(45.0) if delta.x * delta.y > 0 else deg_to_rad(-45.0)

## Spaces out ONLY the selected tiles along the word line so they do not overlap
## each other while enlarged at 1.5x, anchored around the center of the word.
## Unselected tiles are never touched.
func _calculate_selection_offsets(path: Array) -> Dictionary:
	var offsets := {}
	if not selecting or path.size() <= 1:
		for cell in path:
			offsets[cell] = Vector2.ZERO
		return offsets

	var n := path.size()
	var start_pos := _cell_center(path.front())
	var end_pos := _cell_center(path.back())
	var line_delta := end_pos - start_pos
	var total_dist := line_delta.length()
	var unit_dir := line_delta / total_dist if total_dist > 0.001 else Vector2.ZERO

	var orig_step := total_dist / float(n - 1)
	# Diagonal faces rotate to align one of their axes with the word, so the
	# same along-path clearance works for every direction without corner
	# overlap or the oversized gaps produced by axis-projected spacing.
	var target_step := maxf(orig_step, cell_size * 1.5 + 4.0)
	var step_expansion := target_step - orig_step
	var center_index := float(n - 1) * 0.5

	for i in range(n):
		var dist_from_center := float(i) - center_index
		offsets[path[i]] = unit_dir * (dist_from_center * step_expansion)

	return offsets

## Draws one bordered glow spanning the whole selection, from the center of
## the first letter to the center of the last, wrapping the spaced-out tiles.
## Glow switches to gold when a bonus word is formed.
func _update_preview_halo(path_offsets: Dictionary = {}, selection_kind: String = "") -> void:
	if not selecting or current_path.is_empty():
		path_overlay.clear_preview()
		return
	var from_pos := _cell_center(current_path.front())
	var to_pos := _cell_center(current_path.back())
	if not path_offsets.is_empty():
		from_pos += path_offsets.get(current_path.front(), Vector2.ZERO)
		to_pos += path_offsets.get(current_path.back(), Vector2.ZERO)
	var halo_color: Color = _visual_set.found_color.lightened(0.28)
	if selection_kind == "bonus":
		halo_color = Color("#ffd75e")
	path_overlay.set_preview_line(from_pos, to_pos, halo_color)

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
	# The tile selection animation and halo are the sole live selection feedback.
	# Result and invalid-word copy belongs to the integrated Play status strip.
	selection_readout.visible = false

func _position_selection_readout() -> void:
	if selection_readout == null:
		return
	selection_readout.reset_size()
	selection_readout.position = Vector2((custom_minimum_size.x - selection_readout.size.x) * 0.5, -selection_readout.size.y - 8.0)
	selection_readout.pivot_offset = selection_readout.size * 0.5
