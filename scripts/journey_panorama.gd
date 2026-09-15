class_name JourneyPanorama
extends RefCounted

const SIZE := Vector2(7306.0 / 6.0, 768.0)
const PANEL_COUNT := 26
const LEVELS_PER_LOOP := 130
const REGION_INDEX := [0, 0, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4, 4, 4, 4, 4, 5, 5, 5, 5, 5, 5, 5, 5, 5]
# Subtle per-region colour for animated water overlays only -- the painted
# panorama itself stays untinted so adjoining slices remain pixel-registered.
const REGION_WATER_TINTS := [
	Color(0.10, 0.20, 0.14), # Glowing Grove -- mossy green
	Color(0.08, 0.17, 0.22), # Sunlit Falls -- cool sunlit teal
	Color(0.14, 0.12, 0.24), # Crystal Conservatory -- violet glass
	Color(0.06, 0.16, 0.15), # Mosswood Hollows -- deep hollow teal
	Color(0.12, 0.16, 0.22), # Cloudreach Summit -- pale alpine blue
	Color(0.16, 0.14, 0.08), # Verdant Beyond -- warm gold
]
# The first 100 levels retain the established six campaign regions.
const LEVEL_COUNTS := [10, 10, 5, 5, 4, 3, 3, 4, 3, 3, 3, 3, 3, 3, 3, 3, 2, 10, 10, 10, 5, 5, 5, 5, 5, 5]
# This panel descends behind a cliff; place stones on the visible landings.
const LANDINGS := {
	10: [Vector2(0.31, 0.46), Vector2(0.66, 0.39), Vector2(0.94, 0.31)],
}

static func art_path(panel: int) -> String:
	return "res://assets/backgrounds/levels/panorama/Slice-%02d-1x.png" % (posmod(panel, PANEL_COUNT) + 1)

static func build_paths(root: Node2D, loops: int) -> void:
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()
	for panel in range(PANEL_COUNT * loops):
		var path := Path2D.new()
		path.name = "Slice%02d" % (panel + 1)
		path.position = Vector2(panel * SIZE.x, 0)
		path.curve = load("res://paths/panorama/slice-%02d.tres" % (panel % PANEL_COUNT + 1)) as Curve2D
		root.add_child(path)

static func sample_levels(paths: Array, last_level: int) -> Dictionary:
	var positions := {}
	var level := 1
	for panel in range(paths.size()):
		var path := paths[panel] as Path2D
		var count: int = LEVEL_COUNTS[panel % PANEL_COUNT]
		for local_index in range(count):
			if level > last_level:
				return positions
			var distance := path.curve.get_baked_length() * (local_index + 0.5) / count
			var local_position := path.curve.sample_baked(distance, true)
			if LANDINGS.has(panel % PANEL_COUNT):
				local_position = LANDINGS[panel % PANEL_COUNT][local_index] * SIZE
			positions[level] = path.position + local_position
			level += 1
	return positions
