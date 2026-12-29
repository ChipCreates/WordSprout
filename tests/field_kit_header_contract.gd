extends Node

var failures: Array[String] = []

func _check(condition: bool, message: String) -> void:
	TestHarness.check(failures, condition, message)

func _ready() -> void:
	GameState.data = GameState.default_data()
	var field_kit: FieldKitView = load("res://scenes/field_kit_view.tscn").instantiate()
	add_child(field_kit)
	await get_tree().process_frame
	_check(field_kit.loadout_strip.get_child_count() == GameState.LOADOUT_SLOT_COUNT, "Field Kit should render six reusable loadout slots")
	_check(field_kit.catalog.get_child_count() == Powerups.POWERUP_IDS.size(), "Field Kit should render the complete Garden Boost catalog")
	_check(field_kit.get_header_context()["title"] == "FIELD KIT", "Field Kit should publish contextual header copy")
	_check(field_kit.note_list.get_child_count() == 3, "Field Kit should render the three active Field Notes")
	field_kit.queue_free()
	await get_tree().process_frame
	var shell: Control = load("res://scenes/main_shell.tscn").instantiate()
	add_child(shell)
	await get_tree().process_frame
	_check(shell.context_block != null and shell.context_action != null, "the shared header should expose context and action controls")
	_check(not shell.sidebar.visible, "Play should use the full scoped content width without the sidebar")
	shell._select_tab("levels")
	await get_tree().process_frame
	_check(not shell.sidebar.visible, "Levels should use the full scoped content width without the sidebar")
	shell._select_tab("field_kit")
	await get_tree().process_frame
	_check(not shell.sidebar.visible, "Field Kit should use the full scoped content width without the sidebar")
	shell.queue_free()
	TestHarness.stop_music()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(TestHarness.report("field-kit-header-contract", failures))
