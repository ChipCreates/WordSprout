@tool
class_name JourneyPaintedMotion
extends Node2D

## A traced piece of panorama artwork, driven by an ordinary AnimationPlayer.
## Edit Surface.polygon and the player's cycle track in the saved scene.

@export_file("*.png") var source_art := ""
@export_enum("Waterfall", "Vine", "Cloud") var effect_kind := 0
@export_range(0.0, 1.0) var strength := 0.85
@export var flow_direction := Vector2.DOWN
@export var drift_world := Vector2(48.0, 0.0)
@export var sway_world := Vector2(5.0, 0.0)
@export var water_tint := Color(0.10, 0.17, 0.21)
@export_range(0.0, 1.0) var phase := 0.0:
	set(value):
		phase = value
		if is_node_ready():
			($Surface.material as ShaderMaterial).set_shader_parameter("phase", phase)

var _last_polygon := PackedVector2Array()
var _last_texture: Texture2D
var _last_source := ""
var _last_effect_kind := -1
var _last_strength := -1.0
var _last_flow_direction := Vector2.ZERO
var _last_drift_world := Vector2.ZERO
var _last_sway_world := Vector2.ZERO
var _last_water_tint := Color()
var _constant_shader_params_synced := false

func _ready() -> void:
	_sync_geometry()
	if Engine.is_editor_hint():
		_set_editor_texture()

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_set_editor_texture()
	if Engine.is_editor_hint() or is_visible_in_tree():
		_sync_geometry()

func _set_editor_texture() -> void:
	if source_art != _last_source:
		_last_source = source_art
		$Surface.texture = load(source_art) as Texture2D if not source_art.is_empty() else null

func set_source_texture(texture: Texture2D) -> void:
	$Surface.texture = texture
	_sync_geometry()

func _sync_geometry() -> void:
	var surface := $Surface as Polygon2D
	var effect_material := surface.material as ShaderMaterial
	# These rarely change after authoring, unlike phase below (which animates
	# continuously via the "cycle" track), so only push them when they actually differ.
	if not _constant_shader_params_synced or effect_kind != _last_effect_kind:
		effect_material.set_shader_parameter("effect_kind", effect_kind)
		_last_effect_kind = effect_kind
	if not _constant_shader_params_synced or strength != _last_strength:
		effect_material.set_shader_parameter("strength", strength)
		_last_strength = strength
	effect_material.set_shader_parameter("phase", phase)
	if not _constant_shader_params_synced or flow_direction != _last_flow_direction:
		effect_material.set_shader_parameter("flow_direction", flow_direction)
		_last_flow_direction = flow_direction
	if not _constant_shader_params_synced or drift_world != _last_drift_world:
		effect_material.set_shader_parameter("drift_world", drift_world)
		_last_drift_world = drift_world
	if not _constant_shader_params_synced or sway_world != _last_sway_world:
		effect_material.set_shader_parameter("sway_world", sway_world)
		_last_sway_world = sway_world
	if not _constant_shader_params_synced or water_tint != _last_water_tint:
		effect_material.set_shader_parameter("water_tint", Vector3(water_tint.r, water_tint.g, water_tint.b))
		_last_water_tint = water_tint
	_constant_shader_params_synced = true
	if surface.polygon == _last_polygon and surface.texture == _last_texture:
		return
	_last_polygon = surface.polygon
	_last_texture = surface.texture
	var points := PackedVector2Array(surface.polygon)
	if points.is_empty():
		return
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	effect_material.set_shader_parameter("shape_bounds", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
	effect_material.set_shader_parameter("point_count", mini(32, points.size()))
	points.resize(32)
	effect_material.set_shader_parameter("shape_points", points)
	if surface.texture != null:
		var uv := PackedVector2Array()
		for point in surface.polygon:
			uv.append(point / JourneyPanorama.SIZE * Vector2(surface.texture.get_size()))
		surface.uv = uv
