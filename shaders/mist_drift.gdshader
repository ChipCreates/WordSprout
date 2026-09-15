shader_type canvas_item;

uniform float phase : hint_range(0.0, 1.0) = 0.0;
uniform float motion_strength : hint_range(0.0, 1.0) = 1.0;
uniform float animation_phase = 0.0;
uniform float drift_uv = 0.025;
// Emissive boost for bioluminescent mist banks; zero for every ordinary
// haze/cloud user so this is purely additive to existing behavior.
uniform vec3 glow_color : source_color = vec3(0.0);
uniform float glow_strength : hint_range(0.0, 2.0) = 0.0;
varying vec4 sprite_tint;
void vertex() { sprite_tint = COLOR; }

void fragment() {
	float clock = fract(animation_phase / 6.283185);
	float second_clock = fract(clock + 0.5);
	float weight = 1.0 - abs(clock * 2.0 - 1.0);
	// Per-instance seed (from this patch's own static phase offset) so
	// neighboring mist banks never roll or breathe in lockstep.
	float seed = fract(sin(phase * 91.345) * 47453.1451);
	vec2 billow = vec2(0.0, sin(UV.x * 5.5 + animation_phase * 1.3 + seed * 6.283185) * 0.02
		+ sin(UV.x * 2.3 - animation_phase * 0.7 + seed * 4.0) * 0.012) * motion_strength;
	vec2 uv = UV + billow;
	vec4 first = texture(TEXTURE, uv - vec2(clock * drift_uv, 0.0) * motion_strength);
	vec4 second = texture(TEXTURE, uv - vec2(second_clock * drift_uv, 0.0) * motion_strength);
	vec4 mist = mix(vec4(second.rgb * second.a, second.a), vec4(first.rgb * first.a, first.a), weight);
	mist.rgb /= max(mist.a, 0.0001);
	float roll = sin(animation_phase + phase * 6.2831 + seed * 6.283185) * 0.7
		+ sin(animation_phase * 1.7 - phase * 3.9 + seed * 3.0) * 0.3;
	float breath = 0.86 + 0.14 * roll * motion_strength;
	mist.rgb += glow_color * glow_strength * mist.a * (0.75 + 0.25 * roll);
	COLOR = mist * sprite_tint;
	COLOR.a *= breath;
}
