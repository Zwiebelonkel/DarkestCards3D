extends GridContainer

## Preview-only controls. MainMenu commits selection only when Play is pressed.
signal slot_selected(slot: int)

const WIDE_SLOT_HEIGHT := 104.0
const COMPACT_SLOT_HEIGHT := 64.0
var slot_buttons: Array[Button] = []
var _margins: Array[MarginContainer] = []
var _contents: Array[BoxContainer] = []
var _headings: Array[BoxContainer] = []
var _titles: Array[Label] = []
var _badges: Array[Label] = []
var _summaries: Array[Label] = []
var _selected_slot := 1
var _compact := false
var _narrow_columns := false


func _ready() -> void:
	columns = SaveSlots.SLOT_COUNT
	add_theme_constant_override("h_separation", 12)
	add_theme_constant_override("v_separation", 10)
	for slot in range(1, SaveSlots.SLOT_COUNT + 1):
		var button := Button.new()
		button.name = "Slot%d" % slot
		button.custom_minimum_size.y = WIDE_SLOT_HEIGHT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.theme_type_variation = &"MenuSaveSlot"
		button.pressed.connect(_on_pressed.bind(slot))
		add_child(button)
		slot_buttons.append(button)
		var margin := MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override("margin_left", 14)
		margin.add_theme_constant_override("margin_right", 14)
		margin.add_theme_constant_override("margin_top", 10)
		margin.add_theme_constant_override("margin_bottom", 10)
		button.add_child(margin)
		_margins.append(margin)
		var content := BoxContainer.new()
		content.vertical = true
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation", 5)
		margin.add_child(content)
		_contents.append(content)
		var heading := BoxContainer.new()
		heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(heading)
		_headings.append(heading)
		var title := _label(21, Color("e5d6b6"))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_child(title)
		_titles.append(title)
		var badge := _label(12, Color("ebc378"))
		badge.clip_text = false
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		heading.add_child(badge)
		_badges.append(badge)
		var summary := _label(16, Color("c5c5be"))
		summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(summary)
		_summaries.append(summary)
	resized.connect(_update_columns)
	_update_columns()


func refresh(selected_slot: int) -> void:
	_selected_slot = clampi(selected_slot, 1, SaveSlots.SLOT_COUNT)
	for index in range(slot_buttons.size()):
		var slot := index + 1
		var selected := slot == _selected_slot
		var summary := SaveSlots.get_slot_summary(slot)
		slot_buttons[index].set_pressed_no_signal(selected)
		_titles[index].text = Localization.format_text("save_slot_title", [slot])
		_badges[index].text = Localization.text("save_slot_selected") if selected else ""
		if bool(summary.get("exists", false)):
			_summaries[index].text = Localization.format_text("save_slot_stats", [
				int(summary.get("level", 1)), int(summary.get("xp", 0)),
				GameCurrency.format_coins(float(summary.get("coins", 0.0))), int(summary.get("card_count", 0)),
			])
		else:
			_summaries[index].text = Localization.text("save_slot_new")
		slot_buttons[index].tooltip_text = _titles[index].text + "\n" + _summaries[index].text


func _on_pressed(slot: int) -> void:
	refresh(slot)
	slot_selected.emit(slot)


func _update_columns() -> void:
	var compact := size.x > 0.0 and size.x < 640.0
	var narrow_columns := not compact and size.x >= 640.0 and size.x < 850.0
	if compact == _compact and narrow_columns == _narrow_columns:
		return
	_compact = compact
	_narrow_columns = narrow_columns
	columns = 1 if compact else SaveSlots.SLOT_COUNT
	for index in range(slot_buttons.size()):
		slot_buttons[index].custom_minimum_size.y = COMPACT_SLOT_HEIGHT if compact else WIDE_SLOT_HEIGHT
		_margins[index].add_theme_constant_override("margin_top", 6 if compact else 10)
		_margins[index].add_theme_constant_override("margin_bottom", 6 if compact else 10)
		_contents[index].vertical = not compact
		_contents[index].add_theme_constant_override("separation", 16 if compact else 5)
		_headings[index].vertical = compact
		_headings[index].custom_minimum_size.x = 148.0 if compact else 0.0
		_headings[index].add_theme_constant_override("separation", 0 if compact else 4)
		_badges[index].horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if compact else HORIZONTAL_ALIGNMENT_RIGHT
		_summaries[index].vertical_alignment = VERTICAL_ALIGNMENT_CENTER if compact else VERTICAL_ALIGNMENT_TOP
		_titles[index].add_theme_font_size_override("font_size", 16 if narrow_columns else 21)
		_badges[index].add_theme_font_size_override("font_size", 9 if narrow_columns else 12)
		_summaries[index].add_theme_font_size_override("font_size", 13 if narrow_columns else 16)


func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.clip_text = true
	return label
