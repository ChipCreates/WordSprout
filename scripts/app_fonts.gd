class_name AppFonts
extends RefCounted

## Ported from the original WordSprout's src/App.css font stack:
##   --font-headline: 'Quicksand'    (level titles, word cards, primary buttons)
##   --font-body:     'Work Sans'    (status copy, secondary buttons)
##   --font-grid:     'Space Grotesk' (the letter-grid glyphs, GameCanvas.tsx)
## All three ship as variable fonts, so any weight on the "wght" axis is
## available without bundling multiple static files.

const HEADLINE_PATH := "res://assets/fonts/Quicksand-Variable.ttf"
const BODY_PATH := "res://assets/fonts/WorkSans-Variable.ttf"
const GRID_PATH := "res://assets/fonts/SpaceGrotesk-Variable.ttf"

static var _base_cache: Dictionary = {}
static var _variation_cache: Dictionary = {}

static func _base(path: String) -> Font:
	if not _base_cache.has(path):
		_base_cache[path] = load(path)
	return _base_cache[path]

static func _variation(path: String, weight: int) -> Font:
	var key := "%s:%d" % [path, weight]
	if _variation_cache.has(key):
		return _variation_cache[key]
	var variation := FontVariation.new()
	variation.base_font = _base(path)
	variation.variation_opentype = {"wght": float(weight)}
	_variation_cache[key] = variation
	return variation

static func headline(weight: int = 700) -> Font:
	return _variation(HEADLINE_PATH, weight)

static func body(weight: int = 400) -> Font:
	return _variation(BODY_PATH, weight)

static func grid(weight: int = 700) -> Font:
	return _variation(GRID_PATH, weight)
