shader_type canvas_item;
render_mode unshaded;

uniform vec2 world_origin = vec2(0.0);
uniform vec2 world_extent = vec2(1152.0, 768.0);
uniform float intensity = 0.0;

float drops(vec2 world, float scale, float speed, float offset) {
	vec2 p = world * vec2(0.065, 0.012) * scale;
	p.x += p.y * 0.2;
	float lane = floor(p.x);
	float seed = fract(sin(lane * 127.1 + offset) * 43758.5453);
	float fall = fract(p.y - TIME * (2.2 + seed) * speed + seed * 13.0);
	float streak = 1.0 - smoothstep(0.02, 0.085, abs(fract(p.x) - 0.5));
	streak *= smoothstep(0.64, 0.72, fall) * (1.0 - smoothstep(0.93, 1.0, fall));
	return streak * step(0.3, seed);
}
void fragment() {
	vec2 world = world_origin + UV * world_extent;
	float far_rain = drops(world, 1.5, 0.8, 3.1) * 0.45;
	float near_rain = drops(world, 0.85, 1.15, 8.7);
	COLOR = vec4(0.8, 0.93, 1.0, min(1.0, far_rain + near_rain) * intensity * 0.62);
}
