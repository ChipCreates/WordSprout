shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur_lod : hint_range(0.0, 3.0, 0.05) = 1.25;
// StyleBoxFlat has no soft inner-shadow primitive, so it's faked here: darken
// pixels within `inner_shadow_width` px of the panel's edge, fading smoothly
// inward (an inset drop shadow, CSS box-shadow-inset style). panel_size must
// be kept in sync with the node's actual pixel size (see GlassBlur.apply).
uniform vec2 panel_size = vec2(200.0, 100.0);
uniform float inner_shadow_width : hint_range(0.0, 60.0, 0.5) = 0.0;
uniform vec4 inner_shadow_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);

void fragment() {
	// StyleBoxFlat supplies its tint and opacity through COLOR. Composite that
	// tint over a softly mip-blurred copy of the already-rendered background.
	// Children are separate CanvasItems, so their text and artwork stay sharp.
	vec4 panel = COLOR;
	if (inner_shadow_width > 0.0) {
		vec2 local_px = UV * panel_size;
		vec2 edge_dist = min(local_px, panel_size - local_px);
		float dist = min(edge_dist.x, edge_dist.y);
		float shadow_factor = 1.0 - smoothstep(0.0, inner_shadow_width, dist);
		panel.rgb = mix(panel.rgb, inner_shadow_color.rgb, shadow_factor * inner_shadow_color.a);
	}
	vec3 behind = textureLod(screen_texture, SCREEN_UV, blur_lod).rgb;
	// Keep the frosted blur strictly inside the opaque panel body (alpha >= 0.75)
	// so StyleBoxFlat's soft outer shadow (low alpha) and anti-aliased rounded
	// corners composite with real transparency instead of turning into a hard,
	// opaque blurred rectangle.
	float blur_mask = smoothstep(0.5, 0.75, panel.a);
	vec3 blurred = mix(behind, panel.rgb, panel.a);
	COLOR = mix(panel, vec4(blurred, 1.0), blur_mask);
}
