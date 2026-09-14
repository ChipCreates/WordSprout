shader_type canvas_item;

uniform float motion_strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float traveling_light = smoothstep(0.76, 1.0, sin((UV.x * 28.0 - TIME * 1.8 * motion_strength) * 6.2831) * 0.5 + 0.5);
	vec4 base = COLOR;
	base.rgb += vec3(0.22, 0.25, 0.12) * traveling_light * motion_strength;
	base.a *= 0.82 + traveling_light * 0.18;
	COLOR = base;
}
