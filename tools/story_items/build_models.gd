extends Node

const SOURCES := {
	"SilverBullet": ["res://assets/environments/props/bullet/bullet.glb", 0.0],
	"HolyWater": ["res://assets/environments/props/holyWater/holywater.glb", 25.0],
	"Crucifix": ["res://assets/environments/props/cruzifix/cross.glb", 90.0],
	"JesterEye": ["res://assets/environments/props/eye/eye.glb", 0.0],
	"ToiletPaper": ["res://assets/environments/props/toiletpaper/toiletpaper.glb", 0.0],
}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://scenes/props/story_items")
	for item_name: String in SOURCES:
		var root := Node3D.new()
		root.name = item_name
		var model := (load(SOURCES[item_name][0]) as PackedScene).instantiate() as Node3D
		root.add_child(model)
		model.owner = root
		var shared_materials := {}
		# Pure metals turn black without a sky reflection in the hospital.
		# Keep the user's colors/textures, with enough diffuse response to read.
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for surface in range(mesh.mesh.get_surface_count()):
				var source := mesh.get_active_material(surface) as StandardMaterial3D
				if source != null:
					if not shared_materials.has(source):
						var material := source.duplicate() as StandardMaterial3D
						material.metallic = minf(material.metallic, 0.62)
						material.roughness = maxf(material.roughness, 0.22)
						if item_name == "SilverBullet":
							material.roughness = 0.10
						elif item_name == "HolyWater" and source.resource_name == "Material.002":
							material.roughness = 0.035
							material.emission_enabled = true
							material.emission = Color(0.20, 0.65, 0.50)
							material.emission_energy_multiplier = 0.65
						shared_materials[source] = material
					mesh.set_surface_override_material(surface, shared_materials[source])
		model.rotation_degrees.x = SOURCES[item_name][1]
		var bounds := _bounds(model, Transform3D.IDENTITY)
		var fit := minf(0.75 / maxf(bounds.size.x, bounds.size.z), 1.08 / bounds.size.y)
		model.scale *= fit
		model.position = -bounds.get_center() * fit
		bounds = _bounds(model, Transform3D.IDENTITY)
		root.set_meta("display_bounds", bounds)
		root.set_meta("source_model", SOURCES[item_name][0])
		_write_scene(item_name, root, model, shared_materials)
		print("STORY_ITEM_BOUNDS ", item_name, " ", bounds)
		root.free()
	print("STORY_ITEM_MODELS_BUILT")
	get_tree().quit()


func _write_scene(item_name: String, root: Node3D, model: Node3D, materials: Dictionary) -> void:
	# Write only instance overrides: geometry stays in the user's original GLB.
	var lines: Array[String] = ["[gd_scene load_steps=%d format=3]" % (materials.size() + 2), ""]
	lines.append('[ext_resource type="PackedScene" path=%s id="model"]' % var_to_str(SOURCES[item_name][0]))
	var material_ids := {}
	for source: Material in materials:
		var id := "material_%d" % material_ids.size()
		var path := "res://scenes/props/story_items/%s_%s.tres" % [item_name, id]
		assert(ResourceSaver.save(materials[source], path) == OK)
		material_ids[materials[source]] = id
		lines.append('[ext_resource type="Material" path=%s id="%s"]' % [var_to_str(path), id])
	lines.append("")
	lines.append('[node name="%s" type="Node3D"]' % item_name)
	lines.append("metadata/display_bounds = " + var_to_str(root.get_meta("display_bounds")))
	lines.append("metadata/source_model = " + var_to_str(SOURCES[item_name][0]))
	lines.append("")
	lines.append('[node name="Model" parent="." instance=ExtResource("model")]')
	lines.append("transform = " + var_to_str(model.transform))
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var parent_path := "Model" if mesh.get_parent() == model else "Model/" + str(model.get_path_to(mesh.get_parent()))
		lines.append("")
		lines.append('[node name="%s" parent="%s" index="%d"]' % [mesh.name, parent_path, mesh.get_index()])
		for surface in range(mesh.mesh.get_surface_count()):
			var material := mesh.get_surface_override_material(surface)
			if material_ids.has(material):
				lines.append('surface_material_override/%d = ExtResource("%s")' % [surface, material_ids[material]])
	lines.append("")
	lines.append('[editable path="Model"]')
	var file := FileAccess.open("res://scenes/props/story_items/%s.tscn" % item_name, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")


func _bounds(node: Node3D, parent_transform: Transform3D) -> AABB:
	var pose := parent_transform * node.transform
	var result := AABB()
	var found := false
	if node is MeshInstance3D and node.mesh != null:
		result = pose * node.get_aabb()
		found = true
	for child in node.get_children():
		if child is Node3D:
			var child_bounds := _bounds(child, pose)
			if child_bounds.size.length_squared() > 0.000001:
				result = result.merge(child_bounds) if found else child_bounds
				found = true
	return result
