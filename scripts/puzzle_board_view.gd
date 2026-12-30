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

## Faithful Godot port of the original WordSprout's constellation celebration
## (src/components/celebration.ts): word midpoints form violet/emerald orbital
## lens-orbs connected by 7 swaying silk-light strands, 22 drifting botanical
## leaves per link, 9 golden-angle orbiting motes per orb, and a 16-ray
## starburst flare at the center link once progress passes 0.55.
func _spawn_completion_fx() -> void:
	var existing := get_node_or_null("CompletionFlourishFx")
	if existing != null:
		existing.queue_free()
	var points := _celebration_points()
	if points.is_empty():
		return
	var fx := _ConstellationFlourishFx.new()
	fx.name = "CompletionFlourishFx"
	fx.z_index = 20
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = mat
	fx.configure(points, cell_size)
	add_child(fx)

## Matches celebrationPoints() in WordSprout/src/components/celebration.ts:
## one deduplicated midpoint per found word, in discovery order.
func _celebration_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	var seen := {}
	for entry in found_paths:
		var cells: Array = entry.get("cells", [])
		if cells.is_empty():
			continue
		var a: Vector2i = cells[0]
		var b: Vector2i = cells[cells.size() - 1]
		var px := (float(a.x) + float(b.x)) * 0.5 + 0.5
		var py := (float(a.y) + float(b.y)) * 0.5 + 0.5
		var key := "%.2f,%.2f" % [px, py]
		if not seen.has(key):
			seen[key] = true
			points.append(Vector2(px, py))
	return points

class _ConstellationFlourishFx extends Node2D:
	const EFFECT_SCALE := 1.45
	const REVEAL_DURATION := 1.35
	const TOTAL_DURATION := 3.0
	const FADE_START := 2.45

	var _points: Array[Vector2] = []
	var _cell_size := 64.0
	var _elapsed := 0.0

	static func _noise(n: float) -> float:
		var v := sin(n * 127.1 + 31.7) * 43758.5453
		return v - floor(v)

	func configure(points: Array[Vector2], cell_size_px: float) -> void:
		_points = points
		_cell_size = maxf(cell_size_px, 1.0)

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= TOTAL_DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw_soft_glow(pos: Vector2, radius: float, color: Color, alpha: float) -> void:
		if alpha <= 0.005 or radius <= 0.5:
			return
		draw_circle(pos, radius, Color(color, alpha * 0.14))
		draw_circle(pos, radius * 0.62, Color(color, alpha * 0.24))
		draw_circle(pos, radius * 0.30, Color(color, alpha * 0.45))
		draw_circle(pos, radius * 0.12, Color(color.lightened(0.35), alpha * 0.85))

	func _draw() -> void:
		if _points.is_empty():
			return
		var fade := 1.0 if _elapsed < FADE_START else clampf(1.0 - (_elapsed - FADE_START) / (TOTAL_DURATION - FADE_START), 0.0, 1.0)
		var progress := clampf(_elapsed / REVEAL_DURATION, 0.0, 1.0)
		var phase := progress * maxf(1.0, float(_points.size() - 1))
		var time := _elapsed
		var cs := _cell_size

		# 1. Flowing silk-light strands & drifting botanical leaves between word midpoints
		for i in range(_points.size() - 1):
			var reveal := clampf(phase - float(i), 0.0, 1.0)
			if reveal <= 0.0:
				continue
			var a := _points[i] * cs
			var b := _points[i + 1] * cs
			var diff := b - a
			var length := maxf(diff.length(), 1.0)
			var perp := Vector2(-diff.y, diff.x) / length

			for strand in range(7):
				var pts: PackedVector2Array = []
				var dir_sign := 1.0 if (strand % 2 == 1) else -1.0
				var amp := (0.045 + float(strand) * 0.022) * EFFECT_SCALE * cs
				for step in range(33):
					var t := reveal * float(step) / 32.0
					var sway := sin(t * PI * 3.0 + time * dir_sign + float(strand) * 1.8) * sin(t * PI) * amp
					pts.append(a + diff * t + perp * sway)
				var col := Color(0.96, 0.96, 0.65, 0.62 * fade) if (strand % 3 == 0) else Color(0.62, 0.96, 0.50, 0.42 * fade)
				var width := (0.014 if strand == 0 else 0.006) * EFFECT_SCALE * cs
				if strand == 0:
					draw_polyline(pts, Color(0.71, 0.95, 0.49, 0.22 * fade), width * 3.4, true)
				draw_polyline(pts, col, maxf(1.0, width), true)

			# 22 drifting botanical leaves along the link
			for leaf in range(22):
				var seed_val := float(i * 31 + leaf)
				var lt := fmod(_noise(seed_val) + time * 0.045, 1.0)
				if lt > reveal:
					continue
				var spread := (_noise(seed_val + 70.0) - 0.5) * 0.72 * EFFECT_SCALE * cs
				var leaf_size := (0.020 + _noise(seed_val + 120.0) * 0.030) * EFFECT_SCALE * cs
				var lpos := a + diff * lt + perp * spread
				var ang := _noise(seed_val + 90.0) * TAU + time * 0.4
				var lalpha := (0.30 + _noise(seed_val + 150.0) * 0.50) * fade
				var fwd := Vector2(cos(ang), sin(ang))
				var side := Vector2(-fwd.y, fwd.x)
				var poly: PackedVector2Array = [
					lpos - fwd * leaf_size,
					lpos - side * leaf_size * 0.55,
					lpos + fwd * leaf_size,
					lpos + side * leaf_size * 0.38,
				]
				draw_colored_polygon(poly, Color(0.71, 0.87, 0.50, lalpha))
				draw_line(lpos - fwd * leaf_size, lpos + fwd * leaf_size, Color(0.90, 0.95, 0.70, lalpha), maxf(1.0, 0.004 * cs))

		# 2. Orbital glass-lens orbs at each collapsed word midpoint
		for i in range(_points.size()):
			if float(i) > phase:
				continue
			var p := _points[i] * cs
			var is_endpoint := (i == 0 or i == _points.size() - 1)
			var col := Color(0.737, 0.435, 1.0) if is_endpoint else Color(0.592, 0.965, 0.451)
			var node_alpha := clampf((phase - float(i)) * 4.0 + 0.25, 0.0, 1.0) * fade
			_draw_soft_glow(p, 0.42 * EFFECT_SCALE * cs, col, 0.42 * node_alpha)

			# 4 rotating elliptical orbital rings
			for orbit in range(4):
				var rx := (0.26 + float(orbit) * 0.016) * EFFECT_SCALE * cs
				var ry := (0.22 - float(orbit) * 0.024) * EFFECT_SCALE * cs
				var rot := time * 0.35 + float(orbit) * 1.6
				var cr := cos(rot)
				var sr := sin(rot)
				var ring_pts: PackedVector2Array = []
				for s in range(37):
					var theta := float(s) / 36.0 * TAU
					var lx := cos(theta) * rx
					var ly := sin(theta) * ry
					ring_pts.append(p + Vector2(lx * cr - ly * sr, lx * sr + ly * cr))
				var ralpha := (0.85 if orbit == 0 else 0.45) * node_alpha
				var rwidth := (0.010 if orbit == 0 else 0.005) * EFFECT_SCALE * cs
				draw_polyline(ring_pts, Color(col, ralpha), maxf(1.0, rwidth), true)

			# 9 orbiting shimmering motes (golden-angle spaced)
			for dot in range(9):
				var dir_d := 0.6 if (dot % 2 == 1) else -0.4
				var ang := float(dot) * 2.399 + time * dir_d
				var rad := (0.27 + _noise(float(dot + i * 10)) * 0.075) * EFFECT_SCALE * cs
				var dpos := p + Vector2(cos(ang), sin(ang)) * rad
				_draw_soft_glow(dpos, 0.042 * EFFECT_SCALE * cs, col, 0.90 * node_alpha)

		# 3. 16-ray golden starburst flare at the midpoint of the central link
		if progress > 0.55 and _points.size() > 1:
			var idx := int(floor(float(_points.size() - 2) / 2.0))
			var mid := ((_points[idx] + _points[idx + 1]) * 0.5) * cs
			var flare_a := clampf((progress - 0.55) * 3.0, 0.0, 1.0) * (0.87 + sin(time * 3.0) * 0.13) * fade
			_draw_soft_glow(mid, 0.58 * EFFECT_SCALE * cs, Color(0.894, 0.957, 0.506), 0.72 * flare_a)
			for ray in range(16):
				var ang := float(ray) * (PI / 8.0) + 0.12
				var rlen := (0.22 + _noise(float(ray + 300)) * 0.40) * EFFECT_SCALE * cs
				var end := mid + Vector2(cos(ang), sin(ang)) * rlen
				var rw := (0.015 if (ray % 2 == 0) else 0.006) * EFFECT_SCALE * cs
				draw_line(mid, end, Color(1.0, 1.0, 0.88, flare_a * 0.92), maxf(1.2, rw))
			_draw_soft_glow(mid, 0.12 * EFFECT_SCALE * cs, Color(1.0, 1.0, 0.92), flare_a)
