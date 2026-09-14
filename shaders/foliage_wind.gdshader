shader_type canvas_item;

uniform float phase : hint_range(0.0, 8.0) = 0.0;
uniform float anchor_y : hint_range(0.0, 1.0) = 1.0;
uniform float motion_strength : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	float flex = abs(UV.y - anchor_y);
	float gust = sin(TIME * 0.72 + phase + UV.y * 2.8) * 7.0;
	float leaf_flutter = sin(TIME * 1.37 + phase * 1.9 + UV.x * 8.0) * 2.2;
	VERTEX.x += (gust * flex * flex + leaf_flutter * flex) * motion_strength;
	VERTEX.y += sin(TIME * 0.51 + phase + UV.x * 3.0) * 1.5 * flex * motion_strength;
}

void fragment() {
	COLOR = texture(TEXTURE, UV) * COLOR;
}
