class_name GardenBoostLoadout
extends FlowContainer

## Shared six-slot strip. Consumers decide what a click means; this keeps the
## Play and Field Kit cards visually and behaviorally in sync.

signal slot_pressed(slot_index: int, boost_id: String)

const SLOT_SCENE := preload("res://scenes/garden_boost_slot.tscn")

## When true, slots hide their description text and shrink -- used for the
## Play page's row under the board. Field Kit's loadout strip and catalog
## keep the fuller card. Set before the first configure()/refresh() call.
var compact_mode := false

var _loadout: Array = []
var _catalog_mode := false
var _slots: Array[GardenBoostSlot] = []

func configure(loadout: Array, inventory: Dictionary, catalog_mode: bool = false) -> void:
	_catalog_mode = catalog_mode
	_loadout = GameState.normalize_garden_boost_loadout(loadout)
	for child in get_children():
		child.queue_free()
	_slots.clear()
	var slot_size := Vector2(108, 108) if compact_mode else Vector2(108, 92)
	for index in range(GameState.LOADOUT_SLOT_COUNT):
		var slot: GardenBoostSlot = SLOT_SCENE.instantiate()
		slot.custom_minimum_size = slot_size
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(slot)
		slot.configure(index, str(_loadout[index]), int(inventory.get(str(_loadout[index]), 0)), _catalog_mode, compact_mode)
		slot.slot_activated.connect(func(slot_index, boost_id): slot_pressed.emit(slot_index, boost_id))
		_slots.append(slot)

func refresh(loadout: Array, inventory: Dictionary) -> void:
	configure(loadout, inventory, _catalog_mode)

func focus_slot(index: int) -> void:
	if index >= 0 and index < _slots.size():
		_slots[index].grab_focus()
