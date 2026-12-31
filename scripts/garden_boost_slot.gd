class_name GardenBoostSlot
extends Button

## Reusable Garden Boost card used by the Play loadout and Field Kit catalog.
## The same card is used for assignment and inventory views.
## The root remains a native Button so keyboard/controller focus and tap/click
## activation are identical in both contexts.

signal slot_activated(slot_index: int, boost_id: String)

const GLASS_BLUR := preload("res://scripts/glass_blur.gd")

var slot_index := -1
var boost_id := ""
var _catalog := false
var _quantity := 0
var _compact := false

@onready var icon_rect: TextureRect = $Content/Icon
@onready var title_label: Label = $Content/Title
@onready var detail_label: Label = $Content/Detail
@onready var quantity_label: Label = $Content/Quantity

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	pressed.connect(func(): slot_activated.emit(slot_index, boost_id))
	focus_mode = Control.FOCUS_ALL
	for child in get_children():
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE

## Same density heuristic as the header's seed icon -- picks the -2x/-3x
## boost art variant on high-DPI displays instead of upscaling the 1x source.
func _pixel_scale() -> float:
	var stretch := get_viewport().get_stretch_transform().get_scale().abs()
	var axis := stretch.max_axis_index()
	return maxf(stretch[axis], get_viewport_rect().size.y / 768.0)

func configure(next_slot_index: int, next_boost_id: String, quantity: int, catalog: bool = false, compact: bool = false) -> void:
	slot_index = next_slot_index
	boost_id = next_boost_id
	_quantity = quantity
	_catalog = catalog
	_compact = compact
	var assigned := not boost_id.is_empty()
	if assigned:
		var definition: Dictionary = Powerups.POWERUP_DEFINITIONS[boost_id]
		icon_rect.visible = true
		icon_rect.texture = load(JourneyArtResolution.select_path(str(definition["image"]), _pixel_scale()))
		icon_rect.custom_minimum_size = Vector2.ONE * (52.0 if (compact or catalog) else 42.0)
		title_label.text = str(definition["short_label"])
		title_label.remove_theme_font_override("font")
		title_label.remove_theme_color_override("font_color")
		title_label.remove_theme_color_override("font_shadow_color")
		title_label.remove_theme_constant_override("shadow_offset_x")
		title_label.remove_theme_constant_override("shadow_offset_y")
		title_label.add_theme_font_size_override("font_size", 16 if compact else 14)
		detail_label.text = str(definition["description"]) if catalog else ""
		if boost_id == "single-letter-sprout":
			quantity_label.text = "Free" if compact else "Free starter"
		elif compact and quantity <= 0:
			quantity_label.text = "Buy %d" % int(definition["cost"])
		else:
			quantity_label.text = "Charges: %d" % quantity
		tooltip_text = "%s — %s" % [definition["title"], definition["description"]]
	else:
		# Empty slots need no illustration -- just a large, flat, debossed
		# plus icon (a proper rounded-cross shape, not a font glyph) standing
		# in for the icon, with a light shadow lip where it's "carved" in.
		icon_rect.visible = false
		icon_rect.texture = null
		title_label.text = ""
		detail_label.text = "Choose a boost" if catalog else "Click to assign"
		quantity_label.text = "Empty slot"
		tooltip_text = "Empty Garden Boost slot %d. Click to assign a boost." % (slot_index + 1)
	title_label.visible = assigned
	_apply_empty_plus_icon(not assigned, compact)
	detail_label.visible = not compact and (catalog or not assigned)
	quantity_label.add_theme_font_size_override("font_size", 12 if compact else 10)
	_apply_card_style(assigned)

## Rounded-cross "+" icon built from two overlapping rounded bars (not a font
## glyph, which reads too thin at this size) -- stands in for empty slots'
## missing illustration, flat and debossed to read as "carved into" the card.
func _apply_empty_plus_icon(show_icon: bool, compact: bool) -> void:
	var content_parent := icon_rect.get_parent()
	for existing_name in ["PlusIconSpacer", "PlusIcon"]:
		var existing := content_parent.get_node_or_null(existing_name)
		if existing != null:
			content_parent.remove_child(existing)
			existing.queue_free()
	if not show_icon:
		return
	var box_size := 46.0 if compact else 32.0
	var thickness := box_size * 0.36
	var radius := thickness / 2.0
	var wrapper := Control.new()
	wrapper.name = "PlusIcon"
	wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.custom_minimum_size = Vector2.ONE * box_size
	wrapper.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	wrapper.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# A highlight layer offset down-right, then the dark fill on top, gives a
	# subtle debossed (carved-in) edge instead of a flat sticker look.
	for layer in [{"offset": Vector2(1, 2), "color": Color(1, 1, 1, 0.2)}, {"offset": Vector2.ZERO, "color": Color(0.04, 0.09, 0.06, 0.94)}]:
		for vertical in [true, false]:
			var bar := Panel.new()
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var style := StyleBoxFlat.new()
			style.bg_color = layer["color"]
			style.set_corner_radius_all(int(radius))
			bar.add_theme_stylebox_override("panel", style)
			var offset: Vector2 = layer["offset"]
			if vertical:
				bar.size = Vector2(thickness, box_size)
				bar.position = Vector2((box_size - thickness) / 2.0, 0.0) + offset
			else:
				bar.size = Vector2(box_size, thickness)
				bar.position = Vector2(0.0, (box_size - thickness) / 2.0) + offset
			wrapper.add_child(bar)
	content_parent.add_child(wrapper)
	content_parent.move_child(wrapper, icon_rect.get_index() + 1)
	var spacer := Control.new()
	spacer.name = "PlusIconSpacer"
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.custom_minimum_size = Vector2(0, 4.0 if compact else 10.0)
	content_parent.add_child(spacer)
	content_parent.move_child(spacer, wrapper.get_index() + 1)

func configure_catalog(boost_id_to_show: String, quantity: int, assigned: bool) -> void:
	configure(-1, boost_id_to_show, quantity, true)
	if boost_id_to_show != "single-letter-sprout" and quantity <= 0:
		var definition: Dictionary = Powerups.POWERUP_DEFINITIONS[boost_id_to_show]
		quantity_label.text = "Buy charge · %d Seeds" % int(definition["cost"])
	if assigned:
		detail_label.text = "Assigned to your loadout"
		quantity_label.text += "  ·  Assigned"
		disabled = false

func _apply_card_style(assigned: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("183c2a") if assigned else Color("11291c")
	style.bg_color.a = 0.94 if assigned else 0.78
	style.border_color = Color("a0e3bc") if assigned else Color("4d7358")
	style.set_border_width_all(1)
	style.set_corner_radius_all(16)
	style.shadow_color = GLASS_BLUR.SHADOW_COLOR
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 3)
	var h_margin := 6 if _compact else 14
	var v_margin := 6 if _compact else 10
	style.content_margin_left = h_margin
	style.content_margin_right = h_margin
	style.content_margin_top = v_margin
	style.content_margin_bottom = v_margin
	add_theme_stylebox_override("normal", style)
	var focus := style.duplicate()
	focus.border_color = Color("f1ca5e")
	focus.set_border_width_all(2)
	add_theme_stylebox_override("focus", focus)
	var hover := style.duplicate()
	hover.bg_color = Color("245338")
	hover.border_color = Color("9fe6a8")
	add_theme_stylebox_override("hover", hover)
	GLASS_BLUR.add_inner_shadow(self, 6.0)
