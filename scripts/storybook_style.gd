class_name StorybookStyle
extends RefCounted

## Shared "illustrated storybook" look reused by the Garden and Trophies
## screens -- ported from the original WordSprout's App.css rules that
## override its base glass-panel look for these two screens specifically
## (gold-bordered wood/parchment panels, chunky lime-green 3D buttons).
## Godot's StyleBoxFlat can't do CSS gradients, so each gradient becomes a
## single representative solid color.

static func summary_panel() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.18, 0.14, 0.95)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.85, 0.71, 0.31, 0.6)
	style.corner_radius_top_left = 20
	style.corner_radius_top_right = 20
	style.corner_radius_bottom_right = 20
	style.corner_radius_bottom_left = 20
	style.content_margin_left = 20.0
	style.content_margin_top = 18.0
	style.content_margin_right = 20.0
	style.content_margin_bottom = 18.0
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 10
	return style

static func card() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.19, 0.15, 0.97)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.79, 0.62, 0.27, 1.0)
	style.corner_radius_top_left = 18
	style.corner_radius_top_right = 18
	style.corner_radius_bottom_right = 18
	style.corner_radius_bottom_left = 18
	style.content_margin_left = 0.0
	style.content_margin_top = 0.0
	style.content_margin_right = 0.0
	style.content_margin_bottom = 0.0
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 8
	return style

static func pill_button(selected: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	if selected:
		style.bg_color = Color(0.55, 0.74, 0.29, 1.0)
		style.border_color = Color(0.91, 0.81, 0.41, 1.0)
	else:
		style.bg_color = Color(0.07, 0.25, 0.19, 1.0)
		style.border_color = Color(0.72, 0.57, 0.25, 1.0)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 999
	style.corner_radius_top_right = 999
	style.corner_radius_bottom_right = 999
	style.corner_radius_bottom_left = 999
	style.content_margin_left = 16.0
	style.content_margin_top = 7.0
	style.content_margin_right = 16.0
	style.content_margin_bottom = 7.0
	return style

static func action_button() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.66, 0.78, 0.32, 1.0)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.91, 0.77, 0.37, 1.0)
	style.corner_radius_top_left = 16
	style.corner_radius_top_right = 16
	style.corner_radius_bottom_right = 16
	style.corner_radius_bottom_left = 16
	style.content_margin_left = 14.0
	style.content_margin_top = 8.0
	style.content_margin_right = 14.0
	style.content_margin_bottom = 8.0
	style.shadow_color = Color(0.02, 0.1, 0.07, 0.55)
	style.shadow_size = 4
	return style

static func scrollbar_track() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.11, 0.08, 0.72)
	style.set_corner_radius_all(5)
	return style

static func scrollbar_grabber() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.58, 0.68, 0.32, 0.82)
	style.set_border_width_all(1)
	style.border_color = Color(0.96, 0.78, 0.28, 0.9)
	style.set_corner_radius_all(5)
	return style

static func scrollbar_grabber_highlight() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.72, 0.82, 0.4, 0.95)
	style.set_border_width_all(1)
	style.border_color = Color(1, 0.9, 0.48, 1)
	style.set_corner_radius_all(5)
	return style

static func scrollbar_grabber_pressed() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.84, 0.88, 0.5, 1)
	style.set_border_width_all(1)
	style.border_color = Color(1, 0.94, 0.62, 1)
	style.set_corner_radius_all(5)
	return style

static func pill_badge(tint: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(tint.r, tint.g, tint.b, 0.18)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(tint.r, tint.g, tint.b, 0.4)
	style.corner_radius_top_left = 999
	style.corner_radius_top_right = 999
	style.corner_radius_bottom_right = 999
	style.corner_radius_bottom_left = 999
	style.content_margin_left = 8.0
	style.content_margin_top = 2.0
	style.content_margin_right = 8.0
	style.content_margin_bottom = 2.0
	return style

static func tier_color(tier: String) -> Color:
	match tier:
		"bronze": return Color(0.745, 0.463, 0.243)
		"silver": return Color(0.749, 0.788, 0.757)
		"gold": return Color(0.957, 0.788, 0.365)
		"exceptional": return Color(0.925, 0.694, 1.0)
	return Color(0.7, 0.7, 0.7)
