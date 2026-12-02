extends RigidBody3D
## Local cosmetic litter. No inventory changes, picking, RPCs or gameplay RNG.

const DISSOLVE_SHADER := preload("res://assets/shader/dissolve.gdshader")
const HOLD_DURATION := 3.0
const DISSOLVE_DURATION := 0.8
const SIZE := Vector2(0.22, 0.28)
static var _texture: ImageTexture

var _elapsed := 0.0
var _material: ShaderMaterial
var _paper: MeshInstance3D


func _ready() -> void:
	add_to_group("used_toilet_paper")
	add_to_group("ps1_jitter_exempt")
	if _texture == null:
		_texture = _make_texture()
	_material = ShaderMaterial.new()
	_material.shader = DISSOLVE_SHADER
	_material.set_shader_parameter("albedo_texture_nearest", _texture)
	_material.set_shader_parameter("use_nearest_texture", true)
	_material.set_shader_parameter("roughness_amount", 1.0)
	_material.set_shader_parameter("specular_amount", 0.0)
	_material.set_shader_parameter("use_local_space", true)
	_material.set_shader_parameter("local_space_planar", true)
	_material.set_shader_parameter("dissolve_min_y", -SIZE.y * 0.5)
	_material.set_shader_parameter("dissolve_height", SIZE.y)
	_material.set_shader_parameter("noise_scale", 55.0)
	_material.set_shader_parameter("noise_influence", 0.24)
	_material.set_shader_parameter("border_color", Color(0.3, 0.17, 0.07))
	_material.set_shader_parameter("emission_intensity", 0.15)
	_paper = MeshInstance3D.new()
	_paper.name = "Paper"
	_paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paper.material_override = _material
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(6):
		var a := float(row) / 6.0
		var b := float(row + 1) / 6.0
		for uv: Vector2 in [Vector2(0, a), Vector2(0, b), Vector2(1, b), Vector2(0, a), Vector2(1, b), Vector2(1, a)]:
			surface.set_uv(uv)
			surface.add_vertex(Vector3((uv.x - 0.5) * SIZE.x, (0.5 - uv.y) * SIZE.y, sin(uv.y * PI) * 0.012))
	surface.generate_normals()
	_paper.mesh = surface.commit()
	add_child(_paper)


func launch(view: Transform3D) -> void:
	global_transform = Transform3D(view.basis * Basis.from_euler(Vector3(-0.25, 0.15, -0.18)), view * Vector3(0.08, -0.34, -0.6))
	var forward := -view.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.001:
		forward = Vector3.FORWARD
	linear_velocity = forward.normalized() * 3.6 + Vector3.UP * 1.8
	angular_velocity = view.basis * Vector3(3.0, -1.2, 2.0)
	sleeping = false


func _process(delta: float) -> void:
	_elapsed += delta
	var progress := clampf((_elapsed - HOLD_DURATION) / DISSOLVE_DURATION, 0.0, 1.0)
	_material.set_shader_parameter("dissolve_progress", progress)
	if progress >= 1.0:
		queue_free()


static func _make_texture() -> ImageTexture:
	# A small immutable pixel texture lets the existing dissolve shader keep
	# the brown stain on both faces throughout tumbling and disappearance.
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var uv := Vector2(float(x) / 63.0, float(y) / 63.0)
			var grain := float((x * 37 + y * 71 + x * y * 13) % 101) / 100.0
			var color := Color(0.87, 0.84, 0.75) * (0.95 + grain * 0.05)
			color.a = 1.0
			var edge := 1 + (x / 5) % 2
			if y < edge or y > 63 - edge or x < (y / 7) % 2 or x > 63 - (y / 9) % 2:
				color.a = 0.0
			var blob := Vector2((uv.x - 0.53) * 2.5, (uv.y - 0.55) * 1.7)
			var patch := float(((x / 4) * 17 + (y / 4) * 29) % 19) / 18.0
			if blob.length() < 0.48 + patch * 0.12:
				color = Color(0.19, 0.075, 0.025).lerp(Color(0.36, 0.18, 0.055), grain)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)
