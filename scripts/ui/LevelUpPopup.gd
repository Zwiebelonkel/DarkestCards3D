extends CanvasLayer

const FONT := preload("res://fonts/VCR_OSD_MONO_1.001.ttf")
var panel: PanelContainer
var title: Label
var reward: Label
var _tween: Tween
var _level := 1
var _coins := 0


func _ready() -> void:
	layer = 30
	panel = PanelContainer.new()
	panel.name = "LevelUpToast"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -386
	panel.offset_right = -26
	panel.offset_top = 110
	panel.offset_bottom = 194
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.03, 0.025, 0.94)
	style.border_color = Color("a18b53")
	style.set_border_width_all(1)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	title = _label(22, Color("e5d6b6"))
	title.clip_text = true
	reward = _label(18, Color("bba66d"))
	box.add_child(title)
	box.add_child(reward)
	panel.hide()
	GameCurrency.level_up.connect(_on_level_up)
	Localization.locale_changed.connect(_refresh_text)


func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _on_level_up(level: int, coins_bonus: int) -> void:
	# A single XP award can cross several levels. Keep one small popup and
	# aggregate the bonuses without delaying or consuming gameplay input.
	_coins = (_coins if panel.visible else 0) + coins_bonus
	_level = level
	_refresh_text()
	if _tween != null:
		_tween.kill()
	panel.modulate.a = 0.0
	panel.show()
	_tween = create_tween()
	_tween.tween_property(panel, "modulate:a", 1.0, 0.18)
	_tween.tween_interval(3.2)
	_tween.tween_property(panel, "modulate:a", 0.0, 0.3)
	_tween.tween_callback(panel.hide)


func _refresh_text() -> void:
	title.text = Localization.format_text("LEVEL UP · LEVEL %d", [_level])
	reward.text = Localization.format_text("+%d Soul Coins", [_coins])
