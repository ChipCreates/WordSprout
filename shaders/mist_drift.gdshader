shader_type canvas_item;

uniform float phase : hint_range(0.0, 1.0) = 0.0;
uniform float motion_strength : hint_range(0.0, 1.0) = 1.0;
uniform float animation_phase = 0.0;
uniform float drift_uv = 0.025;
varying vec4 sprite_tint;
void vertex() { sprite_tint = COLOR; }

void fragment() {
	float clock = fract(animation_phase / 6.283185);
	float second_clock = fract(clock + 0.5);
	float weight = 1.0 - abs(clock * 2.0 - 1.0);
	vec4 first = texture(TEXTURE, UV - vec2(clock * drift_uv, 0.0) * motion_strength);
	vec4 second = texture(TEXTURE, UV - vec2(second_clock * drift_uv, 0.0) * motion_strength);
	vec4 mist = mix(vec4(second.rgb * second.a, second.a), vec4(first.rgb * first.a, first.a), weight);
	mist.rgb /= max(mist.a, 0.0001);
	float breath = 0.86 + 0.14 * sin(animation_phase + phase * 6.2831) * motion_strength;
	COLOR = mist * sprite_tint;
	COLOR.a *= breath;
}
