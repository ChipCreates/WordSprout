shader_type canvas_item;
render_mode unshaded;
uniform vec2 edge_softness_uv = vec2(0.0);

uniform float phase = 0.0;
uniform float motion_strength = 1.0;
uniform float animation_phase = 0.0;
varying vec4 sprite_tint;
void vertex() { sprite_tint = COLOR; }

void fragment() {
	#include "res://shaders/parallax_edge_soften.gdshaderinc"
	vec4 art = edge_art * sprite_tint;
	float crystal = smoothstep(0.08, 0.35, art.r - art.g);
	float sweep = sin(UV.x * 8.0 + UV.y * 4.0 - animation_phase + phase);
	float glint = pow(max(sweep, 0.0), 18.0) * 0.18 * motion_strength;
	art.rgb += vec3(0.75, 0.35, 0.85) * crystal * (0.04 + glint);
	COLOR = art;
}
