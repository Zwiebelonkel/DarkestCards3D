extends Node
## Run with a rendering driver to bake the GLB and transforms into one 28 m band.

const JESTER_EYE := preload("res://scenes/props/story_items/JesterEye.tscn")
const EYE_SHADER := preload("res://assets/shader/opening_shaft_eye.gdshader")

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 831714
	var source := JESTER_EYE.instantiate()
	var sphere := source.get_node("Model/Sphere") as MeshInstance3D
	var eye := sphere.mesh.duplicate() as ArrayMesh
	for surface in eye.get_surface_count():
		var original := sphere.get_active_material(surface) as StandardMaterial3D
		var material := ShaderMaterial.new()
		material.shader = EYE_SHADER
		material.set_shader_parameter("eye_texture", original.albedo_texture)
		material.set_shader_parameter("model_to_eye", sphere.basis.orthonormalized())
		eye.surface_set_material(surface, material)
	source.free()

	var band := MultiMesh.new()
	band.transform_format = MultiMesh.TRANSFORM_3D
	band.use_custom_data = true
	band.mesh = eye
	band.instance_count = 32
	band.custom_aabb = AABB(Vector3(-5.7, -0.6, -5.7), Vector3(11.4, 29.2, 11.4))
	for i in band.instance_count:
		var row := floori(i / 4.0)
		var angle := (i % 4) * TAU / 4.0 + row * 0.76 + rng.randf_range(-0.38, 0.38)
		var inward := Vector3(cos(angle), 0, sin(angle))
		var size := rng.randf_range(0.49, 0.98)
		var center := -inward * (5.02 - 0.52 * size) + Vector3.UP * (1.75 + row * 3.5 + rng.randf_range(-0.8, 0.8))
		band.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), center))
		band.set_instance_custom_data(i, Color(rng.randf(), 0.0, 0.0, 1.0))
	var path := "res://scenes/main/OpeningShaftEyes.res"
	if ResourceSaver.save(band, path, ResourceSaver.FLAG_COMPRESS) != OK:
		get_tree().quit(1)
		return
	var baked := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as MultiMesh
	if baked == null or baked.buffer.size() != 32 * 16 or baked.mesh.get_surface_count() != 2:
		get_tree().quit(1)
		return
	print("OPENING_SHAFT_EYES_BAKED")
	get_tree().quit()
