class_name JourneyParallax
extends Node2D

const ROOT := "res://assets/backgrounds/parallax/"
const ART := {
	"alpine_bank": "patches/alpine-bank-v2-1x.png",
	"fern": "botanical/fern-flower-cluster-1x.png",
	"sapling": "botanical/sapling-firefly-cluster-1x.png",
	"daisy": "botanical/daisy-fern-clump-transparent-v2-1x.png",
	"blue": "botanical/small-blue-daisy-clump-v1-1x.png",
	"pink": "botanical/tall-pink-flower-clump-v1-1x.png",
	"branch": "botanical/opening-lantern-branch-1x.png",
	"rock": "summit/cliff-formation-v1-1x.png",
	"rock_wide": "summit/rock-wide-1x.png",
	"rock_spire": "summit/rock-spire-1x.png",
	"crystal": "crystals/amethyst-cluster-v1-1x.png",
	"autumn": "beyond/autumn-shrub-v1-1x.png",
	"lantern": "hollows/woodland-lantern-v1-1x.png",
	"hanging_lantern": "botanical/hanging-leaf-lantern-1x.png",
	"haze": "woodland-atmosphere-v1-1x.png",
	"cloud": "panorama/cloud-ribbon-1x.png",
	"wisteria": "panorama/wisteria-1x.png",
	"luminous": "panorama/luminous-1x.png",
	"maple": "panorama/maple-canopy-1x.png",
	"pine_tall": "scenario/pine-tall-1x.png",
	"pine_windswept": "scenario/pine-windswept-1x.png",
	"boulder_round": "scenario/boulder-round-1x.png",
	"boulder_scree": "scenario/boulder-scree-1x.png",
	"vines_heart": "scenario/vines-heart-1x.png",
	"vines_ivy": "scenario/vines-ivy-1x.png",
	"lantern_iron": "scenario/lantern-iron-1x.png",
	"lantern_glass": "scenario/lantern-glass-1x.png",
	"luminous_caps": "scenario/luminous-caps-1x.png",
	"luminous_orchids": "scenario/luminous-orchids-1x.png",
}
const SPEEDS := [0.72, 0.86, 0.95, 1.09, 1.23]
# Each scene has an authored plant palette, rather than the same three props.
# Columns are middle distance, near planting and the foreground accent.
const PALETTES := [
	["sapling", "daisy", "fern"], ["blue", "fern", "pink"],
	["pink", "sapling", "daisy"], ["daisy", "blue", "fern"],
	["pink", "fern", "crystal"], ["blue", "pink", "crystal"],
	["sapling", "daisy", "crystal"], ["sapling", "fern", "blue"],
	["pink", "blue", "fern"], ["blue", "sapling", "daisy"],
	["pine_tall", "blue", "boulder_scree"], ["daisy", "fern", "boulder_round"],
	["pine_windswept", "blue", "rock"], ["blue", "pine_tall", "boulder_scree"],
	["pine_tall", "fern", "rock_spire"], ["fern", "daisy", "boulder_round"],
	["pine_windswept", "blue", "rock_wide"], ["autumn", "fern", "pink"],
	["pink", "autumn", "daisy"], ["autumn", "blue", "fern"],
	["sapling", "luminous", "luminous_caps"], ["luminous_caps", "fern", "luminous_orchids"],
	["luminous_orchids", "luminous", "sapling"], ["sapling", "luminous_caps", "luminous_orchids"],
	["pink", "sapling", "blue"], ["blue", "daisy", "fern"],
]
var planes: Array[Parallax2D] = []
var sprites: Array[Sprite2D] = []
var lights: Array[PointLight2D] = []
var _shader_cache: Dictionary = {}
var _time := 0.0
var _star_clock := 14.0
var _star_age := -1.0
var _star: Line2D
var _star_origin := Vector2.ZERO
var _painted_bottoms: Dictionary = {}

func build(panel_count: int, use_authored := true) -> void:
	_painted_bottoms = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "placement-bounds.json"))
	if use_authored and ResourceLoader.exists("res://scenes/journey_motion/parallax_art.tscn"):
		_build_authored(panel_count)
		return
	for depth in range(SPEEDS.size()):
		var plane := Parallax2D.new()
		plane.name = ["FarHaze", "ValleyClouds", "MiddleVegetation", "NearVegetation", "ForegroundCanopy"][depth]
		plane.scroll_scale = Vector2(SPEEDS[depth], 1.0)
		plane.z_index = depth + 1
		add_child(plane)
		planes.append(plane)
	_star = Line2D.new()
	_star.name = "OccasionalShootingStar"
	_star.width = 1.8
	_star.z_index = 2
	_star.antialiased = true
	var trail := Gradient.new()
	trail.colors = PackedColorArray([Color(0.55, 0.8, 1, 0), Color(0.85, 0.95, 1, 0.85)])
	_star.gradient = trail
	_star.visible = false
	add_child(_star)
	for panel in range(panel_count):
		var local := panel % JourneyPanorama.PANEL_COUNT
		var region: int = JourneyPanorama.REGION_INDEX[local]
		var luminous := local in [20, 21, 22, 23]
		var palette: Array = PALETTES[local]
		# Scene 13 uses one connected meadow bank instead of oversized props.
		if local == 12:
			_add(panel, 0, "haze", 0.5, 575, Vector2(1550, 430), 0.12, false, "mist")
			_add(panel, 1, "cloud", 0.52, 390, Vector2(1250, 290), 0.32, false, "mist")
			_add(panel, 2, "pine_windswept", 0.07, 774, Vector2(240, 310), 1.0, true, "foliage")
			sprites[-1].set_meta("scene_tint", Color(0.84, 0.88, 0.91))
			_add(panel, 3, "rock", 0.92, 780, Vector2(290, 170), 1.0, true, "static")
			_add(panel, 4, "alpine_bank", 0.5, 793, Vector2(1380, 460), 1.0, true, "static")
			sprites[-1].flip_h = false
			sprites[-1].set_meta("target", Vector2(1380, 460))
			continue
		var middle: String = palette[0]
		var lower: String = palette[1]
		_add(panel, 0, "haze", 0.5, 575, Vector2(1550, 430), 0.07 if luminous else 0.12, false, "mist")
		_add(panel, 1, "cloud", 0.52, 390 if region == 4 else 675, Vector2(1250, 290), 0.32 if region == 4 else 0.13, false, "mist")
		var tree := middle.begins_with("pine")
		_add(panel, 2, middle, (0.05 if panel % 2 == 0 else 0.95) if tree else (0.14 if panel % 2 == 0 else 0.84), 774, Vector2(330, 450) if tree else Vector2(520, 320), 0.82, true, "glow" if luminous else "foliage")
		_add(panel, 3, lower, 0.32 if panel % 2 == 0 else 0.72, 780, Vector2(650, 360), 1.0, true, "glow" if luminous else "foliage")
		var accent: String = palette[2]
		_add(panel, 4, accent, 0.94 if panel % 2 == 0 else 0.06, 793, Vector2(340 if region == 4 else 480, 350), 1.0, true, "crystal" if accent == "crystal" else ("glow" if luminous else ("static" if region == 4 else "foliage")))
		if region == 4:
			sprites[-1].flip_h = local % 2 == 0
		# These canvases have deliberately cropped branches. Use authored scene
		# entrances and keep the cut sides attached to the viewport boundaries.
		var canopies := {0: ["branch", "left"], 2: ["branch", "right"], 4: ["wisteria", "left"], 7: ["branch", "right"], 9: ["branch", "left"], 17: ["maple", "right"], 21: ["branch", "left"], 23: ["branch", "right"], 25: ["branch", "right"]}
		if canopies.has(local):
			var canopy: Array = canopies[local]
			_add(panel, 4, canopy[0], 0.06, -25, Vector2(520, 235), 1.0, false, "foliage", true)
			var sprite := sprites[-1]
			sprite.set_meta("edge_anchor", canopy[1])
			sprite.flip_h = canopy[1] == "right"
			sprite.set_meta("target", Vector2(520, 235) * [0.82, 1.12, 0.95, 1.22][local % 4])
		var vines := {1: "vines_heart", 3: "vines_ivy", 7: "vines_heart", 9: "vines_ivy", 21: "vines_heart", 23: "vines_ivy", 25: "vines_heart"}
		if vines.has(local):
			_add(panel, 4, vines[local], 0.24 if local % 3 == 0 else 0.78, -22, Vector2(170, 290) * [0.85, 1.1, 0.96][local % 3], 1.0, false, "foliage", true)
			sprites[-1].set_meta("top_attached", true)
		if local in [2, 7, 9, 21, 23]:
			var placements := {
				2: ["hanging_lantern", 0.18, 35.0, Vector2(76, 132)],
				7: ["lantern_iron", 0.36, 18.0, Vector2(70, 128)],
				9: ["lantern_iron", 0.82, 52.0, Vector2(58, 106)],
				21: ["lantern_glass", 0.82, 24.0, Vector2(74, 128)],
				23: ["lantern_glass", 0.26, 50.0, Vector2(62, 110)],
			}
			var placement: Array = placements[local]
			_add(panel, 3, placement[0], placement[1], placement[2], placement[3], 1.0, false, "static", true)
			var hanging := sprites[-1]
			hanging.set_meta("hanging", true)
			var cord := Line2D.new()
			cord.name = "SuspensionCord"
			cord.default_color = Color("#5b4935")
			cord.antialiased = true
			hanging.add_child(cord)
		if local in [4, 8] or luminous:
			_add_lantern(panel, luminous)

func _add(panel: int, depth: int, key: String, fraction: float, y: float, target: Vector2, opacity: float, rooted: bool, effect: String, overhead := false) -> void:
	# Stable authored variation, with roots still extending below the viewport.
	var variant := (panel * 3 + depth * 5) % 7
	if rooted:
		target *= [0.78, 1.12, 0.92, 1.22, 0.85, 1.04, 0.98][variant]
		y += [-18.0, 22.0, 8.0, 34.0, -10.0, 15.0, 0.0][variant]
	var sprite := JourneyParallaxSprite.new()
	sprite.source_art = ROOT + ART[key]
	sprite.display_size = target
	sprite.base_opacity = opacity
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.name = "%s_%02d_%d" % [key, panel + 1, depth]
	sprite.light_mask = 2
	sprite.flip_h = [false, true, true, false, true, false, false][variant] and key not in ["haze", "cloud"]
	var center := (panel + 0.5) * JourneyPanorama.SIZE.x
	sprite.position = Vector2((panel + fraction) * JourneyPanorama.SIZE.x + center * (SPEEDS[depth] - 1.0), y)
	sprite.set_meta("panel", panel)
	sprite.set_meta("art", ROOT + ART[key])
	sprite.set_meta("target", target)
	sprite.set_meta("opacity", opacity)
	sprite.set_meta("rooted", rooted)
	sprite.set_meta("overhead", overhead)
	sprite.set_meta("anchor_y", y)
	sprite.set_meta("effect", effect)
	var shader_path := {
		"foliage": "res://shaders/parallax_foliage.gdshader",
		"glow": "res://shaders/bioluminescent_foliage.gdshader",
		"crystal": "res://shaders/crystal_glint.gdshader",
		"mist": "res://shaders/mist_drift.gdshader",
	}.get(effect, "res://shaders/lantern_glass.gdshader") as String
	if not _shader_cache.has(shader_path):
		_shader_cache[shader_path] = load(shader_path)
	var effect_material := ShaderMaterial.new()
	effect_material.resource_local_to_scene = true
	effect_material.shader = _shader_cache[shader_path]
	effect_material.set_shader_parameter("animation_phase", 0.0)
	effect_material.set_shader_parameter("sway_uv", 0.006)
	effect_material.set_shader_parameter("drift_uv", 0.025)
	effect_material.set_shader_parameter("phase", fmod(panel * 0.31 + depth * 0.13, 1.0))
	effect_material.set_shader_parameter("anchor_y", 0.0 if overhead else 1.0)
	effect_material.set_shader_parameter("motion_strength", 0.0)
	sprite.material = effect_material
	planes[depth].add_child(sprite)
	sprites.append(sprite)
	var rig_kind := ""
	if key in ["hanging_lantern", "lantern_iron", "lantern_glass"]:
		rig_kind = "lantern"
	elif key in ["vines_heart", "vines_ivy", "wisteria"]:
		rig_kind = "vine"
	elif effect == "mist":
		rig_kind = "cloud"
	elif effect in ["foliage", "glow", "crystal"]:
		rig_kind = "foliage" if effect == "foliage" else effect
	if not rig_kind.is_empty():
		var rig := (load("res://scenes/journey_motion/" + rig_kind + "_motion.tscn") as PackedScene).instantiate()
		sprite.add_child(rig)
		var rig_player := rig.get_node("AnimationPlayer") as AnimationPlayer
		if rig_player == null:
			push_warning("JourneyParallax: missing AnimationPlayer on rig %s" % rig.name)
		else:
			rig_player.speed_scale = 0.9 + fmod(panel * 0.17 + depth * 0.11, 0.25)

func _add_lantern(panel: int, luminous: bool) -> void:
	if not luminous:
		_add(panel, 3, "lantern", 0.66, 798, Vector2(100, 180), 1.0, true, "static")
	var light := PointLight2D.new()
	light.name = "VegetationGlow_%02d" % (panel + 1)
	light.color = Color("#55dfff") if luminous else Color("#ffd078")
	light.energy = 0.4
	light.range_item_cull_mask = 2
	light.texture_scale = 1.8
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	texture.gradient = gradient
	light.texture = texture
	var center := (panel + 0.5) * JourneyPanorama.SIZE.x
	light.position = Vector2((panel + 0.66) * JourneyPanorama.SIZE.x + center * (SPEEDS[3] - 1.0), 650)
	light.set_meta("panel", panel)
	if not luminous:
		light.set_meta("lantern_sprite", sprites[-1])
	planes[3].add_child(light)
	lights.append(light)

func _build_authored(panel_count: int) -> void:
	var scene := load("res://scenes/journey_motion/parallax_art.tscn") as PackedScene
	for loop in range(int(ceil(float(panel_count) / 26.0))):
		var authored := scene.instantiate()
		_clear_runtime_owners(authored)
		var depth := 0
		for child in authored.get_children():
			if child is Parallax2D:
				var authored_plane := child as Parallax2D
				if loop == 0:
					authored.remove_child(authored_plane)
					add_child(authored_plane)
					planes.append(authored_plane)
				var contents := authored_plane.get_children()
				for item in contents:
					var panel: int = item.get_meta("panel", 0) + loop * 26
					if panel >= panel_count:
						item.queue_free()
						continue
					item.set_meta("panel", panel)
					if loop > 0:
						authored_plane.remove_child(item)
						item.name = str(item.name) + "_Loop%02d" % (loop + 1)
						item.position.x += loop * 26 * JourneyPanorama.SIZE.x * SPEEDS[depth]
						planes[depth].add_child(item)
					if item is JourneyParallaxSprite:
						item.set_meta("art", item.source_art)
						item.set_meta("target", item.display_size)
						item.set_meta("opacity", item.base_opacity)
						sprites.append(item as Sprite2D)
					elif item is PointLight2D:
						lights.append(item as PointLight2D)
				depth += 1
			elif child is Line2D and loop == 0:
				authored.remove_child(child)
				add_child(child)
				_star = child as Line2D
		# Resolve saved relative lantern links after all siblings are attached.
		for light in lights:
			if light.has_meta("lantern_path") and not light.has_meta("lantern_sprite"):
				var lantern_name: String = light.get_meta("lantern_path")
				if loop > 0 and light.get_meta("panel") >= loop * 26:
					lantern_name += "_Loop%02d" % (loop + 1)
				var lantern_node := light.get_parent().get_node_or_null(lantern_name)
				if lantern_node == null:
					push_warning("JourneyParallax: lantern cord target %s not found for %s" % [lantern_name, light.name])
				else:
					light.set_meta("lantern_sprite", lantern_node)
		authored.free()

func _clear_runtime_owners(node: Node) -> void:
	for child in node.get_children():
		child.owner = null
		_clear_runtime_owners(child)

func update_view(center: Vector2, extent: Vector2, pixel_scale: float, reduced: bool, effects: bool, delta: float) -> void:
	if not reduced:
		_time += delta
	var first := int(floor((center.x - extent.x * 0.5) / JourneyPanorama.SIZE.x)) - 2
	var last := int(floor((center.x + extent.x * 0.5) / JourneyPanorama.SIZE.x)) + 2
	for plane in planes:
		plane.scroll_scale.x = 1.0 if reduced else SPEEDS[planes.find(plane)]
	for sprite in sprites:
		var panel: int = sprite.get_meta("panel")
		var effect: String = sprite.get_meta("effect")
		sprite.visible = panel >= first and panel <= last and (effects or effect != "mist")
		var rig := sprite.get_node_or_null("MotionControls") as JourneySpriteMotion
		if rig:
			rig.set_running(sprite.visible and not reduced and effects)
		if not sprite.visible:
			sprite.texture = null
			continue
		var art: String = sprite.get_meta("art")
		var selected := JourneyArtResolution.select_path(art, pixel_scale)
		if sprite.texture == null or sprite.texture.resource_path != selected:
			sprite.texture = load(selected) as Texture2D
			if sprite.texture == null:
				continue
			var target: Vector2 = sprite.get_meta("target")
			sprite.scale = Vector2.ONE * minf(target.x / sprite.texture.get_width(), target.y / sprite.texture.get_height())
		var opacity: float = sprite.get_meta("opacity")
		var depth := planes.find(sprite.get_parent())
		var shade := 0.94 if depth == 4 else 1.0
		if panel % 26 in [7, 8, 9, 20, 21, 22, 23] and effect != "glow":
			shade *= 0.86
		sprite.modulate = Color(shade, shade, shade, opacity)
		if sprite.has_meta("scene_tint"):
			sprite.modulate *= sprite.get_meta("scene_tint") as Color
		if effect != "mist":
			var width := maxf(1.0, sprite.texture.get_width() * sprite.scale.x)
			var height := maxf(1.0, sprite.texture.get_height() * sprite.scale.y)
			# A small silhouette blur at every depth, consistent across art tiers.
			(sprite.material as ShaderMaterial).set_shader_parameter("edge_softness_uv", Vector2(1.4 / width, 1.4 / height))
		var anchor: float = sprite.get_meta("anchor_y")
		if sprite.get_meta("rooted"):
			# Anchor actual painted feet, not the padded PNG canvas. Keep all
			# ground contacts beyond the near foreground edge during scrolling.
			var bottom: float = _painted_bottoms.get(art.trim_prefix(ROOT), 1.0)
			var painted_height := sprite.texture.get_height() * sprite.scale.y
			sprite.position.y = center.y + extent.y * 0.5 + maxf(28.0, anchor - 768.0) + painted_height * (0.5 - bottom)
		elif sprite.get_meta("overhead"):
			sprite.position.y = center.y - extent.y * 0.5 + anchor + sprite.texture.get_height() * sprite.scale.y * 0.5
		if sprite.has_meta("hanging"):
			# Swing around the suspension point, rather than the lantern body.
			sprite.position.y = center.y - extent.y * 0.5 + anchor
			sprite.offset.y = sprite.texture.get_height() * 0.5
			var cord := sprite.get_node("SuspensionCord") as Line2D
			var height := float(sprite.texture.get_height())
			cord.points = PackedVector2Array([Vector2.ZERO, Vector2(0, -height * 2.5)])
			cord.width = 1.2 / sprite.scale.x
		var panel_center := (panel + 0.5) * JourneyPanorama.SIZE.x
		# Compensate around each panel, including when reduced motion is toggled.
		var speed: float = SPEEDS[depth]
		var old_speed: float = sprite.get_meta("registered_speed", speed)
		var new_speed := 1.0 if reduced else speed
		sprite.position.x += panel_center * (new_speed - old_speed)
		sprite.set_meta("registered_speed", new_speed)
		if sprite.has_meta("edge_anchor"):
			var side: String = sprite.get_meta("edge_anchor")
			var width := sprite.texture.get_width() * sprite.scale.x
			sprite.position.x = center.x * new_speed + (-extent.x * 0.5 * new_speed + width * 0.5 if side == "left" else extent.x * 0.5 * (2.0 - new_speed) - width * 0.5)
			var proximity := absf(center.x - panel_center) / JourneyPanorama.SIZE.x
			sprite.modulate.a *= 1.0 - smoothstep(0.35, 0.85, proximity)
		(sprite.material as ShaderMaterial).set_shader_parameter("motion_strength", 0.0 if reduced or not effects else 1.0)
		if rig:
			rig._apply_phase()
	for light in lights:
		var panel: int = light.get_meta("panel")
		var speed := 1.0 if reduced else SPEEDS[3]
		var old_speed: float = light.get_meta("registered_speed", SPEEDS[3])
		light.position.x += (panel + 0.5) * JourneyPanorama.SIZE.x * (speed - old_speed)
		light.set_meta("registered_speed", speed)
		if light.has_meta("lantern_sprite"):
			var lantern := light.get_meta("lantern_sprite") as Sprite2D
			if lantern.texture != null:
				light.position = lantern.position + Vector2(0, -lantern.texture.get_height() * lantern.scale.y * 0.25)
		light.enabled = effects and panel >= first and panel <= last
		light.energy = 0.4 if reduced else 0.4 + sin(_time * 1.7 + panel) * 0.035
	_update_shooting_star(center, extent, reduced, effects, delta)

func _update_shooting_star(center: Vector2, extent: Vector2, reduced: bool, effects: bool, delta: float) -> void:
	var local := posmod(int(center.x / JourneyPanorama.SIZE.x), JourneyPanorama.PANEL_COUNT)
	var starry := local in [7, 8, 9, 20, 21, 22, 23]
	if reduced or not effects or not starry:
		_star.visible = false
		_star_age = -1.0
		return
	_star_clock -= delta
	if _star_age < 0.0 and _star_clock <= 0.0:
		_star_age = 0.0
		_star_clock = 22.0 + fmod(_time * 7.13, 19.0)
		_star_origin = center + Vector2(-extent.x * 0.28, -extent.y * 0.38)
	if _star_age >= 0.0:
		_star_age += delta
		_star.visible = _star_age < 0.9
		var head := _star_origin + Vector2(330, 110) * _star_age
		_star.points = PackedVector2Array([head - Vector2(95, 32), head])
		_star.modulate.a = sin(clampf(_star_age / 0.9, 0, 1) * PI)
		if _star_age >= 0.9:
			_star_age = -1.0
