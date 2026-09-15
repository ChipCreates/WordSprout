class_name PuzzleRegionTheme
extends RefCounted

# Surface, trim, tile material, letter ink, found-word accent, corner shape.
const PALETTES := {
	"glowing-grove": ["#193329", "#b8d889", "#34583a", "#fff3cd", "#b8ed86", 12],
	"sunlit-falls": ["#173c45", "#9de0df", "#32646b", "#efffff", "#79e3df", 16],
	"crystal-conservatory": ["#29233e", "#d1b5f3", "#55476f", "#faf1ff", "#ddb2ff", 4],
	"mosswood-hollows": ["#272e20", "#b6ba7d", "#4b5235", "#fff0cc", "#d8d994", 8],
	"cloudreach-summit": ["#25364b", "#c5dce9", "#4b657b", "#ffffff", "#b0e5ff", 5],
	"verdant-beyond": ["#3b3026", "#e4bd7b", "#685037", "#fff1d1", "#f6cc81", 10],
}

static func for_level(level: int, theme_key: String = "") -> VisualTheme:
	var region_id := str(Regions.region_for_level(level).id)
	var id: String = theme_key if PALETTES.has(theme_key) else region_id
	var colors: Array = PALETTES[id]
	var theme := VisualTheme.new()
	theme.key = id
	theme.surface_color = Color(colors[0])
	theme.accent_color = Color(colors[1])
	theme.text_color = Color(colors[3])
	theme.corner_radius = int(colors[5])
	theme.tiles = TileVisualSet.new()
	theme.tiles.artwork_key = id
	theme.tiles.normal_color = Color(colors[2])
	theme.tiles.border_color = Color(colors[1])
	theme.tiles.glyph_color = Color(colors[3])
	theme.tiles.found_color = Color(colors[4])
	theme.tiles.selected_color = Color(Color(colors[4]), 0.35)
	theme.tiles.corner_radius = int(colors[5])
	theme.tiles.border_width = 2
	return theme

static func background_path(theme: VisualTheme, _viewport_size: Vector2, pixel_scale: float = 1.0) -> String:
	var base := "res://assets/backgrounds/puzzles/%s/background-1x.png" % theme.key
	return JourneyArtResolution.select_path(base, pixel_scale)
