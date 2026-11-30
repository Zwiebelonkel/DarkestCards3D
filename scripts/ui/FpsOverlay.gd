extends CanvasLayer

var _label: Label
var _elapsed := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	var root := Control.new()
	root.name = "Control"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_label = Label.new()
	_label.name = "Label"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.add_theme_font_override("font", Localization.FONT)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	root.add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_label.offset_left = -140
	_label.offset_right = -12
	_label.offset_top = 10
	_label.offset_bottom = 34
	SettingsManager.graphics_settings_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	visible = SettingsManager.show_fps
	set_process(visible)
	if visible:
		_label.text = "%d FPS" % Engine.get_frames_per_second()

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= 0.25:
		_elapsed = 0.0
		_label.text = "%d FPS" % Engine.get_frames_per_second()
