class_name VisualTheme
extends Resource

## Presentation-only bundle. Gameplay receives this resource but never needs
## to know which texture or palette produced it.
@export var key := "default"
@export var background: Texture2D
@export var background_dark: Texture2D
@export var background_portrait: Texture2D
@export var background_dark_portrait: Texture2D
@export var map_background: Texture2D
@export var tiles: TileVisualSet
