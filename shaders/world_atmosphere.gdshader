shader_type canvas_item;

uniform vec4 region_tint : source_color = vec4(1.0);
uniform float motion_strength : hint_range(0.0, 1.0) = 1.0;
uniform float seam_width : hint_range(0.0, 0.2) = 0.0;

void fragment() {
	vec2 uv = UV;
	// Terrain stays registered to its native paths. Animate separate vegetation
	// and atmosphere, never distort the painted trail or the panorama boundary.
	vec4 tex = texture(TEXTURE, uv);
	float luminance = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	tex.rgb = mix(vec3(luminance), tex.rgb, 1.08);
	tex.rgb *= region_tint.rgb;
	// Screen-level shading already lives in the scene. Per-panel vignettes
	// repeat dark columns at every join and cannot form a continuous panorama.
	float breathe = (0.018 + 0.012 * sin(TIME * 0.55 + uv.x * 5.0)) * motion_strength;
	tex.rgb += region_tint.rgb * breathe;
	float seam_alpha = seam_width <= 0.0 ? 1.0 : smoothstep(0.0, seam_width, uv.x);
	COLOR = vec4(tex.rgb, tex.a * seam_alpha);
}
