extends Node3D

const PAPER_SHADER := preload("res://assets/shader/journal_page_turn.gdshader")
const SHEET_SIZE := Vector2(6.61, 4.30)

var turning_material: ShaderMaterial
var _destination: Node3D


# Photograph the actual printed nodes in book coordinates. Each viewport renders
# once, so the live journal and its input handlers need no per-frame copies.
func capture(contents: Node3D, notebook: Node3D, destination: bool) -> Texture2D:
	var view := SubViewport.new()
	view.size = Vector2i(1322, 860)
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.gui_disable_input = true
	add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = SHEET_SIZE.y
	camera.position.z = 6.0
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	camera.environment = environment
	view.add_child(camera)
	var print_root := Node3D.new()
	view.add_child(print_root)
	for child in contents.get_children():
		if child == notebook:
			if notebook.visible:
				for sprite in notebook.get_children():
					var copy := sprite.duplicate()
					view.add_child(copy)
		elif child is Node3D and child.visible and not child.is_queued_for_deletion():
			child.reparent(print_root, false)
	if destination:
		_destination = print_root
	return view.get_texture()


func assemble(old_print: Texture2D, new_print: Texture2D, direction: int) -> void:
	# The old facing page stays put. The new page underneath becomes visible
	# from the outer edge as the player lifts the leaf.
	_sheet(-direction, old_print, old_print, false)
	_sheet(direction, new_print, new_print, false)
	turning_material = _sheet(direction, old_print, new_print, true)


func _sheet(side: int, front: Texture2D, back: Texture2D, moving: bool) -> ShaderMaterial:
	var surface := QuadMesh.new()
	if moving:
		surface.subdivide_width = 39
		surface.subdivide_depth = 9
	var material := ShaderMaterial.new()
	material.shader = PAPER_SHADER
	material.set_shader_parameter("side", float(side))
	material.set_shader_parameter("front_print", front)
	material.set_shader_parameter("back_print", back)
	var sheet := MeshInstance3D.new()
	sheet.mesh = surface
	sheet.material_override = material
	sheet.custom_aabb = AABB(Vector3(-3.32, -2.16, -0.02), Vector3(6.64, 4.32, 3.4))
	sheet.position.z = 0.101 if moving else 0.088
	add_child(sheet)
	return material


func advance(amount: float) -> void:
	turning_material.set_shader_parameter("progress", amount)


func restore(contents: Node3D) -> void:
	if _destination != null:
		for child in _destination.get_children():
			child.reparent(contents, false)
	hide()
