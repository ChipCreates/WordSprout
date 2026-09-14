shader_type canvas_item;
render_mode unshaded;

// Clocked by the owning node's AnimationPlayer; no implicit TIME animation.
uniform int effect_kind = 0; // Water, vine, sky cloud.
uniform float phase = 0.0;
uniform float strength = 0.85;
uniform vec2 world_size = vec2(1217.666667, 768.0);
uniform vec2 flow_direction = vec2(0.0, 1.0);
uniform vec2 drift_world = vec2(48.0, 0.0);
uniform vec2 sway_world = vec2(5.0, 0.0);
uniform vec4 shape_bounds = vec4(0.0, 0.0, 1.0, 1.0);
uniform int point_count = 0;
uniform vec2 shape_points[32];
varying vec2 painted_position;
varying vec4 painted_tint;

void vertex() {
	painted_position = VERTEX;
	painted_tint = COLOR;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	float edge_distance = 10000.0;
	for (int i = 0; i < 32; i++) {
		if (i >= point_count) { break; }
		int next = i + 1;
		if (next == point_count) { next = 0; }
		vec2 a = shape_points[i];
		vec2 segment = shape_points[next] - a;
		float along = clamp(dot(painted_position - a, segment) / max(dot(segment, segment), 0.001), 0.0, 1.0);
		edge_distance = min(edge_distance, length(painted_position - a - segment * along));
	}
	float feather = smoothstep(0.0, effect_kind == 2 ? 14.0 : 3.0, edge_distance);
	vec4 moving = base;
	if (effect_kind == 0) {
		vec2 direction = normalize(flow_direction);
		float downstream = dot(painted_position, direction) / 42.0;
		float across = dot(painted_position, vec2(direction.y, -direction.x));
		float lane = sin(across * 0.29) + sin(across * 0.71) * 0.35;
		float current = downstream - phase;
		float ripple = sin(current * 6.283185 + lane);
		float fine = sin((downstream * 3.0 - phase * 3.0) * 6.283185 + lane * 2.0);
		vec2 bend = vec2(direction.y, -direction.x) * ripple * 1.2 + direction * fine * 1.8;
		vec4 refracted = texture(TEXTURE, UV + bend / world_size);
		float cool_water = smoothstep(-0.03, 0.10, base.b - base.r);
		float white_water = smoothstep(0.62, 0.92, min(base.r, min(base.g, base.b)));
		float water = max(cool_water, white_water);
		float streak = pow(max(0.0, ripple * 0.65 + fine * 0.35), 3.0);
		moving.rgb = mix(base.rgb, refracted.rgb * (0.94 + ripple * 0.055) + vec3(0.10, 0.17, 0.21) * streak, water);
	} else if (effect_kind == 1) {
		float flex = clamp((painted_position.y - shape_bounds.y) / max(shape_bounds.w, 1.0), 0.0, 1.0);
		float swing = sin(phase * 6.283185 + flex * 0.65) * flex * flex;
		moving = texture(TEXTURE, UV - sway_world * swing / world_size);
	} else {
		// Two overlapping drift passes conceal the wrap without reversing wind.
		float second_phase = fract(phase + 0.5);
		float first_weight = 1.0 - abs(phase * 2.0 - 1.0);
		vec4 first = texture(TEXTURE, UV - drift_world * phase / world_size);
		vec4 second = texture(TEXTURE, UV - drift_world * second_phase / world_size);
		float sky = max(smoothstep(0.0, 0.08, base.b - base.g), smoothstep(0.55, 0.75, min(base.r, base.g)));
		moving = mix(base, mix(second, first, first_weight), sky);
	}
	COLOR = vec4(mix(base.rgb, moving.rgb, strength * feather), base.a) * painted_tint;
}
