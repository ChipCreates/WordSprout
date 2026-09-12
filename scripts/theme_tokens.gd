class_name ThemeTokens
extends RefCounted

## Ported from the original WordSprout's src/theme/tokens.ts -- raw color
## values only. The original's theme.ts wraps these in full Material-UI
## component-style overrides (buttons, sliders, switches, dialogs); that
## layer doesn't translate to Godot and isn't ported -- a Godot Theme
## resource built from these tokens is a separate, later presentation task.
## This module just makes the correct colors available.

const TOKENS := {
	"sprout": {
		"color_primary": "#0f5238", "color_primary_container": "#2d6a4f", "color_on_primary": "#ffffff",
		"color_secondary": "#1f6d1a", "color_secondary_container": "#a4f792",
		"color_tertiary": "#621cab", "color_tertiary_container": "#7b3cc4", "color_on_tertiary": "#ffffff",
		"color_surface": "#fefae8", "color_surface_dim": "#dedaca", "color_surface_container": "#f2eedd",
		"color_surface_container_low": "#f8f4e3", "color_surface_container_high": "#ece8d8",
		"color_on_surface": "#1d1c12", "color_on_surface_variant": "#344039",
		"color_outline": "#707973", "color_outline_variant": "#bfc9c1",
		"color_error": "#ba1a1a", "color_accent_gold": "#f4c95d",
	},
	"midnight": {
		"color_primary": "#84a98c", "color_primary_container": "#52796f", "color_on_primary": "#1a2421",
		"color_secondary": "#cad2c5", "color_secondary_container": "#84a98c",
		"color_tertiary": "#354f52", "color_tertiary_container": "#2f3e46", "color_on_tertiary": "#cad2c5",
		"color_surface": "#1a2421", "color_surface_dim": "#1a2421", "color_surface_container": "#2f3e46",
		"color_surface_container_low": "#202a25", "color_surface_container_high": "#354f52",
		"color_on_surface": "#cad2c5", "color_on_surface_variant": "#a8c7ad",
		"color_outline": "#52796f", "color_outline_variant": "#354f52",
		"color_error": "#ffb4ab", "color_accent_gold": "#ffe099",
	},
	# Store-unlockable: "Autumn Canopy Theme" -- warm amber/terracotta forest light.
	"autumn": {
		"color_primary": "#a8551b", "color_primary_container": "#d97b3f", "color_on_primary": "#ffffff",
		"color_secondary": "#7c4a1e", "color_secondary_container": "#f0c294",
		"color_tertiary": "#8a3b12", "color_tertiary_container": "#c1621f", "color_on_tertiary": "#ffffff",
		"color_surface": "#fdf1e3", "color_surface_dim": "#e8d3b8", "color_surface_container": "#f5e3cc",
		"color_surface_container_low": "#faeddb", "color_surface_container_high": "#efdcc0",
		"color_on_surface": "#2e1d0f", "color_on_surface_variant": "#6b4b2f",
		"color_outline": "#8a7259", "color_outline_variant": "#d4c0a3",
		"color_error": "#ba1a1a", "color_accent_gold": "#e0a840",
	},
	# Store-unlockable: "Ocean Trench Theme" -- deep-sea dark teal/cyan.
	"ocean": {
		"color_primary": "#3fd0c9", "color_primary_container": "#1f7a75", "color_on_primary": "#022826",
		"color_secondary": "#8fd6e8", "color_secondary_container": "#1e5866",
		"color_tertiary": "#4a6fa5", "color_tertiary_container": "#2c4670", "color_on_tertiary": "#eaf2ff",
		"color_surface": "#071a22", "color_surface_dim": "#071a22", "color_surface_container": "#0f2933",
		"color_surface_container_low": "#0a212a", "color_surface_container_high": "#163542",
		"color_on_surface": "#d3ecf2", "color_on_surface_variant": "#9ed4dd",
		"color_outline": "#3d6875", "color_outline_variant": "#1c3944",
		"color_error": "#ffb4ab", "color_accent_gold": "#7fe8d4",
	},
}

## Returns the color, as a Godot Color, for `token_name` (e.g.
## "color_primary") in the given theme ("sprout"/"midnight"/"autumn"/"ocean").
static func get_color(theme_name: String, token_name: String) -> Color:
	return Color(TOKENS[theme_name][token_name])

## Resolves GameState.data["theme_mode"] ("system"/"sprout"/"midnight") plus
## whatever the OS reports for dark mode into a concrete token-set name --
## "system" falls back to "sprout" here since Godot's dark-mode detection is
## a separate, later concern (this just guarantees a valid theme name).
static func resolve_theme_name(theme_mode: String) -> String:
	if TOKENS.has(theme_mode):
		return theme_mode
	return "sprout"
