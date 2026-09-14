shader_type canvas_item;
uniform float phase = 0.0;
uniform float anchor_y = 1.0;
uniform float motion_strength = 1.0;
uniform vec2 defocus_uv = vec2(0.0);
void vertex() {
	float flex = abs(UV.y - anchor_y);
	// UV deformation keeps sway consistent across the three texture sizes.
	UV.x += (sin(TIME * 0.72 + phase * 6.28 + UV.y * 2.8) * 0.006 * flex * flex
		+ sin(TIME * 1.37 + UV.x * 8.0 + phase) * 0.0012 * flex) * motion_strength;
}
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
