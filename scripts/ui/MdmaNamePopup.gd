extends CanvasLayer
## Readable, volume-independent companion to the spoken MDMA clues.

const FONT := preload("res://fonts/VCR_OSD_MONO_1.001.ttf")
const FONT_SIZE := 46
const POP_TIME := 0.38
const FADE_TIME := 0.42

var current_name := ""
var elapsed := 0.0
var duration := 0.0
var _word: Control
var _letters: Array[Label] = []
var _rest_positions: Array[Vector2] = []


func _ready() -> void:
	layer = 128 # Above the psychedelic screen pass, so the clue stays readable.
	_word = Control.new()
	_word.name = "FloatingName"
	_word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_word)
	clear()


func show_name(value: String, lifetime: float) -> void:
	clear()
	current_name = value
	duration = maxf(lifetime, POP_TIME + FADE_TIME)
	var cursor := 0.0
	for character in value:
		var letter := Label.new()
		letter.text = character
		letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		letter.add_theme_font_override("font", FONT)
		letter.add_theme_font_size_override("font_size", FONT_SIZE)
		letter.add_theme_color_override("font_color", Color(1.0, 0.93, 0.86))
		letter.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.04, 0.95))
		letter.add_theme_constant_override("outline_size", 5)
		letter.add_theme_color_override("font_shadow_color", Color(0.65, 0.16, 0.35, 0.7))
		letter.add_theme_constant_override("shadow_offset_x", 2)
		letter.add_theme_constant_override("shadow_offset_y", 4)
		_word.add_child(letter)
		letter.size = letter.get_minimum_size()
		letter.pivot_offset = letter.size * 0.5
		_letters.append(letter)
		_rest_positions.append(Vector2(cursor, 0.0))
		cursor += letter.size.x + 2.0
	_word.size = Vector2(maxf(cursor - 2.0, 0.0), FONT_SIZE * 1.5)
	_word.pivot_offset = _word.size * 0.5
	show()
	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		clear()
		return
	var screen := get_viewport().get_visible_rect().size
	var screen_scale := minf(screen.x / 1280.0, screen.y / 720.0)
	var entry := clampf(elapsed / POP_TIME, 0.0, 1.0)
	# A small overshoot gives the upward entrance a soft pop.
	var back := entry - 1.0
	var pop := 1.0 + 2.2 * back * back * back + 1.2 * back * back
	_word.scale = Vector2.ONE * screen_scale * lerpf(0.78, 1.0, pop)
	_word.position = Vector2(screen.x * 0.5,
		lerpf(screen.y + _word.size.y * screen_scale, screen.y * 0.82, pop)) - _word.pivot_offset
	var fade_in := smoothstep(0.0, 0.14, elapsed)
	var fade_out := smoothstep(0.0, FADE_TIME, duration - elapsed)
	_word.modulate.a = fade_in * fade_out
	for index in range(_letters.size()):
		var letter := _letters[index]
		var phase := float(index) * 0.85
		letter.position = _rest_positions[index] + Vector2(
			sin(elapsed * 2.6 + phase) * 2.0,
			sin(elapsed * 3.8 + phase) * 7.0)
		letter.rotation = sin(elapsed * 2.1 + phase) * 0.045
		letter.scale = Vector2.ONE * (1.0 + sin(elapsed * 3.0 + phase) * 0.035)


func clear() -> void:
	current_name = ""
	elapsed = 0.0
	duration = 0.0
	for letter in _letters:
		letter.free()
	_letters.clear()
	_rest_positions.clear()
	hide()
	set_process(false)
