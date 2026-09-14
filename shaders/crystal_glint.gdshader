shader_type canvas_item;
render_mode unshaded;

uniform float phase = 0.0;
uniform float motion_strength = 1.0;

void fragment() {
	vec4 art = texture(TEXTURE, UV) * COLOR;
	float crystal = smoothstep(0.08, 0.35, art.r - art.g);
	float sweep = sin(UV.x * 8.0 + UV.y * 4.0 - TIME * 0.65 + phase);
	float glint = pow(max(sweep, 0.0), 18.0) * 0.18 * motion_strength;
	art.rgb += vec3(0.75, 0.35, 0.85) * crystal * (0.04 + glint);
	COLOR = art;
}
