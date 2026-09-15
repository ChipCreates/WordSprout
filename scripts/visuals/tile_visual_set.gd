class_name TileVisualSet
extends Resource

@export var normal_color := Color("#1c2d22")
@export var border_color := Color("#4d7057")
@export var glyph_color := Color("#f4f1de")
@export var selected_color := Color(1.0, 1.0, 1.0, 0.24)
@export var found_color := Color("#74c365")
@export var hover_scale := 1.04
@export var found_scale := 1.10
@export var found_stagger_seconds := 0.04
@export var corner_radius := 9
@export var border_width := 1
@export var glyph_outline_color := Color(0, 0, 0, 0.45)
@export var artwork_key := ""
var _artwork_cache: Dictionary = {}

func letter_texture(letter: String, pixel_scale: float = 1.0) -> Texture2D:
	if artwork_key.is_empty():
		return null
	var tier := clampi(int(ceil(pixel_scale)), 1, 3)
	var cache_key := "%d:%s" % [tier, letter]
	if _artwork_cache.has(cache_key):
		return _artwork_cache[cache_key]
	var path := "res://assets/tiles/%s/letters-%dx.png" % [artwork_key, tier]
	if not ResourceLoader.exists(path):
		return null
	var atlas := load(path) as Texture2D
	var index := "ABCDEFGHIJKLMNOPQRSTUVWXYZ".find(letter.to_upper())
	if index < 0:
		index = 26
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	var cell_size := Vector2(atlas.get_size()) / Vector2(6, 5)
	var atlas_row := floori(float(index) / 6.0)
	texture.region = Rect2(Vector2(index % 6, atlas_row) * cell_size, cell_size)
	_artwork_cache[cache_key] = texture
	return texture
