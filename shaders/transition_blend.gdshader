shader_type canvas_item;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float edge = smoothstep(0.0, 0.34, UV.x) * smoothstep(1.0, 0.66, UV.x);
	float mist = 0.92 + 0.08 * sin(UV.y * 12.0 + TIME * 0.22);
	tex.a *= edge * mist;
	COLOR = tex;
}
