extends Node3D

## Persistent, card-local feedback. Each glyph cycles through the Secret rainbow
## palette; anchors inherit the printed numbers' movement and card orientation.
const FONT_RATIO := 0.82
const GAP_PIXELS := 5.0
const RAINBOW_SPEED := 0.72

var card: Card3D
var anchors: Array[Node3D] = []
var glyph_rows: Array = []
var amount := 0
var _elapsed := 0.0
var _active := false


func configure(owner_card: Card3D) -> void:
	card = owner_card
	for stat: Label3D in [card.attack_label, card.defense_label]:
		var anchor := Node3D.new()
		anchor.name = "ShinyBonus"
		stat.add_child(anchor)
		anchor.hide()
		anchors.append(anchor)
		glyph_rows.append([])
	set_process(false)


func show_bonus(value: int, animate: bool = true) -> void:
	if value <= 0:
		reset()
		return
	if _active and amount == value:
		sync_visibility()
		return
	amount = value
	_elapsed = 0.0 if animate else 0.2
	_active = true
	var text := "+%d" % value
	for row in range(anchors.size()):
		var stat := anchors[row].get_parent() as Label3D
		var glyphs: Array = glyph_rows[row]
		while glyphs.size() > text.length():
			var obsolete := glyphs.pop_back() as Label3D
			obsolete.hide()
			obsolete.queue_free()
		for index in range(text.length()):
			if index >= glyphs.size():
				var glyph := Label3D.new()
				glyph.name = "Glyph%d" % index
				glyph.shaded = false
				# Real objects such as the knife must occlude the printed bonus.
				glyph.no_depth_test = false
				glyph.render_priority = 8
				glyph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				glyph.outline_size = 4
				glyph.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				glyph.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				anchors[row].add_child(glyph)
				glyphs.append(glyph)
			var glyph := glyphs[index] as Label3D
			glyph.font = stat.font
			glyph.font_size = roundi(stat.font_size * FONT_RATIO)
			glyph.pixel_size = stat.pixel_size
			glyph.text = text[index]
	_animate(_elapsed)
	set_process(true)


func reset() -> void:
	_active = false
	amount = 0
	_elapsed = 0.0
	set_process(false)
	sync_visibility()


func sync_visibility() -> void:
	var show_bonus := _active and is_instance_valid(card) and not card.stats_hidden and not card.is_dead() and card._death_dissolve == null and not card.is_stack_decoration
	for anchor: Node3D in anchors:
		anchor.visible = show_bonus


func _process(delta: float) -> void:
	_elapsed += delta
	_animate(_elapsed)


func _animate(elapsed: float) -> void:
	if not is_instance_valid(card):
		reset()
		return
	var pop := lerpf(0.72, 1.12, clampf(elapsed / 0.08, 0.0, 1.0)) if elapsed < 0.08 else lerpf(1.12, 1.0, clampf((elapsed - 0.08) / 0.12, 0.0, 1.0))
	for row in range(anchors.size()):
		var anchor := anchors[row]
		var stat := anchor.get_parent() as Label3D
		var font: Font = stat.font if stat.font != null else ThemeDB.fallback_font
		var number_width := font.get_string_size(stat.text, HORIZONTAL_ALIGNMENT_LEFT, -1, stat.font_size).x * stat.pixel_size
		var width := 0.0
		var glyphs: Array = glyph_rows[row]
		for index in range(glyphs.size()):
			var glyph := glyphs[index] as Label3D
			glyph.position = Vector3(width, 0.0, 0.0)
			width += font.get_string_size(glyph.text, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph.font_size).x * glyph.pixel_size
			glyph.modulate = Color.from_hsv(fposmod(elapsed * RAINBOW_SPEED + index * 0.22, 1.0), 0.86, 1.0)
			glyph.outline_modulate = Color(0.035, 0.025, 0.05, 1.0)
		var gap := GAP_PIXELS * stat.pixel_size
		var x := number_width * 0.5 + gap
		if row == 0 and card.swarm_multiplier_label.visible:
			var swarm := card.swarm_multiplier_label
			var swarm_width := font.get_string_size(swarm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, swarm.font_size).x * swarm.pixel_size
			x = maxf(x, swarm.position.x + swarm_width + gap)
		if row == 1:
			# Keep the right-hand HP bonus inside the card by using its left side.
			x = -number_width * 0.5 - gap - width * pop
		anchor.position = Vector3(x, 0.0, 0.5)
		anchor.scale = Vector3.ONE * pop
	sync_visibility()
