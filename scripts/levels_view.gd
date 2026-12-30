extends Control

## Camera-driven illustrated world map. Region data remains authoritative in
## Regions; this scene owns only world composition and presentation.

signal level_selected(level: int)
signal header_context_changed(context: Dictionary)

const REGION_SIZE := JourneyPanorama.SIZE
const PANEL_OVERLAP := 0.0
const PANEL_STEP := REGION_SIZE.x
const PAN_SPEED := 118.0
const LEVEL_COMPLETE_SEEDS := 50
const LOCAL_SHOWERS := {3: 0.16, 8: 0.32}
const PANEL_ART := [
	"res://assets/backgrounds/levels/panorama/Slice-01-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-02-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-03-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-04-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-05-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-06-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-07-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-08-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-09-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-10-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-11-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-12-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-13-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-14-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-15-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-16-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-17-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-18-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-19-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-20-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-21-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-22-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-23-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-24-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-25-1x.png",
	"res://assets/backgrounds/levels/panorama/Slice-26-1x.png",
]
const PANEL_REGION_INDEX := JourneyPanorama.REGION_INDEX
const SCENERY_CHAPTERS := {
	20: ["The Luminous Beyond", "Follow the glow into a world of living light."],
	21: ["The Luminous Beyond", "Follow the glow into a world of living light."],
	22: ["The Luminous Beyond", "Follow the glow into a world of living light."],
	23: ["The Luminous Beyond", "Follow the glow into a world of living light."],
	24: ["The Returning Dawn", "Every ending holds a new beginning."],
	25: ["The Returning Dawn", "Every ending holds a new beginning."],
}

const REGION_TINTS := [
	Color("#f0ffd8"), Color("#e5fff5"), Color("#ffe4ff"),
	Color("#c9e8ff"), Color("#eef4ff"), Color("#fff0d0"),
]

@onready var world_viewport: SubViewport = $WorldFrame/WorldViewport
@onready var far_layer: Parallax2D = $WorldFrame/WorldViewport/World/FarParallax
@onready var region_layer: Node2D = $WorldFrame/WorldViewport/World/Regions
@onready var transition_layer: Node2D = $WorldFrame/WorldViewport/World/Transitions
@onready var path_authoring: Node2D = $WorldFrame/WorldViewport/World/PathAuthoring
@onready var route_layer: Node2D = $WorldFrame/WorldViewport/World/Route
@onready var node_layer: Node2D = $WorldFrame/WorldViewport/World/LevelNodes
@onready var atmosphere_layer: Node2D = $WorldFrame/WorldViewport/World/Atmosphere
@onready var mid_vegetation_layer: Parallax2D = $WorldFrame/WorldViewport/World/MidVegetationParallax
@onready var near_vegetation_layer: Parallax2D = $WorldFrame/WorldViewport/World/NearVegetationParallax
@onready var foreground_layer: Parallax2D = $WorldFrame/WorldViewport/World/ForegroundParallax
@onready var camera: Camera2D = $WorldFrame/WorldViewport/World/Camera
@onready var region_title: Label = $TitleBlock/RegionTitle
@onready var region_tagline: Label = $TitleBlock/RegionTagline
@onready var frontier_button: Button = $FrontierButton
@onready var detail_eyebrow: Label = $DetailPanel/DetailMargin/DetailBody/DetailEyebrow
@onready var detail_title: Label = $DetailPanel/DetailMargin/DetailBody/DetailTitle
@onready var detail_region: Label = $DetailPanel/DetailMargin/DetailBody/DetailRegion
@onready var play_button: Button = $DetailPanel/DetailMargin/DetailBody/PlayButton

var _highest_unlocked := 1
var _completed: Array = []
var _selected_level := 1
var _level_positions: Dictionary = {}
var _dragging := false
var _drag_origin := Vector2.ZERO
var _camera_origin := Vector2.ZERO
var _world_width := REGION_SIZE.x
var _current_region_index := -1
var _fog: Sprite2D
var _rain: Sprite2D
var _rain_intensity := 0.0
var _lantern_lights: Array[PointLight2D] = []
var _weather_time := 0.0
var _summit_peeking_rock: Sprite2D
var _grounded_parallax_sprites: Array[Sprite2D] = []
var _art_base_cache: Dictionary = {}
var _autumn_leaves: Array[Node2D] = []
var _leaf_visibility := 0.0
var _region_backgrounds: Array[Sprite2D] = []
var _current_panel_index := -1
var _last_level := 130
var _panel_count := 26
var _depth_layers: JourneyParallax
var _background_motion: JourneyBackgroundMotion

func _ready() -> void:
	clip_contents = true
	set_process(false)
	$TopShade.hide()
	$TitleBlock.hide()
	frontier_button.hide()
	resized.connect(_on_resized)
	frontier_button.pressed.connect(_return_to_frontier)
	play_button.pressed.connect(_play_selected)
	visibility_changed.connect(_on_visibility_changed)
	_build_world()
	await get_tree().process_frame
	_on_resized()
	_arrive_at_frontier()
	header_context_changed.emit(get_header_context())
	_on_visibility_changed()

func _on_visibility_changed() -> void:
	# This tab's atmosphere/parallax/weather upkeep in _process is only
	# meaningful while the tab is actually on screen -- stop paying for it
	# while another tab is showing, same as board_tile.gd's set_process gate.
	set_process(is_visible_in_tree())

func get_header_context() -> Dictionary:
	var region: Dictionary = Regions.REGIONS[_current_region_index] if _current_region_index >= 0 else Regions.region_for_level(_selected_level)
	return {
		"title": str(region.get("name", "LEVELS")).to_upper(),
		"subtitle": str(region.get("tagline", "Your woodland journey")),
		"progress": "Frontier %d · Selected Level %d" % [_highest_unlocked, _selected_level],
		"action_text": "Find Frontier",
		"action_tooltip": "Return to the current frontier level.",
	}

func activate_context_action() -> void:
	_return_to_frontier()

func _build_world() -> void:
	_highest_unlocked = int(GameState.data.get("highest_unlocked_level", 1))
	_completed = GameState.data.get("completed_levels", []).duplicate()
	_selected_level = _highest_unlocked
	_last_level = maxi(130, _highest_unlocked + 5)
	var loops := int(ceil(float(_last_level) / JourneyPanorama.LEVELS_PER_LOOP))
	_panel_count = JourneyPanorama.PANEL_COUNT * loops
	_world_width = PANEL_STEP * _panel_count
	JourneyPanorama.build_paths(path_authoring, loops)
	_build_regions()
	_build_route_and_nodes()
	_build_atmosphere()
	_build_weather()
	_update_detail()

func _rebuild() -> void:
	var next_unlocked := int(GameState.data.get("highest_unlocked_level", 1))
	var next_completed: Array = GameState.data.get("completed_levels", [])
	if _highest_unlocked == next_unlocked and _completed == next_completed:
		return
	var next_last := maxi(130, next_unlocked + 5)
	var next_loops := int(ceil(float(next_last) / JourneyPanorama.LEVELS_PER_LOOP))
	var next_panel_count := JourneyPanorama.PANEL_COUNT * next_loops
	# Fast path: progressing within the existing panorama only needs the route
	# and level nodes refreshed. Avoid tearing down and re-uploading all 26
	# panorama slices and shaders on tab switch (which stalls single-threaded Web).
	if next_panel_count == _panel_count and not _region_backgrounds.is_empty():
		_highest_unlocked = next_unlocked
		_completed = next_completed.duplicate()
		_selected_level = _highest_unlocked
		_last_level = next_last
		for layer in [route_layer, node_layer]:
			for child in layer.get_children():
				layer.remove_child(child)
				child.queue_free()
		_build_route_and_nodes()
		_update_detail()
		_arrive_at_frontier()
		return
	for layer in [far_layer, region_layer, transition_layer, route_layer, node_layer, atmosphere_layer, mid_vegetation_layer, near_vegetation_layer, foreground_layer]:
		for child in layer.get_children():
			layer.remove_child(child)
			child.queue_free()
	_region_backgrounds.clear()
	_autumn_leaves.clear()
	_lantern_lights.clear()
	_grounded_parallax_sprites.clear()
	_current_panel_index = -1
	_build_world()
	_on_resized()
	_arrive_at_frontier()

func _build_weather() -> void:
	var white := GradientTexture2D.new()
	white.width = 2
	white.height = 2
	white.gradient = Gradient.new()
	white.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE])
	for shader_path in ["res://shaders/journey_fog.gdshader", "res://shaders/journey_rain.gdshader"]:
		var overlay := Sprite2D.new()
		overlay.texture = white
		var effect_material := ShaderMaterial.new()
		effect_material.shader = load(shader_path) as Shader
		overlay.material = effect_material
		atmosphere_layer.add_child(overlay)
		if shader_path.contains("fog"):
			_fog = overlay
		else:
			_rain = overlay
			_rain.z_index = 5
	_build_autumn_leaves()

func _build_autumn_leaves() -> void:
	var silhouettes := [
		PackedVector2Array([Vector2(0,-1), Vector2(0.65,-0.45), Vector2(0.5,0.35), Vector2(0,1), Vector2(-0.5,0.35), Vector2(-0.65,-0.45)]),
		PackedVector2Array([Vector2(0,-1), Vector2(0.25,-0.45), Vector2(0.8,-0.65), Vector2(0.55,-0.1), Vector2(1,0.15), Vector2(0.4,0.45), Vector2(0,1), Vector2(-0.4,0.45), Vector2(-1,0.15), Vector2(-0.55,-0.1), Vector2(-0.8,-0.65), Vector2(-0.25,-0.45)]),
		PackedVector2Array([Vector2(0,-1), Vector2(0.4,-0.6), Vector2(0.55,0.0), Vector2(0.25,0.6), Vector2(0,1), Vector2(-0.3,0.45), Vector2(-0.45,-0.2)]),
	]
	for index in range(9):
		var leaf := Node2D.new()
		leaf.name = "BeyondWindLeaf_%d" % index
		leaf.z_index = 6
		var body := Polygon2D.new()
		body.polygon = silhouettes[index % 3]
		body.color = [Color("#f5a439"), Color("#dd6f22"), Color("#ca4829")][index % 3]
		var effect_material := ShaderMaterial.new()
		effect_material.shader = load("res://shaders/lantern_glass.gdshader") as Shader
		body.material = effect_material
		leaf.add_child(body)
		var vein := Line2D.new()
		vein.points = PackedVector2Array([Vector2(0,-0.65), Vector2(0,0.9)])
		vein.width = 0.09
		vein.default_color = Color("#8d471d")
		vein.material = effect_material
		leaf.add_child(vein)
		atmosphere_layer.add_child(leaf)
		_autumn_leaves.append(leaf)

func _process(delta: float) -> void:
	if _fog == null or world_viewport.size.x < 2:
		return
	var reduced := bool(GameState.data.get("reduced_motion", false))
	var effects := bool(GameState.data.get("particles_enabled", true))
	if not reduced:
		_weather_time += delta
	for index in range(_lantern_lights.size()):
		_lantern_lights[index].energy = 0.7 + (sin(_weather_time * 2.1 + index * 1.7) * 0.035 + sin(_weather_time * 4.3 + index) * 0.018 if not reduced else 0.0)
	for child in atmosphere_layer.get_children():
		if child is GPUParticles2D:
			child.emitting = effects and not reduced and absf(child.position.x - camera.position.x) < 2000.0
	_refresh_backgrounds()
	if _background_motion != null:
		_background_motion.update_view(_region_backgrounds, reduced, effects)
	var center := camera.get_screen_center_position()
	var extent := Vector2(world_viewport.size) / camera.zoom
	if _depth_layers != null:
		_depth_layers.update_view(center, extent, maxf(1.0, camera.zoom.x * REGION_SIZE.y / 1536.0), reduced, effects, delta)
	for sprite in _grounded_parallax_sprites:
		var layer := sprite.get_parent() as Parallax2D
		var painted_base: float = sprite.get_meta("painted_base")
		var root_depth: float = sprite.get_meta("root_depth")
		sprite.position.y = center.y + extent.y * 0.5 - painted_base + root_depth + center.y * (layer.scroll_scale.y - 1.0)
	if _summit_peeking_rock != null:
		var rock_layer := _summit_peeking_rock.get_parent() as Parallax2D
		var top_padding := 28.0
		var peak_to_center := (_summit_peeking_rock.texture.get_height() * 0.5 - top_padding) * _summit_peeking_rock.scale.y
		_summit_peeking_rock.position.y = center.y + extent.y * 0.5 + peak_to_center - 45.0 + center.y * (rock_layer.scroll_scale.y - 1.0)
	var region_index := clampi(_current_region_index, 0, 5)
	_leaf_visibility = move_toward(_leaf_visibility, 0.85 if _current_panel_index in [17, 18, 19, 20] and effects and not reduced else 0.0, delta * 0.8)
	for index in range(_autumn_leaves.size()):
		var leaf := _autumn_leaves[index]
		var phase := float(index) * 2.37
		var progress := fposmod(_weather_time * (28.0 + index * 3.0) + index * 151.0, extent.x + 60.0)
		var height := fposmod(index * 0.127 + _weather_time * 0.013, 1.0)
		leaf.position = center - extent * 0.5 + Vector2(progress - 30.0, 100.0 + height * maxf(50.0, extent.y - 180.0) + sin(_weather_time * 0.8 + phase) * 14.0)
		leaf.rotation = phase + _weather_time * 0.45 + sin(_weather_time * 1.1 + phase) * 0.4
		var radius := 4.0 + float(index % 4)
		leaf.scale = Vector2(radius * (0.45 + abs(sin(_weather_time * 1.4 + phase)) * 0.55), radius)
		leaf.modulate.a = _leaf_visibility
	# Brief local showers rather than rain throughout whole biomes.
	var target_rain: float = LOCAL_SHOWERS.get(_current_panel_index, 0.0)
	_rain_intensity = move_toward(_rain_intensity, target_rain if effects and not reduced else 0.0, delta * 0.35)
	for overlay in [_fog, _rain]:
		overlay.position = center
		overlay.scale = extent / 2.0
		var effect_material := overlay.material as ShaderMaterial
		effect_material.set_shader_parameter("world_origin", center - extent * 0.5)
		effect_material.set_shader_parameter("world_extent", extent)
	var fog_material := _fog.material as ShaderMaterial
	fog_material.set_shader_parameter("fog_tint", Color("#cbb6ef") if region_index == 2 else Color("#aacbc0"))
	fog_material.set_shader_parameter("density", 0.18 if region_index == 2 or region_index == 3 else 0.12)
	if _current_panel_index in [20, 21, 22, 23]:
		fog_material.set_shader_parameter("fog_tint", Color("#467cae"))
		fog_material.set_shader_parameter("density", 0.13)
	elif region_index == 4:
		fog_material.set_shader_parameter("fog_tint", Color("#a7b9e9"))
		fog_material.set_shader_parameter("density", 0.09)
	elif _current_panel_index in [17, 18, 19]:
		fog_material.set_shader_parameter("fog_tint", Color("#efc388"))
		fog_material.set_shader_parameter("density", 0.07)
	fog_material.set_shader_parameter("motion_strength", 0.0 if reduced else 1.0)
	(_rain.material as ShaderMaterial).set_shader_parameter("intensity", _rain_intensity)

func _build_regions() -> void:
	# The approved artwork already contains its terrain and vegetation.
	# Keep it opaque, uncropped and untinted so adjoining pixels stay registered.
	for index in range(_panel_count):
		var background := Sprite2D.new()
		background.centered = false
		background.position = Vector2(index * PANEL_STEP, 0)
		background.name = "PanoramaSlice%02d" % (index + 1)
		region_layer.add_child(background)
		_region_backgrounds.append(background)
	_background_motion = (load("res://scenes/journey_motion/background_animations.tscn") as PackedScene).instantiate() as JourneyBackgroundMotion
	_background_motion.append_loops(int(ceil(float(_panel_count) / 26.0)))
	region_layer.add_child(_background_motion)
	_depth_layers = JourneyParallax.new()
	_depth_layers.name = "JourneyDepthLayers"
	region_layer.add_child(_depth_layers)
	_depth_layers.build(_panel_count)

func _refresh_backgrounds() -> void:
	var half_view := float(world_viewport.size.x) / camera.zoom.x * 0.5
	var first := maxi(0, int(floor((camera.position.x - half_view) / PANEL_STEP)) - 1)
	var last := mini(_panel_count - 1, int(floor((camera.position.x + half_view) / PANEL_STEP)) + 1)
	var pixel_scale := maxf(1.0, camera.zoom.x * REGION_SIZE.y / 1536.0)
	for index in range(_region_backgrounds.size()):
		var background := _region_backgrounds[index]
		if index < first or index > last:
			background.texture = null
			continue
		var selected_path := JourneyArtResolution.select_path(JourneyPanorama.art_path(index), pixel_scale)
		if background.texture != null and background.texture.resource_path == selected_path:
			continue
		background.texture = load(selected_path) as Texture2D
		if background.texture != null:
			background.scale = REGION_SIZE / Vector2(background.texture.get_size())

func _build_botanical_layers() -> void:
	var foliage_shader := load("res://shaders/foliage_wind.gdshader") as Shader
	var fern_texture := load("res://assets/backgrounds/parallax/botanical/fern-flower-cluster.png") as Texture2D
	var sapling_texture := load("res://assets/backgrounds/parallax/botanical/sapling-firefly-cluster.png") as Texture2D
	var branch_texture := load("res://assets/backgrounds/parallax/botanical/opening-lantern-branch.png") as Texture2D
	_add_botanical_sprite(foreground_layer, branch_texture, Vector2(150, 155), 0.48, false, foliage_shader, 0.13, 0.0, 0.96)
	for index in range(PANEL_ART.size()):
		var origin_x := index * PANEL_STEP
		var growth_offset := float((index * 47) % 86)
		_add_botanical_sprite(mid_vegetation_layer, sapling_texture, Vector2(origin_x + 250 + float((index * 83) % 190), 610 - growth_offset * 0.35), 0.22 + float(index % 3) * 0.025, index % 2 == 1, foliage_shader, float(index) * 0.17, 1.0, 0.42)
		_add_botanical_sprite(near_vegetation_layer, fern_texture, Vector2(origin_x + 130 + float((index * 61) % 170), 688 - growth_offset), 0.28 + float((index + 1) % 4) * 0.025, index % 2 == 0, foliage_shader, float(index) * 0.23, 1.0, 0.86)
		_add_botanical_sprite(foreground_layer, fern_texture, Vector2(origin_x + 980 - float((index * 71) % 210), 735 - growth_offset * 0.55), 0.34 + float(index % 3) * 0.03, index % 2 == 1, foliage_shader, float(index) * 0.29, 1.0, 0.94)
	_build_crystal_layers()
	_build_summit_rocks()
	_build_hollows_lanterns()
	_build_beyond_foliage()
	_build_chapter_foregrounds()

func _build_chapter_foregrounds() -> void:
	var rock_texture := load("res://assets/backgrounds/parallax/summit/cliff-formation-v1.png") as Texture2D
	var static_shader := load("res://shaders/lantern_glass.gdshader") as Shader
	for index in range(2):
		var placement_position := Vector2(10120 + index * 560 + 10450 * (near_vegetation_layer.scroll_scale.x - 1.0), 735 + index * 20)
		_add_botanical_sprite(near_vegetation_layer, rock_texture, placement_position, 0.22 + index * 0.03, index == 1, static_shader, 0, 1, 1)
		near_vegetation_layer.get_child(near_vegetation_layer.get_child_count() - 1).name = "TerraceRock_%d" % index
	# Reuse the independent light/vegetation rigs, not a baked illuminated frame.
	for index in range(2):
		var source := _lantern_lights[index].get_parent()
		var rig := source.duplicate() as Node2D
		var layer := near_vegetation_layer if index == 0 else foreground_layer
		rig.name = "RidgeLantern_%d" % index
		rig.position = Vector2(11200 + index * 540 + 11550 * (layer.scroll_scale.x - 1.0), 715 + index * 20)
		layer.add_child(rig)
		_lantern_lights.append(rig.get_node("WarmVegetationLight") as PointLight2D)

func _build_beyond_foliage() -> void:
	var texture := load("res://assets/backgrounds/parallax/beyond/autumn-shrub-v1.png") as Texture2D
	var shader := load("res://shaders/foliage_wind.gdshader") as Shader
	var positions := [Vector2(13340, 720), Vector2(14120, 740), Vector2(15700, 730)]
	for index in range(positions.size()):
		var layer := foreground_layer if index == 1 else near_vegetation_layer
		var placement_position: Vector2 = positions[index]
		placement_position.x += 14500.0 * (layer.scroll_scale.x - 1.0)
		_add_botanical_sprite(layer, texture, placement_position, 0.42 if index == 1 else 0.34, index % 2 == 1, shader, 0.4 + index * 0.8, 1.0, 1.0)
		var shrub := layer.get_child(layer.get_child_count() - 1) as Sprite2D
		shrub.name = "BeyondAutumnShrub_%d" % index
		shrub.set_meta("root_depth", 65.0 + index * 8.0)

func _build_summit_rocks() -> void:
	var texture := load("res://assets/backgrounds/parallax/summit/cliff-formation-v1.png") as Texture2D
	var zone_center := 9488.0
	var positions := [Vector2(9010, 755), Vector2(9400, 800), Vector2(9840, 750)]
	for index in range(positions.size()):
		# Foreground camera speeds, but draw before interactive route stones.
		var layer := $WorldFrame/WorldViewport/World/SummitNearRocks as Parallax2D if index == 1 else $WorldFrame/WorldViewport/World/SummitForegroundRocks as Parallax2D
		var rock := Sprite2D.new()
		rock.name = "SummitCliff_%d" % index
		rock.texture = texture
		rock.position = positions[index] + Vector2(zone_center * (layer.scroll_scale.x - 1.0), 0)
		var art_scale := 0.34 if index == 1 else 0.43 + index * 0.02
		rock.scale = Vector2(-art_scale if index == 1 or index == 2 else art_scale, art_scale)
		layer.add_child(rock)
		if index == 1:
			_summit_peeking_rock = rock

func _build_hollows_lanterns() -> void:
	var lantern_texture := load("res://assets/backgrounds/parallax/hollows/woodland-lantern-v1.png") as Texture2D
	var fern_texture := load("res://assets/backgrounds/parallax/botanical/fern-flower-cluster.png") as Texture2D
	var foliage_shader := load("res://shaders/foliage_wind.gdshader") as Shader
	var glow := GradientTexture2D.new()
	glow.width = 256
	glow.height = 256
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	for index in range(4):
		var layer := near_vegetation_layer if index % 2 == 0 else foreground_layer
		var anchor := Node2D.new()
		anchor.name = "HollowsLantern_%d" % index
		anchor.position = Vector2(6840 + index * 480 + 7600 * (layer.scroll_scale.x - 1.0), 690 + (index % 2) * 30)
		layer.add_child(anchor)
		_add_botanical_sprite(anchor, fern_texture, Vector2(90, 0), 0.3, index % 2 == 1, foliage_shader, float(index), 1.0, 1.0)
		var fern := anchor.get_child(0) as Sprite2D
		fern.light_mask = 2
		fern.modulate = Color(0.64, 0.72, 0.66, 1)
		var lantern := Sprite2D.new()
		lantern.texture = lantern_texture
		lantern.position = Vector2(-35, -65)
		lantern.scale = Vector2.ONE * (0.24 if index % 2 == 0 else 0.29)
		var effect_material := ShaderMaterial.new()
		effect_material.shader = load("res://shaders/lantern_glass.gdshader") as Shader
		lantern.material = effect_material
		anchor.add_child(lantern)
		var light := PointLight2D.new()
		light.name = "WarmVegetationLight"
		light.texture = glow
		light.position = Vector2(-35, -125)
		light.texture_scale = 2.0
		light.color = Color("#ffd078")
		light.energy = 0.7
		light.range_item_cull_mask = 2
		anchor.add_child(light)
		_lantern_lights.append(light)

func _build_crystal_layers() -> void:
	var texture := load("res://assets/backgrounds/parallax/crystals/amethyst-cluster-v1.png") as Texture2D
	var shader := load("res://shaders/crystal_glint.gdshader") as Shader
	# Anchor each depth tier to the Conservatory, not to the world's left edge.
	# Otherwise faster layers accumulate hundreds of pixels of displacement.
	var zone_center := 5500.0
	var tiers := [mid_vegetation_layer, near_vegetation_layer, foreground_layer]
	var placements := [
		[Vector2(4690, 640), Vector2(5250, 650), Vector2(6050, 630)],
		[Vector2(4800, 625), Vector2(5570, 650), Vector2(6250, 610)],
		[Vector2(5060, 755), Vector2(5920, 740)],
	]
	for depth in range(tiers.size()):
		var layer := tiers[depth] as Parallax2D
		for index in range(placements[depth].size()):
			# Two randomly chosen removals, fixed so composition stays stable.
			if (depth == 0 and index == 0) or (depth == 2 and index == 0):
				continue
			var placement_position: Vector2 = placements[depth][index]
			placement_position.x += zone_center * (layer.scroll_scale.x - 1.0)
			_add_botanical_sprite(layer, texture, placement_position, [0.16, 0.25, 0.38][depth] + index * 0.012, index % 2 == 1, shader, float(depth * 3 + index), 1.0, [0.6, 0.88, 1.0][depth])
			var sprite := layer.get_child(layer.get_child_count() - 1) as Sprite2D
			sprite.name = "ConservatoryCrystal_%d_%d" % [depth, index]

func _add_botanical_sprite(layer: Node2D, texture: Texture2D, world_position: Vector2, art_scale: float, flip_across_y_axis: bool, shader: Shader, phase: float, anchor_y: float, opacity: float) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.light_mask = 2
	sprite.position = world_position
	sprite.scale = Vector2(-art_scale if flip_across_y_axis else art_scale, art_scale)
	sprite.modulate = Color(1, 1, 1, opacity)
	var effect_material := ShaderMaterial.new()
	effect_material.shader = shader
	effect_material.set_shader_parameter("phase", phase)
	effect_material.set_shader_parameter("anchor_y", anchor_y)
	effect_material.set_shader_parameter("motion_strength", 0.0 if bool(GameState.data.get("reduced_motion", false)) else 1.0)
	sprite.material = effect_material
	layer.add_child(sprite)
	if layer is Parallax2D and anchor_y == 1.0:
		# Ground the painted silhouette, not the transparent canvas boundary.
		var art_key := texture.resource_path
		if not _art_base_cache.has(art_key):
			var image := texture.get_image()
			var used_rect := image.get_used_rect()
			var base_y := used_rect.end.y
			# Ignore nearly invisible export specks below the solid painted base.
			for row in range(used_rect.end.y - 1, used_rect.position.y - 1, -1):
				var solid_pixels := 0
				for column in range(used_rect.position.x, used_rect.end.x, 4):
					if image.get_pixel(column, row).a > 0.3:
						solid_pixels += 1
				if solid_pixels >= 12:
					base_y = row + 1
					break
			_art_base_cache[art_key] = float(base_y) - texture.get_height() * 0.5
		sprite.set_meta("painted_base", float(_art_base_cache[art_key]) * art_scale)
		sprite.set_meta("root_depth", 18.0 + fposmod(world_position.y, 32.0))
		_grounded_parallax_sprites.append(sprite)

func _build_route_and_nodes() -> void:
	_level_positions.clear()
	var ordered_points := PackedVector2Array()
	for panel_index in range(path_authoring.get_child_count()):
		var authored_path := path_authoring.get_child(panel_index) as Path2D
		var curve := authored_path.curve
		var baked := curve.get_baked_points()
		for point in baked:
			var world_point := authored_path.position + point
			if ordered_points.is_empty() or not ordered_points[-1].is_equal_approx(world_point):
				ordered_points.append(world_point)

	_level_positions = JourneyPanorama.sample_levels(path_authoring.get_children(), _last_level)

	var route_shadow := Line2D.new()
	route_shadow.points = ordered_points
	route_shadow.width = 24.0
	route_shadow.default_color = Color(0.02, 0.12, 0.07, 0.55)
	route_shadow.antialiased = true
	route_shadow.visible = false
	route_layer.add_child(route_shadow)

	var route := Line2D.new()
	route.points = ordered_points
	route.width = 10.0
	route.default_color = Color(0.48, 0.58, 0.49, 0.72)
	route.antialiased = true
	route.gradient = Gradient.new()
	route.gradient.colors = PackedColorArray([Color("#8be56f"), Color("#f2cf62"), Color("#bb91ff"), Color("#91dfff")])
	var route_material := ShaderMaterial.new()
	route_material.shader = load("res://shaders/route_flow.gdshader") as Shader
	route_material.set_shader_parameter("motion_strength", 0.0 if bool(GameState.data.get("reduced_motion", false)) else 1.0)
	route.material = route_material
	route.visible = false
	route_layer.add_child(route)

	for level in range(1, _last_level + 1):
		_create_level_node(level, _level_positions[level])

func _create_level_node(level: int, world_position: Vector2) -> void:
	var button := Button.new()
	button.position = world_position - Vector2(34, 34)
	button.size = Vector2(68, 68)
	button.custom_minimum_size = Vector2(68, 68)
	button.text = str(level)
	button.disabled = level > _highest_unlocked
	button.tooltip_text = "Level %d%s" % [level, " · Current frontier" if level == _highest_unlocked else ""]
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_stone_style(button, level)
	if not button.disabled:
		button.pressed.connect(_select_level.bind(level))
	node_layer.add_child(button)

	if level == _highest_unlocked:
		var marker := Label.new()
		marker.text = "YOU ARE HERE"
		marker.position = world_position + Vector2(-52, -76)
		marker.size = Vector2(104, 24)
		marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		marker.add_theme_font_size_override("font_size", 11)
		marker.add_theme_color_override("font_color", Color("#173b27"))
		var marker_style := StyleBoxFlat.new()
		marker_style.bg_color = Color("#f5efb8")
		marker_style.set_corner_radius_all(12)
		marker.add_theme_stylebox_override("normal", marker_style)
		node_layer.add_child(marker)
		if not bool(GameState.data.get("reduced_motion", false)):
			var marker_motion := marker.create_tween().set_loops()
			marker_motion.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			marker_motion.tween_property(marker, "position:y", marker.position.y - 8.0, 1.15)
			marker_motion.tween_property(marker, "position:y", marker.position.y, 1.15)

func _apply_stone_style(button: Button, level: int) -> void:
	var normal := StyleBoxFlat.new()
	var border := Color("#67766f")
	var fill := Color("#34423c")
	if _completed.has(level) or level < _highest_unlocked:
		border = Color("#c6f08f")
		fill = Color("#3f8c45")
	elif level == _highest_unlocked:
		border = Color("#fff7bd")
		fill = Color("#eeb742")
	button.add_theme_color_override("font_color", Color("#20331f") if level == _highest_unlocked else Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(0.65, 0.72, 0.68, 0.72))
	normal.bg_color = fill
	normal.border_color = border
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(34)
	normal.shadow_color = Color(0, 0, 0, 0.48)
	normal.shadow_size = 8
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("disabled", normal)
	var hover := normal.duplicate()
	hover.bg_color = fill.lightened(0.12)
	hover.border_color = Color("#ffffff")
	hover.shadow_color = Color(border, 0.58)
	hover.shadow_size = 14
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_font_size_override("font_size", 21)

func _build_atmosphere() -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1.0, 0.84, 0.35, 0.85), Color(0.3, 0.95, 0.55, 0.0)])
	var light_texture := GradientTexture2D.new()
	light_texture.width = 256
	light_texture.height = 256
	light_texture.fill = GradientTexture2D.FILL_RADIAL
	light_texture.fill_from = Vector2(0.5, 0.5)
	light_texture.fill_to = Vector2(1.0, 0.5)
	light_texture.gradient = gradient
	var frontier_light := PointLight2D.new()
	frontier_light.texture = light_texture
	frontier_light.position = _level_positions[_highest_unlocked]
	frontier_light.texture_scale = 1.5
	frontier_light.energy = 0.36
	atmosphere_layer.add_child(frontier_light)

	if not bool(GameState.data.get("particles_enabled", true)):
		return
	var particles := GPUParticles2D.new()
	particles.amount = 54
	particles.lifetime = 8.0
	particles.randomness = 0.7
	particles.position = _level_positions[_highest_unlocked]
	particles.visibility_rect = Rect2(-850, -430, 1700, 860)
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(680, 270, 1)
	process.direction = Vector3(0.2, -1.0, 0.0)
	process.spread = 55.0
	process.initial_velocity_min = 5.0
	process.initial_velocity_max = 18.0
	process.gravity = Vector3.ZERO
	process.scale_min = 0.35
	process.scale_max = 1.15
	process.color = Color(0.92, 1.0, 0.55, 0.72)
	particles.process_material = process
	var firefly_texture := GradientTexture2D.new()
	firefly_texture.width = 20
	firefly_texture.height = 20
	firefly_texture.fill = GradientTexture2D.FILL_RADIAL
	firefly_texture.fill_from = Vector2(0.5, 0.5)
	firefly_texture.fill_to = Vector2(1.0, 0.5)
	firefly_texture.gradient = gradient
	particles.texture = firefly_texture
	particles.local_coords = false
	atmosphere_layer.add_child(particles)
	# Ambient motes follow the journey, not just the currently unlocked stone.
	for panel_index in range(_panel_count):
		var motes := particles.duplicate() as GPUParticles2D
		motes.amount = 22
		# A sparse close layer crosses the cutouts; other motes stay behind them.
		motes.z_index = 6 if panel_index % 3 == 1 else 2
		if panel_index % 3 == 1:
			motes.amount = 12
		motes.position = Vector2(panel_index * PANEL_STEP + 550, 380)
		motes.preprocess = 8.0
		var mote_process := process.duplicate() as ParticleProcessMaterial
		var local := panel_index % JourneyPanorama.PANEL_COUNT
		mote_process.color = Color("#e7b0ff") if PANEL_REGION_INDEX[local] == 2 else Color("#ebf9a5")
		if local in [20, 21, 22, 23]:
			mote_process.color = Color("#53deff")
		elif local in [17, 18, 19]:
			mote_process.color = Color("#fff1ca")
			mote_process.direction = Vector3(1, -0.1, 0)
			mote_process.initial_velocity_min = 12
			mote_process.initial_velocity_max = 24
		elif PANEL_REGION_INDEX[local] == 4:
			mote_process.color = Color("#a8ceff")
		motes.process_material = mote_process
		motes.emitting = not bool(GameState.data.get("reduced_motion", false))
		atmosphere_layer.add_child(motes)

func _on_resized() -> void:
	if world_viewport == null:
		return
	var cover_zoom := maxf(1.0, size.y / REGION_SIZE.y)
	camera.zoom = Vector2.ONE * cover_zoom
	_refresh_backgrounds()
	_clamp_camera()

func _arrive_at_frontier() -> void:
	var target := _level_positions.get(_highest_unlocked, Vector2(576, 384)) as Vector2
	target = _camera_target(target.x)
	camera.position = _camera_target(target.x - 180.0)
	if bool(GameState.data.get("reduced_motion", false)):
		camera.position = target
	else:
		var arrival := create_tween()
		arrival.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		arrival.tween_property(camera, "position", target, 1.15)
	_update_visible_region()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			camera.position.x -= PAN_SPEED
			_clamp_camera()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			camera.position.x += PAN_SPEED
			_clamp_camera()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			if _dragging:
				_drag_origin = event.position
				_camera_origin = camera.position
	elif event is InputEventMouseMotion and _dragging:
		camera.position.x = _camera_origin.x - (event.position.x - _drag_origin.x)
		_clamp_camera()
		accept_event()

func _clamp_camera() -> void:
	if camera == null:
		return
	var view_width := size.x if size.x > 1.0 else float(world_viewport.size.x)
	var half_width := minf(view_width / camera.zoom.x * 0.5, _world_width * 0.5)
	camera.position.x = clampf(camera.position.x, half_width, _world_width - half_width)
	camera.position.y = REGION_SIZE.y * 0.5
	_update_visible_region()

func _update_visible_region() -> void:
	var panel_index := posmod(clampi(int(floor(camera.position.x / PANEL_STEP)), 0, _panel_count - 1), JourneyPanorama.PANEL_COUNT)
	var index: int = PANEL_REGION_INDEX[panel_index]
	if panel_index == _current_panel_index:
		return
	_current_panel_index = panel_index
	_current_region_index = index
	var region: Dictionary = Regions.REGIONS[index]
	region_title.text = str(SCENERY_CHAPTERS[panel_index][0]) if SCENERY_CHAPTERS.has(panel_index) else str(region["name"])
	region_tagline.text = str(SCENERY_CHAPTERS[panel_index][1]) if SCENERY_CHAPTERS.has(panel_index) else str(region["tagline"])
	header_context_changed.emit(get_header_context())

func _select_level(level: int) -> void:
	_selected_level = level
	_update_detail()
	header_context_changed.emit(get_header_context())

func _update_detail() -> void:
	var region: Dictionary = Regions.region_for_level(_selected_level)
	detail_eyebrow.text = "COMPLETED · PLAY AGAIN" if _selected_level < _highest_unlocked else "YOUR NEXT ADVENTURE"
	detail_title.text = "Level %d" % _selected_level
	detail_region.text = "%s · +%d Seeds" % [region["name"], LEVEL_COMPLETE_SEEDS]
	play_button.text = "↻  Replay level" if _selected_level < _highest_unlocked else "▶  Play level"
	frontier_button.text = "Find Level %d  ↗" % _highest_unlocked

func _return_to_frontier() -> void:
	var target := _level_positions.get(_highest_unlocked, camera.position) as Vector2
	target = _camera_target(target.x)
	if bool(GameState.data.get("reduced_motion", false)):
		camera.position = target
	else:
		var travel := create_tween()
		travel.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		travel.tween_property(camera, "position", target, 0.75)

func _camera_target(world_x: float) -> Vector2:
	var view_width := size.x if size.x > 1.0 else float(world_viewport.size.x)
	var half_width := minf(view_width / camera.zoom.x * 0.5, _world_width * 0.5)
	return Vector2(clampf(world_x, half_width, _world_width - half_width), REGION_SIZE.y * 0.5)

func _play_selected() -> void:
	level_selected.emit(_selected_level)
