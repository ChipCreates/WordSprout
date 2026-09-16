extends SceneTree

func _init():
	var overlay_script = load("res://scripts/word_path_overlay.gd")
	var overlay = Control.new()
	overlay.set_script(overlay_script)
	root.add_child(overlay)
	
	overlay.cell_size = 64.0
	overlay.selected_scale = 1.5
	overlay.set_preview_line(Vector2(50, 50), Vector2(250, 50), Color.GREEN)
	
	print("preview_active: ", overlay.preview_active)
	var halo: Panel = overlay.get_node("PreviewHalo")
	print("halo visible: ", halo.visible)
	print("halo size: ", halo.size)
	print("halo position: ", halo.position)
	print("halo style: ", halo.get_theme_stylebox("panel"))
	var style = halo.get_theme_stylebox("panel") as StyleBoxFlat
	if style:
		print("style border_color: ", style.border_color)
		print("style border_width: ", style.border_width_left)
		print("style draw_center: ", style.draw_center)
	quit()
