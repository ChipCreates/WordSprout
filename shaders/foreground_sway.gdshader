shader_type canvas_item;

uniform float motion_strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float edge_weight = smoothstep(0.12, 0.0, UV.x) + smoothstep(0.88, 1.0, UV.x);
	float top_weight = smoothstep(0.45, 0.0, UV.y);
	float sway = sin(TIME * 0.72 + UV.y * 7.0) * 0.0035 * motion_strength * max(edge_weight, top_weight);
	vec4 tex = texture(TEXTURE, UV + vec2(sway, 0.0));
	COLOR = tex * COLOR;
}
