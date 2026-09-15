shader_type canvas_item;

// Ported from the original WordSprout's .ws-coachmark-spotlight CSS: a giant
// box-shadow spread dims everything outside a rounded-rect "hole" around the
// anchor, with a pulsing green glow ring at the hole's edge. Godot has no
// box-shadow, so this reproduces the same look with a rounded-rect SDF.

uniform vec4 hole_rect = vec4(0.0, 0.0, 0.0, 0.0); // x, y, w, h in pixels
uniform vec2 viewport_size = vec2(1.0, 1.0);
uniform float corner_radius = 14.0;
uniform float dim_alpha = 0.35;
uniform float ring_strength = 0.6; // animated 0.45..0.85 by coachmark_layer.gd

float sd_round_rect(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void fragment() {
	vec2 pixel = UV * viewport_size;
	vec2 center = hole_rect.xy + hole_rect.zw * 0.5;
	vec2 half_size = hole_rect.zw * 0.5;
	float d = sd_round_rect(pixel - center, half_size, corner_radius);

	vec3 base = vec3(0.016, 0.059, 0.039);
	vec3 glow_color = vec3(0.0, 0.894, 0.475);

	float outside = smoothstep(-1.0, 1.0, d);
	float ring = exp(-abs(d) / 8.0) * ring_strength;

	vec3 col = mix(base, glow_color, clamp(ring * 2.0, 0.0, 1.0));
	float alpha = clamp(dim_alpha * outside + ring * 0.9, 0.0, 1.0);
	COLOR = vec4(col, alpha);
}
