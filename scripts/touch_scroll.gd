class_name TouchScroll
extends RefCounted

## Lets vertical touch drags started on any card, panel, or button inside a
## ScrollContainer bubble up to scroll the container while keeping taps working.
static func enable(scroll: ScrollContainer, deadzone: int = 12) -> void:
	if scroll == null:
		return
	scroll.scroll_deadzone = deadzone
	_apply_pass_recursive(scroll, scroll)

static func _apply_pass_recursive(node: Node, root_scroll: ScrollContainer) -> void:
	if node is Control and node != root_scroll:
		if node.mouse_filter == Control.MOUSE_FILTER_STOP:
			node.mouse_filter = Control.MOUSE_FILTER_PASS
		if node is BaseButton:
			node.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	for child in node.get_children():
		_apply_pass_recursive(child, root_scroll)
