extends Node3D

const FONT := preload("res://fonts/VCR_OSD_MONO_1.001.ttf")
const INK := Color("#35251c")
const RED_INK := Color("#992626")
const FADED_INK := Color("#68513c")
const TAB_HEIGHT := 38.0
const ROLLER_RADIUS := 8.0
const PANEL_DEPTH := 1.0
const SCROLL_SHADER := preload("res://assets/shader/combat_log_roller.gdshader")

var history: Array[Dictionary] = []
var presented_count := -1
var personal_draws := {}
var visor: LevelProgress
var enemy_side := "enemy"
var concealed := false
var _opened := false
var _unrolled := 0.0
var _rendered := 0
var _page := SubViewport.new()
var _lines := RichTextLabel.new()
var _notice := Label.new()
var _title := Label3D.new()
var _paper := MeshInstance3D.new()
var _paper_mesh := QuadMesh.new()
var _paper_material := ShaderMaterial.new()
var _spindle := Node3D.new()
var _tab_rect := Rect2()
var _sheet_rect := Rect2()
var _camera: Camera3D
var _width := 1.0
var _page_height := 1.0
var _last_width := -1.0
var _mouse_dragging := false


func _ready() -> void:
	_camera = get_parent() as Camera3D
	_page.name = "ParchmentViewport"
	_page.disable_3d = true
	_page.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_page)
	_build_page()
	_build_mount()
	Localization.locale_changed.connect(_invalidate_text)
	_invalidate_text()
	hide()


func _build_mount() -> void:
	var iron := _scroll_material(Color("#30292a"), 83)
	var brass := _scroll_material(Color("#ac8044"), 84)
	var wood := _scroll_material(Color("#79583e"), 86)
	var case_mesh := BoxMesh.new()
	case_mesh.size = Vector3(1, 33, 12)
	_make_mesh(self, case_mesh, iron, Vector3(0, -16.5, 0), "Case")
	var trim_mesh := BoxMesh.new()
	trim_mesh.size = Vector3(1, 24, 2)
	_make_mesh(self, trim_mesh, brass, Vector3(0, -17, 7), "BrassTrim")
	var inset_mesh := BoxMesh.new()
	inset_mesh.size = Vector3(1, 20, 2)
	_make_mesh(self, inset_mesh, _scroll_material(Color("#30292a"), 85), Vector3(0, -17, 9), "Inset")
	_title.name = "Engraving"
	_title.font = FONT
	_title.font_size = 27
	_title.pixel_size = 0.65
	_title.modulate = Color("#ffe4ac")
	_title.outline_size = 0
	_title.no_depth_test = true
	_title.render_priority = 88
	_title.position = Vector3(0, -16, 11)
	add_child(_title)

	_paper.name = "Parchment"
	_paper.mesh = _paper_mesh
	_paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paper_material.shader = SCROLL_SHADER
	_paper_material.render_priority = 82
	_paper_material.set_shader_parameter("is_parchment", true)
	_paper_material.set_shader_parameter("page_texture", _page.get_texture())
	_paper.material_override = _paper_material
	add_child(_paper)

	_spindle.name = "Spindle"
	add_child(_spindle)
	var core := CylinderMesh.new()
	core.top_radius = ROLLER_RADIUS
	core.bottom_radius = ROLLER_RADIUS
	core.height = 1
	core.radial_segments = 24
	var roller := _make_mesh(_spindle, core, wood, Vector3.ZERO, "Roller")
	roller.rotation_degrees.z = 90
	var caps := _scroll_material(Color("#ac8044"), 87)
	for side: int in [-1, 1]:
		var cap := CylinderMesh.new()
		cap.top_radius = 10
		cap.bottom_radius = 10
		cap.height = 9
		cap.radial_segments = 16
		var knob := _make_mesh(_spindle, cap, caps, Vector3(side, 0, 0), "LeftCap" if side < 0 else "RightCap")
		knob.rotation_degrees.z = 90


func _make_mesh(parent: Node3D, mesh: Mesh, material: Material, point: Vector3, mesh_name: String) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = point
	parent.add_child(instance)
	return instance


func _scroll_material(color: Color, priority: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SCROLL_SHADER
	material.render_priority = priority
	material.set_shader_parameter("tint", color)
	return material


func _build_page() -> void:
	var base := Panel.new()
	var paper_style := StyleBoxFlat.new()
	paper_style.bg_color = Color("#dfcba6")
	paper_style.border_color = Color("#9c815b")
	paper_style.border_width_left = 4
	paper_style.border_width_right = 4
	base.add_theme_stylebox_override("panel", paper_style)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fibers := FastNoiseLite.new()
	fibers.frequency = 0.095
	var paper_grain := NoiseTexture2D.new()
	paper_grain.width = 256
	paper_grain.height = 256
	paper_grain.seamless = true
	paper_grain.noise = fibers
	var stain := Gradient.new()
	stain.colors = PackedColorArray([Color("#61422155"), Color("#a7773d08"), Color("#f6e8c92a")])
	stain.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	paper_grain.color_ramp = stain
	var grain := TextureRect.new()
	grain.texture = paper_grain
	grain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grain.stretch_mode = TextureRect.STRETCH_TILE
	grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.add_child(grain)
	grain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var printed_font := FontVariation.new()
	printed_font.base_font = FONT
	printed_font.variation_embolden = 0.45
	_lines.add_theme_font_override("normal_font", printed_font)
	var heading_font := FontVariation.new()
	heading_font.base_font = FONT
	heading_font.variation_embolden = 0.9
	_lines.add_theme_font_override("bold_font", heading_font)
	_lines.add_theme_color_override("default_color", INK)
	_lines.add_theme_constant_override("line_separation", 3)
	_lines.scroll_following = true
	_lines.mouse_force_pass_scroll_events = false
	base.add_child(_lines)
	_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lines.offset_left = 13
	_lines.offset_top = 9
	_lines.offset_right = -13
	_lines.offset_bottom = -12
	_notice.text = "Kampflog verdeckt"
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.add_theme_color_override("font_color", INK)
	_notice.add_theme_font_override("font", FONT)
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.add_child(_notice)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_notice.offset_left = 13
	_notice.offset_top = 9


func _invalidate_text() -> void:
	_lines.clear()
	_rendered = 0
	_title.text = Localization.text("Kampflog").to_upper()
	if _width > 1:
		Localization.fit_text_3d(_title, _width - 20)


func reset() -> void:
	presented_count = -1
	personal_draws.clear()
	_invalidate_text()
	_lines.scroll_to_line(0)
	hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_node_ready():
		hide()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and is_node_ready() and not is_visible_in_tree():
		_stow()
	elif what in [NOTIFICATION_WM_MOUSE_EXIT, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and is_node_ready():
		_stow()


func _stow() -> void:
	_opened = false
	_unrolled = 0.0
	_mouse_dragging = false
	_page.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_place_sheet()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_camera):
		return
	_update_mount()
	var pointer := get_viewport().get_mouse_position()
	_opened = _mouse_dragging or _tab_rect.has_point(pointer) or (_opened and _sheet_rect.has_point(pointer))
	var next := move_toward(_unrolled, 1.0 if _opened else 0.0, delta * (3.4 if _opened else 4.5))
	if next != _unrolled:
		_unrolled = next
		_place_sheet()
	_page.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _unrolled > 0 else SubViewport.UPDATE_DISABLED
	_lines.visible = not concealed
	_notice.visible = concealed
	if _unrolled > 0.0 and not concealed:
		var count := history.size() if presented_count < 0 else mini(history.size(), presented_count)
		while _rendered < count:
			_append_line(history[_rendered])
			_rendered += 1


func _update_mount() -> void:
	var view := get_viewport().get_visible_rect().size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var edge := visor.get_panel_left_edge() if is_instance_valid(visor) else view.x * 0.32
	var right := maxf(edge - 10.0, view.x * 0.12)
	_width = maxf(32.0, floorf(minf(right - 16.0, clampf(view.x * 0.33, 220.0, 410.0))))
	_page_height = clampf(floorf(view.y * 0.52), 100.0, 500.0)
	_tab_rect = Rect2(right - _width, 0, _width, TAB_HEIGHT + ROLLER_RADIUS + 2)
	_sheet_rect = Rect2(_tab_rect.position, Vector2(_width, _tab_rect.size.y + _page_height))

	var depth := maxf(PANEL_DEPTH, _camera.near * 5.0)
	var center := Vector2(_tab_rect.get_center().x, 0.0)
	var anchor := _camera.to_local(_camera.project_position(center, depth))
	var pixel := _camera.to_local(_camera.project_position(center + Vector2.RIGHT, depth))
	position = anchor
	scale = Vector3.ONE * anchor.distance_to(pixel)
	if _page.size != Vector2i(int(_width), int(_page_height)):
		_page.size = Vector2i(int(_width), int(_page_height))
		_lines.add_theme_font_size_override("normal_font_size", clampi(roundi(view.y / 41.0), 16, 22))
		_place_sheet()
	if _width != _last_width:
		_last_width = _width
		get_node("Case").scale.x = _width
		get_node("BrassTrim").scale.x = _width - 8
		get_node("Inset").scale.x = _width - 12
		_spindle.get_node("Roller").scale.y = _width - 12
		_spindle.get_node("LeftCap").position.x = -_width * 0.5 + 6
		_spindle.get_node("RightCap").position.x = _width * 0.5 - 6
		Localization.fit_text_3d(_title, _width - 20)


func _place_sheet() -> void:
	var progress := smoothstep(0.0, 1.0, _unrolled)
	var height := _page_height * progress
	# The ends of the scroll remain physical as its paper is fed off the spindle.
	_paper.visible = height > 0.5
	_paper_mesh.size = Vector2(maxf(_width - 12.0, 1.0), maxf(height, 1.0))
	_paper.position = Vector3(0, -TAB_HEIGHT - height * 0.5, 0)
	_paper_material.set_shader_parameter("unrolled_fraction", progress)
	_spindle.position = Vector3(0, -TAB_HEIGHT - height + 1.0, 7.0)
	_spindle.rotation.x = height / ROLLER_RADIUS
	rotation_degrees.x = 8.0 * sin(progress * PI)


func get_global_rect() -> Rect2:
	var rect := _tab_rect
	rect.size.y += _page_height * smoothstep(0.0, 1.0, _unrolled)
	return rect


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventMouse:
		return
	var pointer: Vector2 = event.position
	var inside := get_global_rect().has_point(pointer)
	if not inside and not _mouse_dragging:
		return
	if _unrolled > 0.95 and not concealed:
		var mapped := event.duplicate() as InputEventMouse
		var actual_width := _width - 12.0
		var left := _tab_rect.position.x + 6.0
		mapped.position = Vector2((pointer.x - left) * _width / actual_width, pointer.y - TAB_HEIGHT)
		mapped.global_position = mapped.position
		_page.push_input(mapped, true)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_mouse_dragging = event.pressed and _unrolled > 0.95 and not concealed
		get_viewport().set_input_as_handled()


func _entry_ink(entry: Dictionary) -> Color:
	return RED_INK if entry.get("side", "") == enemy_side else INK


func _append_line(entry: Dictionary) -> void:
	if _rendered > 0:
		_lines.newline()
	var seconds := int(entry["seconds"])
	var ink := _entry_ink(entry)
	_lines.push_color(ink if ink == RED_INK else FADED_INK)
	_lines.add_text("%02d:%02d  " % [floori(seconds / 60.0), seconds % 60])
	_lines.pop()
	_lines.push_color(ink)
	var heading := bool(entry.get("heading", false))
	if heading:
		_lines.push_bold()
	var args: Array = entry["args"].duplicate()
	for index in range(args.size()):
		var arg: Variant = args[index]
		if arg is Dictionary and arg.has("card"):
			var card_name := Localization.text(str(arg.card))
			args[index] = "%s\u00a0[%d]" % [card_name, arg.slot] if int(arg.slot) > 0 else card_name
	_lines.add_text(Localization.format_text(entry["source"], args))
	if heading:
		_lines.pop()
	_lines.pop()
	if personal_draws.has(_rendered):
		var names := PackedStringArray()
		for card_name: String in personal_draws[_rendered]:
			names.append(Localization.text(card_name))
		_lines.push_color(FADED_INK)
		_lines.add_text("  " + Localization.format_text("Gezogen: %s", [", ".join(names)]))
		_lines.pop()
