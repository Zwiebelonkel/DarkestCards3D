extends Node3D

const SERVICE := preload("res://scripts/autoload/PS1MeshJitter.gd")
var failures := 0
var checks := 0
var jitter: Node


func _ready() -> void:
	_run.call_deferred()


func check(condition: bool, description: String) -> void:
	checks += 1
	print(("PASS: " if condition else "FAIL: ") + description)
	if not condition:
		failures += 1


func _box(parent: Node, material: Material) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.mesh = BoxMesh.new()
	result.material_override = material
	parent.add_child(result)
	return result


func _run() -> void:
	add_to_group("ps1_jitter_scope")
	jitter = get_node_or_null("/root/PS1MeshJitter")
	if jitter == null:
		jitter = SERVICE.new()
		add_child(jitter)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.6, 0.15, 0.08)
	material.metallic = 0.6
	material.roughness = 0.24
	material.emission_enabled = true
	material.emission = Color(0.1, 0.2, 0.3)
	material.emission_energy_multiplier = 2.0
	var prop := _box(self, material)
	var outside := Node3D.new()
	get_tree().root.add_child(outside)
	var outside_mesh := _box(outside, material)
	check(not jitter._nodes.has(outside_mesh.get_instance_id()), "Meshes outside GameTable/car scope are never registered or processed")
	var sprite := Sprite3D.new()
	sprite.material_override = material
	add_child(sprite)
	var card := Node3D.new()
	card.add_to_group("ps1_jitter_exempt")
	add_child(card)
	var card_material := StandardMaterial3D.new()
	var card_mesh := _box(card, card_material)
	var viewport := SubViewport.new()
	card.add_child(viewport)
	var card_room_material := StandardMaterial3D.new()
	_box(viewport, card_room_material)
	var untextured := _box(self, null)
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = BoxMesh.new()
	batch.multimesh.mesh.material = material
	batch.multimesh.instance_count = 2
	batch.multimesh.set_instance_transform(1, Transform3D(Basis.IDENTITY, Vector3(2, 0, 0)))
	add_child(batch)
	var particles := GPUParticles3D.new()
	particles.emitting = false
	particles.draw_pass_1 = SphereMesh.new()
	particles.draw_pass_1.material = material
	add_child(particles)
	await get_tree().process_frame
	jitter._refresh()
	check(prop.material_override == material and prop.material_override is StandardMaterial3D, "Gameplay retains the original StandardMaterial3D and type")
	check(sprite.material_override == material and not jitter._nodes.has(sprite.get_instance_id()), "Sprite3D stays outside the mesh effect even with a shared material")
	check(not jitter._materials.has(card_material.get_instance_id()) and not jitter._materials.has(card_room_material.get_instance_id()), "Card geometry and its private 3D viewport stay exempt")
	check(card_mesh.material_override == card_material, "Card material is unchanged")
	check(jitter._materials.has(0) and untextured.material_override == null, "Meshes without authored materials receive the jitter too")
	var proxy: ShaderMaterial = jitter._materials[material.get_instance_id()]
	check(proxy.get_shader_parameter("albedo_color") == material.albedo_color and is_equal_approx(proxy.get_shader_parameter("metallic_amount"), 0.6), "Albedo and metallic values survive the rendering proxy")
	check(is_equal_approx(proxy.get_shader_parameter("roughness_amount"), 0.24) and is_equal_approx(proxy.get_shader_parameter("emission_energy"), 2.0), "Roughness and emission energy are preserved")
	material.albedo_color = Color(0.2, 0.8, 0.3)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jitter._refresh()
	proxy = jitter._materials[material.get_instance_id()]
	check(proxy.get_shader_parameter("albedo_color") == material.albedo_color and "#define PS1_ALPHA" in proxy.shader.code, "Live material animations and transparency changes reach the rendering proxy")
	check(jitter._multimeshes.has(batch.get_instance_id()) and batch.multimesh.mesh.material == material, "MultiMesh rendering preserves the original mesh and material")
	batch.multimesh.set_instance_transform(1, Transform3D(Basis.IDENTITY, Vector3(4, 1, 0)))
	jitter._refresh()
	var batch_proxy: MultiMesh = jitter._multimeshes[batch.get_instance_id()]["proxy"]
	check(batch_proxy.get_instance_transform(1) == batch.multimesh.get_instance_transform(1), "MultiMesh transform updates remain live")
	check(particles.draw_pass_1.material == material and jitter._mesh_copies.has(particles.draw_pass_1.get_instance_id()), "Particle draw meshes receive proxies without modifying their source")
	var replacement := StandardMaterial3D.new()
	prop.material_override = replacement
	jitter._refresh()
	check(jitter._materials.has(replacement.get_instance_id()), "Materials assigned after spawning receive the effect")
	prop.reparent(card)
	jitter._refresh()
	check(not jitter._materials.has(replacement.get_instance_id()), "Reparenting a mesh into a card restores its original rendering")
	_test_shaders()
	prop.queue_free()
	card.queue_free()
	batch.queue_free()
	particles.queue_free()
	sprite.queue_free()
	outside.queue_free()
	untextured.queue_free()
	await get_tree().process_frame
	jitter._refresh()
	check(jitter._materials.is_empty() and jitter._multimeshes.is_empty(), "Unloaded scenes release their rendering proxies")
	print("PS1_MESH_JITTER_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _test_shaders() -> void:
	var animated := Shader.new()
	animated.code = "shader_type spatial; uniform float lift = 0.1; void vertex() { VERTEX.y += lift; } void fragment() { ALBEDO = vec3(0.5); }"
	var original := ShaderMaterial.new()
	original.shader = animated
	original.set_shader_parameter("lift", 0.8)
	var rid: RID = jitter._material(original)
	var proxy: ShaderMaterial = jitter._used_materials[original.get_instance_id()]
	proxy.shader.get_shader_uniform_list()
	check(rid.is_valid() and proxy.get_shader_parameter("lift") == 0.8 and "VERTEX.y += lift" in proxy.shader.code, "Custom vertex animations and uniforms are retained")
	check(original.shader == animated and not "ps1_snap_view_vertex" in animated.code, "Shared custom shaders stay unchanged for cards and sprites")
	var shader_paths: Array[String] = []
	for directory in ["res://assets/shader", "res://scenes/ending", "res://scripts/rooms", "res://addons/portals/materials"]:
		for file in DirAccess.get_files_at(directory):
			if file.ends_with(".gdshader") and file != "ps1_standard.gdshader":
				shader_paths.append(directory.path_join(file))
	var compiled := 0
	for path in shader_paths:
		var shader := load(path) as Shader
		if shader == null or shader.get_mode() != Shader.MODE_SPATIAL:
			continue
		var source := ShaderMaterial.new()
		source.shader = shader
		var result: Shader = jitter._shaders.shader_for(source)
		var uniforms := result.get_shader_uniform_list()
		check(uniforms.size() == shader.get_shader_uniform_list().size(), "Compile jitter with " + path.get_file())
		compiled += 1
	check(compiled > 15, "All project spatial shader families were exercised")
	for mode in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]:
		var source := StandardMaterial3D.new()
		source.transparency = mode
		source.vertex_color_use_as_albedo = true
		source.vertex_color_is_srgb = true
		source.normal_enabled = true
		source.ao_enabled = true
		source.uv1_triplanar = true
		source.uv1_world_triplanar = true
		source.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		source.billboard_keep_scale = true
		source.emission_enabled = true
		var result: Shader = jitter._shaders.shader_for(source)
		check(result.get_shader_uniform_list().size() > 0, "Compile StandardMaterial features with transparency %d" % mode)
