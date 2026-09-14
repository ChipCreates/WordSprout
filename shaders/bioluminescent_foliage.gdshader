shader_type canvas_item;
render_mode unshaded;
uniform vec2 edge_softness_uv = vec2(0.0);
uniform float phase = 0.0;
uniform float anchor_y = 1.0;
uniform float motion_strength = 1.0;
uniform float animation_phase = 0.0;
uniform float sway_uv = 0.002;
varying vec4 sprite_tint;
void vertex() {
	sprite_tint = COLOR;
	UV.x += sin(animation_phase + phase * 6.28 + UV.y * 3.0) * sway_uv * pow(abs(UV.y - anchor_y), 2.0) * motion_strength;
}
void fragment() {
	#include "res://shaders/parallax_edge_soften.gdshaderinc"
	vec4 art = edge_art * sprite_tint;
	float luminous = smoothstep(0.04, 0.30, max(art.b, art.g) - art.r);
	float pulse = (0.025 + 0.018 * sin(animation_phase + phase * 6.28)) * motion_strength;
	art.rgb += vec3(0.12, 0.65, 0.85) * luminous * pulse;
	COLOR = art;
}
