shader_type canvas_item;

uniform float phase : hint_range(0.0, 1.0) = 0.0;
uniform float motion_strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 drift = vec2(
		sin(TIME * 0.055 + phase * 6.2831) * 0.008,
		cos(TIME * 0.041 + phase * 4.7) * 0.004
	) * motion_strength;
	vec4 mist = texture(TEXTURE, UV + drift);
	float breath = 0.86 + 0.14 * sin(TIME * 0.38 + phase * 6.2831) * motion_strength;
	COLOR = mist * COLOR;
	COLOR.a *= breath;
}
