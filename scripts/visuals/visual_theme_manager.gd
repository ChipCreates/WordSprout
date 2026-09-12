class_name VisualThemeManager
extends RefCounted

const DEFAULT_THEME: VisualTheme = preload("res://resources/themes/default.tres")
const BOTANICAL_THEME: VisualTheme = preload("res://resources/themes/botanical.tres")
const MYSTICAL_THEME: VisualTheme = preload("res://resources/themes/mystical.tres")

const NATURE_CATEGORIES: Array[String] = [
	"Animals", "Gardening", "Ocean Life", "Nature", "Fruits",
	"Geology/Minerals", "Mycology (Fungi)", "Weather", "Insects",
]
const MYSTICAL_CATEGORIES: Array[String] = [
	"Astrology/Zodiac", "Cryptic/Obscure Adjectives", "Philosophy",
	"Space & Astronomy", "Emotions", "Mythical Creatures", "Horror Themes",
]

static func get_theme_for_category(category_name: String) -> VisualTheme:
	if NATURE_CATEGORIES.has(category_name):
		return BOTANICAL_THEME
	if MYSTICAL_CATEGORIES.has(category_name):
		return MYSTICAL_THEME
	return DEFAULT_THEME

static func get_background(theme: VisualTheme, viewport_size: Vector2 = Vector2.ZERO) -> Texture2D:
	var dark_mode := ThemeTokens.resolve_theme_name(str(GameState.data.get("theme_mode", "system"))) == "midnight"
	var portrait := viewport_size.y > viewport_size.x and viewport_size.x > 0.0
	if portrait:
		if dark_mode and theme.background_dark_portrait != null:
			return theme.background_dark_portrait
		if theme.background_portrait != null:
			return theme.background_portrait
	return theme.background_dark if dark_mode and theme.background_dark != null else theme.background
