extends Control

## Dedicated Field Kit screen: the 3 active Field Notes with progress and a
## Claim button once completed. (puzzle_view.gd also shows a small live
## readout in its sidebar with auto-claim, since there's no way to reach
## this screen mid-puzzle without leaving Play -- this screen is the "real"
## place to claim deliberately, matching the original's dedicated tab.)

@onready var note_list: VBoxContainer = $Margin/VBox/NoteList
@onready var status_label: Label = $Margin/VBox/StatusLabel

func _ready() -> void:
	_rebuild()

func _rebuild() -> void:
	for child in note_list.get_children():
		child.queue_free()

	for note in FieldNotes.get_field_notes_view(GameState.data["field_notes_state"]):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title_label := Label.new()
		title_label.text = "%s (%d/%d) — +%d Seeds" % [note["title"], note["progress"], note["target"], note["reward"]]
		info.add_child(title_label)
		var desc_label := Label.new()
		desc_label.text = note["description"]
		desc_label.modulate = Color(1, 1, 1, 0.6)
		info.add_child(desc_label)
		row.add_child(info)

		var claim_button := Button.new()
		if note["claimed"]:
			claim_button.text = "✓ Claimed"
			claim_button.disabled = true
		else:
			claim_button.text = "Claim"
			claim_button.disabled = not note["completed"]
			claim_button.pressed.connect(_on_claim_pressed.bind(note["id"], note["title"]))
		row.add_child(claim_button)

		var card := PanelContainer.new()
		card.add_child(row)
		note_list.add_child(card)

func _on_claim_pressed(note_id: String, title: String) -> void:
	var reward: int = GameState.claim_field_note(note_id)
	if reward > 0:
		status_label.text = "📓 Claimed %s! +%d Seeds" % [title, reward]
	_rebuild()
