shader_type canvas_item;
render_mode unshaded;
uniform vec2 edge_softness_uv = vec2(0.0);
varying vec4 sprite_tint;
void vertex() { sprite_tint = COLOR; }

void fragment() {
	vec4 tint = sprite_tint;
	#include "res://shaders/parallax_edge_soften.gdshaderinc"
	vec4 col = edge_art;
	COLOR = col * tint;
}
