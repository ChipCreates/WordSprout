shader_type canvas_item;
uniform float phase = 0.0;
uniform float anchor_y = 1.0;
uniform float motion_strength = 1.0;
uniform float animation_phase = 0.0;
uniform float sway_uv = 0.006;
uniform vec2 edge_softness_uv = vec2(0.0);
varying vec4 sprite_tint;
void vertex() {
	sprite_tint = COLOR;
	float flex = abs(UV.y - anchor_y);
	// UV deformation keeps sway consistent across the three texture sizes.
	UV.x += (sin(animation_phase + phase * 6.28 + UV.y * 2.8) * sway_uv * flex * flex
		+ sin(animation_phase * 2.0 + UV.x * 8.0 + phase) * sway_uv * 0.18 * flex) * motion_strength;
}
void fragment() {
	vec4 tint = sprite_tint;
	#include "res://shaders/parallax_edge_soften.gdshaderinc"
	vec4 col = edge_art;
	COLOR = col * tint;
}
