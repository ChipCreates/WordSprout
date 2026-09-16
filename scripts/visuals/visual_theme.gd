class_name VisualTheme
extends Resource

## Presentation-only bundle. Gameplay receives this resource but never needs
## to know which texture or palette produced it.
@export var key := "default"
@export var background: Texture2D
@export var background_dark: Texture2D
@export var background_portrait: Texture2D
@export var background_dark_portrait: Texture2D
@export var map_background: Texture2D
@export var tiles: TileVisualSet
@export var surface_color := Color("#172b23")
@export var accent_color := Color("#c8dc94")
@export var text_color := Color("#f5f3dd")
@export var corner_radius := 14

const GLASS_BLUR := preload("res://scripts/glass_blur.gd")

func panel_style(inset: int = 14) -> StyleBoxFlat:
	var high_contrast := bool(GameState.data.get("high_contrast", false))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#101418") if high_contrast else surface_color
	style.set_border_width_all(2)
	style.border_color = Color.WHITE if high_contrast else GLASS_BLUR.BORDER_COLOR
	style.set_corner_radius_all(corner_radius)
	style.set_content_margin_all(inset)
	style.shadow_color = Color(0, 0, 0, 0.35) if high_contrast else GLASS_BLUR.SHADOW_COLOR
	style.shadow_size = 8
	return style
