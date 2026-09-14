shader_type canvas_item;
render_mode unshaded;

uniform vec2 world_origin = vec2(0.0);
uniform vec2 world_extent = vec2(1152.0, 768.0);
uniform vec4 fog_tint : source_color = vec4(0.65, 0.85, 0.8, 1.0);
uniform float density = 0.14;
uniform float motion_strength = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}
void fragment() {
	vec2 world = world_origin + UV * world_extent;
	vec2 p = world * vec2(0.0045, 0.009) + vec2(-TIME * 0.035, TIME * 0.008) * motion_strength;
	float cloud = noise(p) * 0.65 + noise(p * 2.1 + 7.0) * 0.35;
	float ground = smoothstep(220.0, 720.0, world.y);
	float ribbons = 0.35 + 0.65 * smoothstep(0.38, 0.76, cloud);
	COLOR = vec4(fog_tint.rgb, ribbons * ground * density);
}
