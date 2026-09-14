shader_type canvas_item;
render_mode unshaded;
uniform float phase = 0.0;
uniform float anchor_y = 1.0;
uniform float motion_strength = 1.0;
void vertex() {
	UV.x += sin(TIME * 0.64 + phase * 6.28 + UV.y * 3.0) * 0.002 * abs(UV.y - anchor_y) * motion_strength;
}
void fragment() {
	vec4 art = texture(TEXTURE, UV) * COLOR;
	float luminous = smoothstep(0.04, 0.30, max(art.b, art.g) - art.r);
	float pulse = (0.025 + 0.018 * sin(TIME * 0.9 + phase * 6.28)) * motion_strength;
	art.rgb += vec3(0.12, 0.65, 0.85) * luminous * pulse;
	COLOR = art;
}
