extends CanvasLayer

const FONT := preload("res://fonts/VCR_OSD_MONO_1.001.ttf")
const TIPS: Array[Dictionary] = [
	{"title": "Umschauen", "body": "Mit A / D oder den seitlichen Pfeilen drehst du dich im Raum. Bewege die Maus über einen Bildschirm, um näher hinzusehen."},
	{"title": "Karten ansehen", "body": "Klicke eine Karte an, um ihre Werte zu lesen. Halte die linke Maustaste und ziehe, um sie zu drehen. Mit dem Mausrad blätterst du weiter."},
	{"title": "Augen offen halten", "body": "Im Raum sind anklickbare Objekte versteckt. Probiere auch unscheinbare Dinge aus – manche verraten ihre Geheimnisse erst nach einem Klick."},
	{"title": "Am Bildschirmrand", "body": "Maus ganz nach oben: Level, XP und Münzen. Maus ganz nach unten: Schlüssel und Gegenstände. J öffnet dein Journal, Esc das Pausenmenü."},
]

var context_available: Callable
var panel: PanelContainer
var title: Label
var body: Label
var next_button: Button
var top_hint: Label
var bottom_hint: Label
var _shown_step := -1
var _elapsed := 0.0


func _ready() -> void:
	layer = 20
	panel = PanelContainer.new()
	panel.name = "ControlsHint"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -285
	panel.offset_right = 285
	panel.offset_top = -206
	panel.offset_bottom = -32
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.025, 0.025, 0.92)
	style.border_color = Color("6b6050")
	style.set_border_width_all(1)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	title = _label(22)
	box.add_child(title)
	body = _label(18)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	next_button = Button.new()
	next_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	next_button.flat = true
	next_button.focus_mode = Control.FOCUS_NONE
	next_button.add_theme_font_override("font", FONT)
	next_button.add_theme_font_size_override("font_size", 17)
	next_button.pressed.connect(_advance)
	box.add_child(next_button)
	top_hint = _edge_hint(true)
	bottom_hint = _edge_hint(false)
	Localization.locale_changed.connect(_refresh_text)
	_set_visible(false)


func _label(font_size: int) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("e5d6b6"))
	return label


func _edge_hint(top: bool) -> Label:
	var hint := _label(18)
	add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP if top else Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -240
	hint.offset_right = 240
	hint.offset_top = 10 if top else -30
	hint.offset_bottom = 36 if top else -4
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_shadow_color", Color.BLACK)
	hint.add_theme_constant_override("shadow_offset_x", 2)
	hint.add_theme_constant_override("shadow_offset_y", 2)
	return hint


func _process(delta: float) -> void:
	var step := GameCurrency.controls_tutorial_step
	var available := step < TIPS.size() and GameCurrency.greeting_completed and not get_tree().paused and not GameCurrency.is_training_session() and not NetworkManager.has_active_session() and (not context_available.is_valid() or bool(context_available.call()))
	_set_visible(available)
	if not available:
		return
	if _shown_step != step:
		_shown_step = step
		_elapsed = 0.0
		_refresh_text()
	# Loading a shader or returning after a long frame must not skip a hint.
	_elapsed += minf(delta, 0.25)
	if _elapsed >= 12.0:
		_advance()


func _advance() -> void:
	if panel.visible and GameCurrency.advance_controls_tutorial(_shown_step):
		_elapsed = 0.0
		_set_visible(false)


func _set_visible(value: bool) -> void:
	panel.visible = value
	top_hint.visible = value and GameCurrency.controls_tutorial_step == 3
	bottom_hint.visible = top_hint.visible


func _refresh_text() -> void:
	var step := GameCurrency.controls_tutorial_step
	if step < 0 or step >= TIPS.size():
		return
	title.text = Localization.format_text("%s · %d / %d", [Localization.localized_arg(TIPS[step]["title"]), step + 1, TIPS.size()])
	body.text = Localization.text(TIPS[step]["body"])
	next_button.text = Localization.text("Verstanden" if step == TIPS.size() - 1 else "Weiter")
	top_hint.text = Localization.text("↑ Level / XP / Münzen")
	bottom_hint.text = Localization.text("↓ Schlüssel / Gegenstände")
