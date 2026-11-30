extends TextureRect
## Decorative, noninteractive previews reuse the inventory's centered item scenes.
## Each preview uses a 128px transparent world and renders only while on screen.

var model_scene: PackedScene
var spin_speed := 0.5
var pivot: Node3D
var render_view: SubViewport


func _ready() -> void:
	name = "RotatingProp"
	size = Vector2(96, 96)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	render_view = SubViewport.new()
	render_view.size = Vector2i(128, 128)
	render_view.transparent_bg = true
	render_view.own_world_3d = true
	render_view.gui_disable_input = true
	render_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(render_view)
	texture = render_view.get_texture()
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.85, 0.88, 1.0)
	environment.environment.ambient_light_energy = 0.65
	render_view.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -30, 0)
	light.light_energy = 1.6
	light.shadow_enabled = false
	render_view.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.5
	camera.position = Vector3(0, 0, 4)
	camera.current = true
	render_view.add_child(camera)
	pivot = Node3D.new()
	pivot.rotation_degrees = Vector3(-12, 20, 8)
	render_view.add_child(pivot)
	var model := model_scene.instantiate() as Node3D
	var bounds: AABB = model.get_meta("display_bounds", AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE))
	var fit := 1.6 / maxf(bounds.size.length(), 0.01)
	model.scale = Vector3.ONE * fit
	model.position = -bounds.get_center() * fit
	pivot.add_child(model)


func _process(delta: float) -> void:
	var on_screen := is_visible_in_tree() and get_global_rect().intersects(get_viewport_rect())
	render_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on_screen else SubViewport.UPDATE_DISABLED
	if on_screen:
		pivot.rotate_y(delta * spin_speed)
