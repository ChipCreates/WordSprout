shader_type canvas_item;
render_mode unshaded;
uniform vec2 defocus_uv = vec2(0.0);
vec4 premult(vec4 c) { return vec4(c.rgb * c.a, c.a); }

void fragment() {
	vec4 tint = COLOR;
	vec4 col = texture(TEXTURE, UV);
	if (defocus_uv.x > 0.0) {
		col = premult(col) * 4.0;
		col += premult(texture(TEXTURE, UV + vec2(defocus_uv.x, 0.0)));
		col += premult(texture(TEXTURE, UV - vec2(defocus_uv.x, 0.0)));
		col += premult(texture(TEXTURE, UV + vec2(0.0, defocus_uv.y)));
		col += premult(texture(TEXTURE, UV - vec2(0.0, defocus_uv.y)));
		col /= 8.0;
		col.rgb /= max(col.a, 0.0001);
	}
	COLOR = col * tint;
}
