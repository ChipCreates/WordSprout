class_name GlassBlur
extends RefCounted

const BLUR_SHADER := preload("res://shaders/glass_panel_blur.gdshader")
const PANEL_COLOR := Color(0.05, 0.1, 0.07, 0.9)
const BORDER_COLOR := Color(Color("ceec85"), 0.72)
const SHADOW_COLOR := Color(Color("53761f"), 0.35)

static func apply(panel: Control, blur_lod: float = 1.25) -> void:
	if panel == null:
		return
	# Mobile and WebGL GL-Compatibility GPUs pay a full-screen texture copy +
	# mipmap rebuild per hint_screen_texture shader every frame, causing heavy
	# drag/scroll lag. Fall back to the translucent StyleBoxFlat panel fill.
	if OS.has_feature("mobile") or OS.has_feature("web"):
		return
	var blur_material := panel.material as ShaderMaterial
	if blur_material == null or blur_material.shader != BLUR_SHADER:
		blur_material = ShaderMaterial.new()
		blur_material.shader = BLUR_SHADER
		panel.material = blur_material
	blur_material.set_shader_parameter("blur_lod", blur_lod)
	blur_material.set_shader_parameter("panel_size", panel.size)
	if not panel.resized.is_connected(_track_panel_size):
		panel.resized.connect(_track_panel_size.bind(panel))

static func _track_panel_size(panel: Control) -> void:
	var mat := panel.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("panel_size", panel.size)

## StyleBoxFlat's shadow_color/shadow_size only ever draws OUTSIDE a panel's
## own rect (a true drop shadow), so it's invisible once panels sit flush
## against siblings or the screen edge, and it has no soft INNER falloff at
## all. The real fix lives in the shared glass shader (see
## glass_panel_blur.gdshader) -- this just feeds it the width/color to darken
## near the panel's edge, fading smoothly inward.
static func add_inner_shadow(panel: Control, width: float = 14.0, color: Color = SHADOW_COLOR) -> void:
	if panel == null:
		return
	if OS.has_feature("mobile") or OS.has_feature("web"):
		return
	apply(panel)
	var mat := panel.material as ShaderMaterial
	mat.set_shader_parameter("inner_shadow_width", width)
	mat.set_shader_parameter("inner_shadow_color", color)
