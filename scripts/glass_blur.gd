class_name GlassBlur
extends RefCounted

const BLUR_SHADER := preload("res://shaders/glass_panel_blur.gdshader")
const PANEL_COLOR := Color(0.102, 0.141, 0.129, 0.76)
const BORDER_COLOR := Color(0.251, 0.341, 0.278, 0.72)

static func apply(panel: CanvasItem, blur_lod: float = 1.25) -> void:
	if panel == null:
		return
	var blur_material := panel.material as ShaderMaterial
	if blur_material == null or blur_material.shader != BLUR_SHADER:
		blur_material = ShaderMaterial.new()
		blur_material.shader = BLUR_SHADER
		panel.material = blur_material
	blur_material.set_shader_parameter("blur_lod", blur_lod)
