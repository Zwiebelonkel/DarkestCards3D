extends "res://scripts/rooms/AngelDialogue.gd"
## Scripted sequential lines and explicit choices in the existing NPC panel.

var lines: Array[String] = []
var speaker_name := "Satan"
var choice_labels: Array[String] = []
var selected_choice := -1
var sentence_index := 0
var voice_origin: Node3D
var choice_buttons: Array[Button] = []
var _choices: BoxContainer


func _ready() -> void:
	dialog_name = "Satan"
	voice_pitch_offset = -16.0
	super._ready()
	process_mode = Node.PROCESS_MODE_INHERIT
	_layer.layer = 120
	_title_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_choices = BoxContainer.new()
	_choices.add_theme_constant_override("separation", 14)
	_panel.get_child(0).add_child(_choices)
	for index in range(choice_labels.size()):
		var button := Button.new()
		button.text = Localization.text(choice_labels[index])
		button.custom_minimum_size.y = 48
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font", FONT)
		button.add_theme_font_size_override("font_size", 21)
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.055, 0.075, 0.075)
		normal.border_color = Color(0.48, 0.56, 0.43)
		normal.set_border_width_all(2)
		normal.content_margin_left = 18
		normal.content_margin_right = 18
		button.add_theme_stylebox_override("normal", normal)
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = normal.bg_color.lightened(0.13)
		button.add_theme_stylebox_override("hover", hover)
		button.pressed.connect(_choose.bind(index))
		_choices.add_child(button)
		choice_buttons.append(button)
	_choices.hide()


func _get_sentences() -> Array[String]:
	var current: Array[String] = []
	if not lines.is_empty():
		current.append(lines[sentence_index])
	return current


func _refresh_labels() -> void:
	# Steam persona names are literal labels, including names matching a key.
	_title_label.text = speaker_name
	_title_label.add_theme_color_override("font_color", DIALOGUE_STYLE.SATAN)


func _update_click_area() -> void:
	if is_instance_valid(_laugh_audio):
		if is_instance_valid(voice_origin):
			_laugh_audio.global_position = voice_origin.global_position
		elif is_instance_valid(actor):
			_laugh_audio.global_position = actor.global_position


func _update_pointer_hover() -> void:
	pass


func _layout_modal() -> void:
	if is_instance_valid(_choices):
		_choices.vertical = get_viewport().get_visible_rect().size.x < 568.0
	super._layout_modal()


func continue_dialog() -> void:
	if not _open or _closing:
		return
	if _is_typing():
		super.continue_dialog()
	elif sentence_index + 1 < lines.size():
		sentence_index += 1
		_message = lines[sentence_index]
		_text_finished = false
		_typing_characters = 0.0
		_refresh_body_text()
		_body_label.visible_characters = 0
		_sync_dialog_audio()
	elif choice_labels.is_empty():
		close_dialog()


func _finish_sentence() -> void:
	super._finish_sentence()
	if sentence_index + 1 == lines.size() and not choice_labels.is_empty() and is_instance_valid(_choices):
		_choices.show()
		_layout_modal()
		choice_buttons[0].grab_focus()


func cancel() -> void:
	_open = false
	_closing = false
	_cancel_panel_swipe()
	_laugh_audio.set_laughing(false)
	_layer.hide()


func _choose(index: int) -> void:
	if not _open or _closing or not _choices.visible or selected_choice >= 0:
		return
	selected_choice = index
	for button in choice_buttons:
		button.disabled = true
	close_dialog()


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if _choices.visible and not _closing:
		# Mouse/Enter selection belongs to the actual GUI buttons. Space cannot
		# accidentally accept a choice while the player is still punching.
		if event is InputEventKey and event.keycode in [KEY_SPACE, KEY_ESCAPE]:
			get_viewport().set_input_as_handled()
		return
	var advance: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	advance = advance or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER])
	if advance:
		continue_dialog()
	if event is InputEventKey or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# An interrupted focus must not silently pick either ending.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(_laugh_audio):
		_laugh_audio.set_laughing(false)
