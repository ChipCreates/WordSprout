shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur_lod : hint_range(0.0, 3.0, 0.05) = 1.25;

void fragment() {
	// StyleBoxFlat supplies its tint and opacity through COLOR. Composite that
	// tint over a softly mip-blurred copy of the already-rendered background.
	// Children are separate CanvasItems, so their text and artwork stay sharp.
	vec4 panel = COLOR;
	vec3 behind = textureLod(screen_texture, SCREEN_UV, blur_lod).rgb;
	COLOR = vec4(mix(behind, panel.rgb, panel.a), 1.0);
}
