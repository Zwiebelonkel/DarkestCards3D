extends Node3D

const PAGE_PIXELS := Vector2i(512, 672)
const SPREAD_PIXELS := Vector2i(PAGE_PIXELS.x * 2, PAGE_PIXELS.y)
const PIXEL_SIZE := 0.0055
const PAGE_CENTERS := [Vector3(-1.66, 0.13, 0.10), Vector3(1.66, 0.13, 0.10)]
const INK := Color("30251d")
const PEN_RADIUS := 2.4
const ERASER_RADIUS := 14.0

var erasing := false
var _save_path := ""
var _ink: Image
var _texture: ImageTexture
var _dirty := false
var _drawing := false
var _last_point := Vector2.INF


func _ready() -> void:
	set_process(false)
	SaveSlots.slots_changed.connect(_on_slots_changed)


func show_pages() -> void:
	var path := SaveSlots.get_save_path(SaveManager.NOTEBOOK_FILE)
	if _save_path != path:
		_load_ink(path)
	show()


func _on_slots_changed() -> void:
	if not _save_path.is_empty():
		_load_ink(SaveSlots.get_save_path(SaveManager.NOTEBOOK_FILE))


func _load_ink(path: String) -> void:
	_save_path = path
	_drawing = false
	_last_point = Vector2.INF
	_dirty = false
	_ink = Image.new()
	if FileAccess.file_exists(path) and _ink.load(path) == OK and _ink.get_size() == SPREAD_PIXELS:
		_ink.convert(Image.FORMAT_RGBA8)
	else:
		_ink = Image.create_empty(SPREAD_PIXELS.x, SPREAD_PIXELS.y, false, Image.FORMAT_RGBA8)
		_ink.fill(Color(INK, 0.0))
	if _texture != null:
		_texture.update(_ink)
		return
	_texture = ImageTexture.create_from_image(_ink)
	for page in range(PAGE_CENTERS.size()):
		var sprite := Sprite3D.new()
		sprite.texture = _texture
		sprite.region_enabled = true
		sprite.region_rect = Rect2(Vector2(page * PAGE_PIXELS.x, 0), Vector2(PAGE_PIXELS))
		sprite.pixel_size = PIXEL_SIZE
		sprite.position = PAGE_CENTERS[page]
		sprite.shaded = true
		add_child(sprite)


func start_stroke(camera: Camera3D, screen_point: Vector2) -> void:
	var point := _page_point(camera, screen_point)
	if not point.is_finite():
		return
	_drawing = true
	_last_point = point
	_stamp(point)


func drag_stroke(camera: Camera3D, screen_point: Vector2, button_held: bool = true) -> void:
	if not _drawing:
		return
	if not button_held:
		finish_stroke()
		return
	var point := _page_point(camera, screen_point)
	if point.is_finite():
		if _last_point.is_finite() and _page_index(_last_point) == _page_index(point):
			var steps := ceili(_last_point.distance_to(point) / maxf(1.0, _brush_radius() * 0.5))
			for step in range(1, steps + 1):
				_stamp(_last_point.lerp(point, float(step) / steps))
		else:
			_stamp(point)
	_last_point = point


func finish_stroke() -> void:
	_drawing = false
	_last_point = Vector2.INF
	if not _dirty:
		return
	var temporary := _save_path + ".tmp"
	var error := _ink.save_png(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(temporary, _save_path)
	if error == OK:
		_dirty = false
	else:
		push_warning("Could not save journal notebook: " + error_string(error))


func _process(_delta: float) -> void:
	_texture.update(_ink)
	set_process(false)


func _page_point(camera: Camera3D, screen_point: Vector2) -> Vector2:
	if not get_viewport().get_visible_rect().has_point(screen_point):
		return Vector2.INF
	var normal := global_basis.z.normalized()
	var plane := Plane(normal, to_global(PAGE_CENTERS[0]))
	var hit: Variant = plane.intersects_ray(camera.project_ray_origin(screen_point), camera.project_ray_normal(screen_point))
	if hit == null:
		return Vector2.INF
	var local := to_local(hit)
	var size := Vector2(PAGE_PIXELS)
	for page in range(PAGE_CENTERS.size()):
		var offset: Vector3 = local - PAGE_CENTERS[page]
		var point := Vector2(offset.x, -offset.y) / PIXEL_SIZE + size * 0.5
		if Rect2(Vector2.ZERO, size).has_point(point):
			return point + Vector2(page * PAGE_PIXELS.x, 0)
	return Vector2.INF


func _page_index(point: Vector2) -> int:
	return floori(point.x / PAGE_PIXELS.x)


func _brush_radius() -> float:
	return ERASER_RADIUS if erasing else PEN_RADIUS


func _stamp(point: Vector2) -> void:
	var radius := _brush_radius()
	var page_start := _page_index(point) * PAGE_PIXELS.x
	var min_x := maxi(page_start, floori(point.x - radius))
	var max_x := mini(page_start + PAGE_PIXELS.x, ceili(point.x + radius))
	var min_y := maxi(0, floori(point.y - radius))
	var max_y := mini(PAGE_PIXELS.y, ceili(point.y + radius))
	var changed := false
	for y in range(min_y, max_y):
		for x in range(min_x, max_x):
			var coverage := clampf(radius - point.distance_to(Vector2(x + 0.5, y + 0.5)), 0.0, 1.0)
			var alpha := _ink.get_pixel(x, y).a
			var next_alpha := minf(alpha, 1.0 - coverage) if erasing else maxf(alpha, coverage)
			if roundi(next_alpha * 255.0) == roundi(alpha * 255.0):
				continue
			_ink.set_pixel(x, y, Color(INK, next_alpha))
			changed = true
	if changed:
		_dirty = true
		set_process(true)
