// Included inside fragment(): built-in TEXTURE remains in fragment scope.
	vec4 original = texture(TEXTURE, UV);
	vec4 blurred = vec4(0.0);
	float low_alpha = original.a;
	float high_alpha = original.a;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec4 sample_color = texture(TEXTURE, UV + vec2(float(x), float(y)) * edge_softness_uv);
			float weight = (x == 0 ? 2.0 : 1.0) * (y == 0 ? 2.0 : 1.0);
			blurred += vec4(sample_color.rgb * sample_color.a, sample_color.a) * weight;
			low_alpha = min(low_alpha, sample_color.a);
			high_alpha = max(high_alpha, sample_color.a);
		}
	}
	blurred /= 16.0;
	// Only soften neighborhoods containing a transparency boundary.
	float edge = smoothstep(0.01, 0.20, high_alpha - low_alpha);
	vec4 edge_art = mix(vec4(original.rgb * original.a, original.a), blurred, edge);
	edge_art.rgb /= max(edge_art.a, 0.0001);
