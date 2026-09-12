class_name CategoryThemes
extends RefCounted

## Ported from the original WordSprout's src/categoryThemes.ts. Categories
## map to one of three background moods -- nature, mystical, or a unified
## neutral default -- rather than one piece of art per category (113
## categories, not practical to hand-curate per-category art for). Returns
## paths into the already-migrated assets/backgrounds/ art.

## NOTE: these 3 light-mode backgrounds are named .jpg here even though the
## original WordSprout repo ships them as (mislabeled) .png -- their actual
## byte content is JPEG; Godot's importer picks by extension and strictly
## validates content, unlike a browser's tolerant content-sniffing, so the
## mismatched original extension imports as a permanently invalid resource.
## Fixed at the file level (renamed on copy into this project), not patched
## around here.
const NATURE_BACKGROUND := "res://assets/backgrounds/bg_nature.jpg"
const NATURE_BACKGROUND_DARK := "res://assets/backgrounds/bg_dark_nature.png"
const MYSTICAL_BACKGROUND := "res://assets/backgrounds/bg_mystical.jpg"
const MYSTICAL_BACKGROUND_DARK := "res://assets/backgrounds/bg_dark_mystical.png"
const DEFAULT_BACKGROUND := "res://assets/backgrounds/parchment-texture.jpg"
const DEFAULT_BACKGROUND_DARK := "res://assets/backgrounds/bg_dark_default.png"

const NATURE_CATEGORIES: Array[String] = [
	"Animals", "Gardening", "Ocean Life", "Nature", "Fruits",
	"Geology/Minerals", "Mycology (Fungi)", "Weather", "Insects",
]
const MYSTICAL_CATEGORIES: Array[String] = [
	"Astrology/Zodiac", "Cryptic/Obscure Adjectives", "Philosophy",
	"Space & Astronomy", "Emotions", "Mythical Creatures", "Horror Themes",
]

## Returns {"background": String, "background_dark": String} -- resource
## paths, ready for `load()`.
static func get_theme_for_category(category_name: String) -> Dictionary:
	if NATURE_CATEGORIES.has(category_name):
		return { "background": NATURE_BACKGROUND, "background_dark": NATURE_BACKGROUND_DARK }
	if MYSTICAL_CATEGORIES.has(category_name):
		return { "background": MYSTICAL_BACKGROUND, "background_dark": MYSTICAL_BACKGROUND_DARK }
	return { "background": DEFAULT_BACKGROUND, "background_dark": DEFAULT_BACKGROUND_DARK }
