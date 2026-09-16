class_name RegionVisualManager
extends RefCounted

const BOTANICAL_THEME = preload("res://resources/themes/botanical.tres")
const MYSTICAL_THEME = preload("res://resources/themes/mystical.tres")
const DEFAULT_THEME = preload("res://resources/themes/default.tres")

const BOTANICAL_REGIONS: Array[String] = [
	"glowing-grove", "sunlit-falls", "mosswood-hollows", "verdant-beyond",
]
const MYSTICAL_REGIONS: Array[String] = [
	"crystal-conservatory", "cloudreach-summit",
]

static func get_theme_for_region(region_id: String) -> VisualTheme:
	if BOTANICAL_REGIONS.has(region_id):
		return BOTANICAL_THEME
	if MYSTICAL_REGIONS.has(region_id):
		return MYSTICAL_THEME
	return DEFAULT_THEME
