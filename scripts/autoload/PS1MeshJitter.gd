extends Node
## Scoped mesh-only PS1 snapping. Rendering proxies leave authored materials
## intact, so scripts can still animate/cast StandardMaterial3D as before.
## Cards (including their private 3D worlds), Sprite3D and Label3D are excluded.

const MATERIAL_SHADERS := preload("res://scripts/graphics/PS1MaterialShaders.gd")
const EXEMPT_GROUP := &"ps1_jitter_exempt"
const SCOPE_GROUP := &"ps1_jitter_scope"
const CARD_ASSETS := ["res://assets/cards/backs/card.glb", "res://assets/cards/backs/cardOutline.glb"]

var _shaders := MATERIAL_SHADERS.new()
var _nodes: Dictionary = {}
var _materials: Dictionary = {}
var _used_materials: Dictionary = {}
var _mesh_copies: Dictionary = {}
var _used_meshes: Dictionary = {}
var _multimeshes: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_track_node)
	get_tree().node_removed.connect(_on_node_removed)
	_collect(get_tree().root)
	RenderingServer.frame_pre_draw.connect(_refresh)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_refresh):
		RenderingServer.frame_pre_draw.disconnect(_refresh)
	for reference: WeakRef in _nodes.values():
		var node := reference.get_ref() as GeometryInstance3D
		if is_instance_valid(node):
			_restore(node)


func _collect(node: Node) -> void:
	_track_node(node)
	for child in node.get_children():
		_collect(child)


func _track_node(node: Node) -> void:
	if (node is MeshInstance3D or node is MultiMeshInstance3D or node is GPUParticles3D) and _is_in_scope(node):
		_nodes[node.get_instance_id()] = weakref(node)


func _on_node_removed(node: Node) -> void:
	var id := node.get_instance_id()
	if _nodes.has(id):
		_restore(node as GeometryInstance3D)
		_nodes.erase(id)
		_multimeshes.erase(id)


func _is_in_scope(node: Node) -> bool:
	var ancestor := node
	var scoped := false
	while ancestor != null:
		if ancestor.is_in_group(EXEMPT_GROUP) or ancestor.scene_file_path in CARD_ASSETS:
			return false
		var script := ancestor.get_script() as Script
		if script != null and script.resource_path in ["res://scripts/card/Card3D.gd", "res://scripts/card/CardDiorama.gd", "res://scripts/table/OfflineModeBoard.gd"]:
			return false
		scoped = scoped or ancestor.is_in_group(SCOPE_GROUP)
		ancestor = ancestor.get_parent()
	return scoped


func _refresh() -> void:
	if _nodes.is_empty():
		_materials.clear()
		_mesh_copies.clear()
		return
	_used_materials = {}
	_used_meshes = {}
	for reference: WeakRef in _nodes.values():
		var node := reference.get_ref() as GeometryInstance3D
		if not is_instance_valid(node) or not node.is_inside_tree() or not node.is_visible_in_tree():
			continue
		var instance := node.get_instance()
		RenderingServer.instance_geometry_set_material_overlay(instance, _material(node.material_overlay, false))
		RenderingServer.instance_geometry_set_material_override(instance, _material(node.material_override, false))
		if node is MeshInstance3D:
			var visual := node as MeshInstance3D
			if visual.mesh != null and visual.material_override == null:
				for surface in range(visual.mesh.get_surface_count()):
					RenderingServer.instance_set_surface_override_material(instance, surface, _material(visual.get_active_material(surface)))
		elif node is MultiMeshInstance3D:
			_apply_multimesh(node as MultiMeshInstance3D)
		elif node is GPUParticles3D:
			var particles := node as GPUParticles3D
			for draw_pass in range(particles.draw_passes):
				var mesh := particles.get_draw_pass_mesh(draw_pass)
				if mesh != null:
					RenderingServer.particles_set_draw_pass_mesh(particles.get_base(), draw_pass, _mesh(mesh).get_rid())
	# Scene changes release proxies and their textures instead of retaining rooms.
	_materials = _used_materials
	_mesh_copies = _used_meshes


func _material(source: Material, use_default: bool = true, chain: Array[int] = []) -> RID:
	if source == null and not use_default:
		return RID()
	var id := source.get_instance_id() if source != null else 0
	if id in chain:
		return RID()
	if _used_materials.has(id):
		return (_used_materials[id] as ShaderMaterial).get_rid()
	var shader := _shaders.shader_for(source)
	if shader == null:
		return source.get_rid() if source != null else RID()
	var proxy := _materials.get(id) as ShaderMaterial
	if proxy == null:
		proxy = ShaderMaterial.new()
	if proxy.shader != shader:
		proxy.shader = shader
	_shaders.sync(source, proxy)
	# Hold the source while its proxy is live (also prevents reused object IDs).
	proxy.set_meta(&"ps1_source", source)
	_used_materials[id] = proxy
	if source != null:
		var next_chain := chain.duplicate()
		next_chain.append(id)
		RenderingServer.material_set_next_pass(proxy.get_rid(), _material(source.next_pass, false, next_chain))
	return proxy.get_rid()


func _mesh(source: Mesh) -> Mesh:
	var id := source.get_instance_id()
	if _used_meshes.has(id):
		return _used_meshes[id]
	var proxy := _mesh_copies.get(id) as Mesh
	if proxy == null:
		proxy = source.duplicate() as Mesh
		proxy.set_meta(&"ps1_source", source)
	_used_meshes[id] = proxy
	for surface in range(source.get_surface_count()):
		RenderingServer.mesh_surface_set_material(proxy.get_rid(), surface, _material(source.surface_get_material(surface)))
	return proxy


func _apply_multimesh(node: MultiMeshInstance3D) -> void:
	var source := node.multimesh
	if source == null or source.mesh == null:
		return
	var id := node.get_instance_id()
	var entry: Dictionary = _multimeshes.get(id, {})
	var proxy := entry.get("proxy") as MultiMesh
	if proxy == null or entry.get("source") != source:
		proxy = MultiMesh.new()
		proxy.transform_format = source.transform_format
		proxy.use_colors = source.use_colors
		proxy.use_custom_data = source.use_custom_data
		entry = {"source": source, "proxy": proxy}
		_multimeshes[id] = entry
	proxy.mesh = _mesh(source.mesh)
	if proxy.instance_count != source.instance_count:
		proxy.instance_count = source.instance_count
	# The opening shaft moves batches and the journal updates instance transforms.
	# Copy only changed buffers; the scene keeps ownership of its original data.
	var buffer := source.buffer
	if not buffer.is_empty() and entry.get("buffer") != buffer:
		proxy.buffer = buffer
		entry["buffer"] = buffer
	proxy.visible_instance_count = source.visible_instance_count
	RenderingServer.instance_set_base(node.get_instance(), proxy.get_rid())


func _restore(node: GeometryInstance3D) -> void:
	var instance := node.get_instance()
	RenderingServer.instance_geometry_set_material_override(instance, node.material_override.get_rid() if node.material_override != null else RID())
	RenderingServer.instance_geometry_set_material_overlay(instance, node.material_overlay.get_rid() if node.material_overlay != null else RID())
	if node is MeshInstance3D:
		var visual := node as MeshInstance3D
		if visual.mesh != null:
			for surface in range(visual.mesh.get_surface_count()):
				var material := visual.get_surface_override_material(surface)
				RenderingServer.instance_set_surface_override_material(instance, surface, material.get_rid() if material != null else RID())
	elif node is MultiMeshInstance3D:
		RenderingServer.instance_set_base(instance, node.multimesh.get_rid() if node.multimesh != null else RID())
		_multimeshes.erase(node.get_instance_id())
	elif node is GPUParticles3D:
		var particles := node as GPUParticles3D
		for draw_pass in range(particles.draw_passes):
			var mesh := particles.get_draw_pass_mesh(draw_pass)
			RenderingServer.particles_set_draw_pass_mesh(particles.get_base(), draw_pass, mesh.get_rid() if mesh != null else RID())
