class_name TileVisualSet
extends Resource

@export var normal_color := Color("#1c2d22")
@export var border_color := Color("#4d7057")
@export var glyph_color := Color("#f4f1de")
@export var selected_color := Color(1.0, 1.0, 1.0, 0.24)
@export var found_color := Color("#74c365")
@export var hover_scale := 1.04
@export var selected_scale := 1.22
@export var found_scale := 1.10
@export var found_stagger_seconds := 0.04
@export var corner_radius := 9
@export var border_width := 1
@export var glyph_outline_color := Color(0, 0, 0, 0.45)
@export var artwork_key := ""
var _artwork_cache: Dictionary = {}

const ALT_BASE_ATLAS_SIZE := Vector2(2103.0, 596.0)
const ALT_BASE_CELL_SIZE := Vector2(111.0, 116.0)
const ALT_BASE_STATE_ORIGINS := {
	"normal": Vector2(8.0, 6.0),
	"target": Vector2(719.0, 6.0),
	"bonus": Vector2(1428.0, 6.0),
}

static func _build_letter_atlas(atlas: Texture2D, letter: String, cell_size: Vector2, origin: Vector2, filter_clip: bool) -> AtlasTexture:
	var index := "ABCDEFGHIJKLMNOPQRSTUVWXYZ".find(letter.to_upper())
	if index < 0:
		index = 26
	var row := floori(float(index) / 6.0)
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.filter_clip = filter_clip
	texture.region = Rect2(origin + Vector2(index % 6, row) * cell_size, cell_size)
	return texture

func letter_texture(letter: String, pixel_scale: float = 1.0, state: String = "normal") -> Texture2D:
	if artwork_key.is_empty():
		return null
	var normalized_state := state if ALT_BASE_STATE_ORIGINS.has(state) else "normal"
	var desired_tier := clampi(int(ceil(pixel_scale)), 1, 3)
	var alternate_tier := _resolve_existing_tier("res://assets/tiles/%s/letters-alt-%%dx.png" % artwork_key, desired_tier)
	var alternate_path := ""
	if alternate_tier > 0:
		alternate_path = "res://assets/tiles/%s/letters-alt-%dx.png" % [artwork_key, alternate_tier]
	elif normalized_state in ["target", "bonus"]:
		alternate_tier = _resolve_existing_tier("res://assets/tiles/glowing-grove/letters-alt-%dx.png", desired_tier)
		if alternate_tier > 0:
			alternate_path = "res://assets/tiles/glowing-grove/letters-alt-%dx.png" % alternate_tier
	if alternate_path != "":
		var alternate_cache_key := "alt:%d:%s:%s" % [alternate_tier, normalized_state, letter]
		if _artwork_cache.has(alternate_cache_key):
			return _artwork_cache[alternate_cache_key]
		var alternate_atlas := load(alternate_path) as Texture2D
		var alternate_scale := Vector2(alternate_atlas.get_size()) / ALT_BASE_ATLAS_SIZE
		var alternate_cell_size := ALT_BASE_CELL_SIZE * alternate_scale
		var alternate_origin: Vector2 = ALT_BASE_STATE_ORIGINS[normalized_state] * alternate_scale
		var alternate_texture := _build_letter_atlas(alternate_atlas, letter, alternate_cell_size, alternate_origin, true)
		_artwork_cache[alternate_cache_key] = alternate_texture
		return alternate_texture
	var tier := _resolve_existing_tier("res://assets/tiles/%s/letters-%%dx.png" % artwork_key, desired_tier)
	if tier <= 0:
		return null
	var cache_key := "%d:%s" % [tier, letter]
	if _artwork_cache.has(cache_key):
		return _artwork_cache[cache_key]
	var path := "res://assets/tiles/%s/letters-%dx.png" % [artwork_key, tier]
	var atlas := load(path) as Texture2D
	var cell_size := Vector2(atlas.get_size()) / Vector2(6, 5)
	var texture := _build_letter_atlas(atlas, letter, cell_size, Vector2.ZERO, false)
	_artwork_cache[cache_key] = texture
	return texture

## Mirrors JourneyArtResolution.select_path(): prefer desired_tier or higher,
## otherwise fall back down to 1x so Web/slim exports without -2x/-3x sheets
## still render the authored yellow/themed tile artwork.
static func _resolve_existing_tier(path_template: String, desired_tier: int) -> int:
	for candidate_tier in range(desired_tier, 4):
		if ResourceLoader.exists(path_template % candidate_tier):
			return candidate_tier
	for candidate_tier in range(desired_tier - 1, 0, -1):
		if ResourceLoader.exists(path_template % candidate_tier):
			return candidate_tier
	return 0
