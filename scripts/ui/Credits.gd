extends Control
## Standalone credits. Read the active profile once; never modify progression.

const PROFILE := preload("res://scripts/autoload/PlayerProfile.gd")
const MAIN_MENU := "res://scenes/main/MainMenu.tscn"
const FONT := preload("res://fonts/VCR_OSD_MONO_1.001.ttf")
const STICKER_CARDS := ["eg", "chicken", "ant", "tree", "credit_card", "living_yarn", "big_yarn", "yarn", "burned_cigarette", "mini_man", "harald", "alpaka", "bat", "pepe", "brick", "angry_goose"]
const CARD_ART := preload("res://scripts/ui/CreditsCardArt.gd")
const PROP_PREVIEW := preload("res://scripts/ui/CreditsProp.gd")
const PROP_SCENES := [
	preload("res://scenes/props/story_items/ToiletPaper.tscn"),
	preload("res://scenes/props/story_items/JesterEye.tscn"),
	preload("res://scenes/props/story_items/HolyWater.tscn"),
	preload("res://scenes/props/story_items/Crucifix.tscn"),
	preload("res://scenes/props/story_items/SilverBullet.tscn"),
]

## Optional names/roles, one entry per line, editable in the inspector.
@export_multiline var contributors := ""
@export_multiline var special_thanks := "Allen, die DarkestCards gespielt haben.\nAllen, die getestet, Fehler gemeldet und Ideen geteilt haben.\nUnd dir, dass du bis zum Ende geblieben bist."
## Zero synchronizes the roll with the ending song.
@export_range(0.0, 600.0) var scroll_duration := 0.0

@onready var window: Control = %RollWindow
@onready var roll: VBoxContainer = %Roll
@onready var music: AudioStreamPlayer = %EndingSong
@onready var menu_button: Button = %MenuButton

var _elapsed := 0.0
var _duration := 1.0
var _leaving := false
var _end_label: Label
var _sticker_rng := RandomNumberGenerator.new()
var _sticker_rows := 0
var _remaining_stickers: Array = []
var _remaining_props: Array = []
var _total_sticker_rows := 8


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = Theme.new()
	theme.default_font = FONT
	menu_button.text = Localization.text("Hauptmenü")
	menu_button.pressed.connect(return_to_menu)
	menu_button.grab_focus()
	_sticker_rng.randomize()
	_remaining_stickers = STICKER_CARDS.duplicate()
	_remaining_props = PROP_SCENES.duplicate()
	_total_sticker_rows = 8 if contributors.strip_edges().is_empty() else 9
	_build_roll()
	Localization.locale_changed.connect(_refresh_locale)
	_duration = scroll_duration if scroll_duration > 0.0 else maxf(music.stream.get_length(), 30.0)
	resized.connect(_layout_roll)
	_layout_roll.call_deferred()
	# The source MP3 is imported as looping for other uses.
	var song := music.stream.duplicate() as AudioStreamMP3
	song.loop = false
	music.stream = song
	music.play()


func _build_roll() -> void:
	var stats := PROFILE.snapshot()
	_heading("DARKEST CARDS", 48)
	_line("Abspann", 22, Color(0.63, 0.51, 0.35))
	_sticker_row(100)
	_heading("Deine Reise")
	_stat("Spielstand", str(stats.slot))
	_stat("Level", str(stats.level))
	var seconds := maxi(int(PlaytimeManager.elapsed_seconds), 0)
	_stat("Globale Spielzeit", "%02d:%02d:%02d" % [seconds / 3600, (seconds / 60) % 60, seconds % 60])
	_sticker_row()
	_stat("Soul Coins", GameCurrency.format_coins(stats.coins))
	_stat("Karten insgesamt", str(stats.collection_count))
	_stat("Kampfkartentypen", "%d / %d" % [stats.combat_types, stats.combat_catalog_count])
	_sticker_row()
	_stat("Sonderkartentypen", "%d / %d" % [stats.special_types, stats.special_catalog_count])
	_stat("Holo-Karten insgesamt", str(stats.holo_collection_count))
	_stat("Karten im Deck", "%d / %d" % [stats.deck_count, stats.deck_capacity])
	_sticker_row()
	_stat("Gesamtstärke", str(stats.deck_strength))
	_stat("Gekaufte Stat-Upgrades", str(stats.stat_purchases))
	_sticker_row()
	if not contributors.strip_edges().is_empty():
		_heading("Mitwirkende")
		for entry in contributors.split("\n"):
			_line(entry)
		_sticker_row()
	_heading("Musik")
	_line("Ending Song", 30)
	_sticker_row()
	_heading("Besonderer Dank")
	for entry in special_thanks.split("\n"):
		_line(entry)
	_sticker_row()
	_heading("Entwickelt mit")
	_line("Godot Engine", 30)
	_sticker_row(120)
	_end_label = _heading("Danke fürs Spielen.", 38)


func _heading(source: String, font_size: int = 30) -> Label:
	return _line(source, font_size, Color(0.86, 0.73, 0.49))


func _line(value: String, font_size: int = 23, color: Color = Color(0.76, 0.74, 0.70)) -> Label:
	var label := Label.new()
	label.set_meta("credits_source", value)
	label.text = Localization.text(value)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll.add_child(label)
	return label


func _stat(source: String, value: String) -> void:
	var label := _line(source)
	label.set_meta("credits_suffix", "   ·   " + value)
	label.text += "   ·   " + value


func _refresh_locale() -> void:
	menu_button.text = Localization.text("Hauptmenü")
	for child in roll.get_children():
		if child is Label:
			child.text = Localization.text(str(child.get_meta("credits_source", ""))) + str(child.get_meta("credits_suffix", ""))


func _sticker_row(height: float = 110.0) -> void:
	# Dedicated breathing room keeps the decorations clear of translated text.
	# A local RNG leaves gameplay randomness untouched.
	var row := Control.new()
	row.name = "StickerRow"
	row.custom_minimum_size.y = height
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll.add_child(row)
	# Distribute finite pools across the whole roll; never reuse an asset.
	var remaining_rows := maxi(_total_sticker_rows - _sticker_rows, 1)
	var sticker_quota := ceili(float(_remaining_stickers.size()) / float(remaining_rows))
	var show_prop := not _remaining_props.is_empty() and (_sticker_rows % 2 == 0 or _remaining_props.size() >= remaining_rows)
	for lane in range(3):
		if lane == 1:
			if not show_prop:
				continue
			var preview := PROP_PREVIEW.new()
			preview.model_scene = _remaining_props.pop_at(_sticker_rng.randi_range(0, _remaining_props.size() - 1))
			preview.spin_speed = _sticker_rng.randf_range(0.4, 0.7)
			row.add_child(preview)
			preview.anchor_left = 0.5
			preview.anchor_right = 0.5
			preview.position = Vector2(-48.0, (height - 96.0) * 0.5)
			continue
		if sticker_quota <= 0 or _remaining_stickers.is_empty():
			continue
		sticker_quota -= 1
		var index := _sticker_rng.randi_range(0, _remaining_stickers.size() - 1)
		var card_id: String = _remaining_stickers.pop_at(index)
		var card: Dictionary = CardDatabase.cards_by_id.get(card_id, {})
		var texture := load(str(card.get("image", ""))) as Texture2D
		if texture == null:
			continue
		var sticker := CARD_ART.new()
		sticker.name = "Sticker"
		sticker.set_meta("credits_card", card_id)
		sticker.configure(texture, card)
		sticker.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sticker.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sticker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sticker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var edge := _sticker_rng.randf_range(64.0, 88.0)
		sticker.size = Vector2.ONE * edge
		sticker.pivot_offset = sticker.size * 0.5
		sticker.rotation_degrees = _sticker_rng.randf_range(-16.0, 16.0)
		row.add_child(sticker)
		var x := (float(lane) + 0.5) / 3.0 + _sticker_rng.randf_range(-0.035, 0.035)
		sticker.anchor_left = x
		sticker.anchor_right = x
		sticker.position = Vector2(-edge * 0.5, (height - edge) * 0.5 + _sticker_rng.randf_range(-5.0, 5.0))
	_sticker_rows += 1


func _layout_roll() -> void:
	# Work in a 720px-high design space; preserve progress on resize.
	var factor := maxf(size.y / 720.0, 0.1)
	roll.scale = Vector2.ONE * factor
	roll.size.x = window.size.x / factor
	roll.position.x = 0.0


func _process(delta: float) -> void:
	if _end_label == null:
		return
	_elapsed = minf(_elapsed + delta, _duration)
	var end_center := (_end_label.position.y + _end_label.size.y * 0.5) * roll.scale.y
	var start_y := window.size.y * 0.85
	var end_y := window.size.y * 0.5 - end_center
	roll.position.y = lerpf(start_y, end_y, _elapsed / _duration)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_menu()


func return_to_menu() -> void:
	if _leaving:
		return
	_leaving = true
	menu_button.disabled = true
	var fade := create_tween()
	fade.tween_property(music, "volume_db", -60.0, 0.35)
	await fade.finished
	var error := get_tree().change_scene_to_file(MAIN_MENU)
	if error != OK:
		_leaving = false
		menu_button.disabled = false
		music.volume_db = 0.0
		push_error("Could not open main menu: " + error_string(error))
