extends Node
## Applies local rendering options, including to rooms and props created later.
## Texture limits affect 3D material textures; UI and Sprite3D frame sizes stay intact.

const TEXTURE_LIMITS := [0, 2048, 1024, 512]
const SOURCE_TEXTURE := &"graphics_source_texture"
const ENVIRONMENT_DEFAULTS := &"graphics_environment_defaults"
const LIGHT_DEFAULT := &"graphics_shadow_default"
const VIEWPORT_DEFAULTS := &"graphics_viewport_defaults"

var texture_resolution := 0
var shadow_quality := 3
var anti_aliasing := 0
var ambient_occlusion := false
var glow := true
var volumetric_fog := true
var _nodes: Dictionary = {}
var _texture_cache: Dictionary = {}
var _modified_materials: Dictionary = {}
var _elapsed := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	_collect_nodes(get_tree().root)


func configure(options: Dictionary) -> void:
	var next_resolution := int(options["texture_resolution"])
	if texture_resolution != next_resolution:
		_texture_cache.clear()
	texture_resolution = next_resolution
	if texture_resolution == 0:
		var restored: Dictionary = {}
		for material_ref: WeakRef in _modified_materials.values():
			_apply_material(material_ref.get_ref() as Material, restored)
		_modified_materials.clear()
	shadow_quality = int(options["shadow_quality"])
	anti_aliasing = int(options["anti_aliasing"])
	ambient_occlusion = bool(options["ambient_occlusion"])
	glow = bool(options["glow"])
	volumetric_fog = bool(options["volumetric_fog"])
	# The standard tier uses the project's existing atlas sizes and filters.
	var directional_size := int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 2048))
	var size_factor: float = [0.25, 0.25, 0.5, 1.0, 2.0][shadow_quality]
	RenderingServer.directional_shadow_atlas_set_size(maxi(256, roundi(directional_size * size_factor)), bool(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/16_bits", true)))
	var directional_filter := int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", 2))
	var positional_filter := int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality", 2))
	if shadow_quality < 3:
		directional_filter = 0 if shadow_quality <= 1 else 1
		positional_filter = directional_filter
	elif shadow_quality == 4:
		directional_filter = 4
		positional_filter = 4
	RenderingServer.directional_soft_shadow_filter_set_quality(directional_filter)
	RenderingServer.positional_soft_shadow_filter_set_quality(positional_filter)
	_refresh_nodes()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < 0.5:
		return
	_elapsed = 0.0
	# Cameras can switch environments and gameplay can replace mesh materials.
	# Only tracked rendering nodes are inspected, never the full tree per frame.
	_refresh_nodes()


func _collect_nodes(node: Node) -> void:
	_track_node(node)
	for child in node.get_children():
		_collect_nodes(child)


func _on_node_added(node: Node) -> void:
	if _track_node(node):
		_apply_added_node.call_deferred(node.get_instance_id())


func _track_node(node: Node) -> bool:
	if node is Viewport or node is WorldEnvironment or node is Camera3D or node is DirectionalLight3D or node is GeometryInstance3D:
		_nodes[node.get_instance_id()] = weakref(node)
		return true
	return false


func _apply_added_node(instance_id: int) -> void:
	var node := instance_from_id(instance_id) as Node
	if is_instance_valid(node) and node.is_inside_tree():
		_apply_node(node, {})


func _refresh_nodes() -> void:
	var materials_seen: Dictionary = {}
	for instance_id: int in _nodes.keys():
		var node := (_nodes[instance_id] as WeakRef).get_ref() as Node
		if not is_instance_valid(node) or not node.is_inside_tree():
			_nodes.erase(instance_id)
			continue
		_apply_node(node, materials_seen)
	# Weak cache entries avoid retaining textures from rooms that were unloaded.
	for key: int in _texture_cache.keys():
		if (_texture_cache[key] as WeakRef).get_ref() == null:
			_texture_cache.erase(key)
	for key: int in _modified_materials.keys():
		if (_modified_materials[key] as WeakRef).get_ref() == null:
			_modified_materials.erase(key)


func _apply_node(node: Node, materials_seen: Dictionary) -> void:
	if node is Viewport:
		var viewport := node as Viewport
		if not viewport.has_meta(VIEWPORT_DEFAULTS):
			viewport.set_meta(VIEWPORT_DEFAULTS, {"msaa": viewport.msaa_3d, "screen_space_aa": viewport.screen_space_aa, "atlas_size": viewport.positional_shadow_atlas_size})
		var defaults: Dictionary = viewport.get_meta(VIEWPORT_DEFAULTS)
		# Card dioramas have their own authored AA, even though the main window
		# uses none. Standard restores both instead of flattening that distinction.
		viewport.msaa_3d = int(defaults["msaa"]) if anti_aliasing == 0 else maxi(anti_aliasing - 2, 0)
		viewport.screen_space_aa = int(defaults["screen_space_aa"]) if anti_aliasing == 0 else (Viewport.SCREEN_SPACE_AA_FXAA if anti_aliasing == 2 else Viewport.SCREEN_SPACE_AA_DISABLED)
		var atlas_size := int(defaults["atlas_size"])
		var size_factor: float = [0.0, 0.25, 0.5, 1.0, 2.0][shadow_quality]
		viewport.positional_shadow_atlas_size = roundi(atlas_size * size_factor)
	elif node is WorldEnvironment:
		_apply_environment((node as WorldEnvironment).environment)
	elif node is Camera3D:
		_apply_environment((node as Camera3D).environment)
	elif node is DirectionalLight3D:
		var light := node as DirectionalLight3D
		if not light.has_meta(LIGHT_DEFAULT):
			light.set_meta(LIGHT_DEFAULT, light.shadow_enabled)
		light.shadow_enabled = bool(light.get_meta(LIGHT_DEFAULT)) and shadow_quality > 0
	elif node is GeometryInstance3D:
		if texture_resolution == 0:
			return
		var geometry := node as GeometryInstance3D
		_apply_material(geometry.material_override, materials_seen)
		_apply_material(geometry.material_overlay, materials_seen)
		if geometry is MeshInstance3D and geometry.mesh != null:
			for surface in range(geometry.mesh.get_surface_count()):
				_apply_material(geometry.get_active_material(surface), materials_seen)
		elif geometry is MultiMeshInstance3D and geometry.multimesh != null and geometry.multimesh.mesh != null:
			for surface in range(geometry.multimesh.mesh.get_surface_count()):
				_apply_material(geometry.multimesh.mesh.surface_get_material(surface), materials_seen)


func _apply_environment(environment: Environment) -> void:
	if environment == null:
		return
	if not environment.has_meta(ENVIRONMENT_DEFAULTS):
		environment.set_meta(ENVIRONMENT_DEFAULTS, {
			"glow": environment.glow_enabled,
			"volumetric_fog": environment.volumetric_fog_enabled,
			"ssao": environment.ssao_enabled,
		})
	var defaults: Dictionary = environment.get_meta(ENVIRONMENT_DEFAULTS)
	environment.glow_enabled = glow and bool(defaults["glow"])
	environment.volumetric_fog_enabled = volumetric_fog and bool(defaults["volumetric_fog"])
	environment.ssao_enabled = ambient_occlusion or bool(defaults["ssao"])


func _apply_material(material: Material, seen: Dictionary) -> void:
	if material == null or seen.has(material.get_instance_id()):
		return
	seen[material.get_instance_id()] = true
	if texture_resolution != 0:
		_modified_materials[material.get_instance_id()] = weakref(material)
	if material is BaseMaterial3D:
		for slot in range(BaseMaterial3D.TEXTURE_MAX):
			var original := material.get_texture(slot) as Texture2D
			var limited := _limited_texture(original)
			if limited != original:
				material.set_texture(slot, limited)
	elif material is ShaderMaterial and material.shader != null:
		for uniform: Dictionary in material.shader.get_shader_uniform_list():
			if int(uniform["type"]) != TYPE_OBJECT:
				continue
			var original: Variant = material.get_shader_parameter(uniform["name"])
			if original is Texture2D:
				var limited := _limited_texture(original)
				if limited != original:
					material.set_shader_parameter(uniform["name"], limited)
	_apply_material(material.next_pass, seen)


func _limited_texture(texture: Texture2D) -> Texture2D:
	if texture == null:
		return null
	var source := texture.get_meta(SOURCE_TEXTURE, texture) as Texture2D
	var limit: int = TEXTURE_LIMITS[texture_resolution]
	if limit == 0:
		return source
	# Viewport textures, atlases and procedural textures must stay live.
	if not (source is CompressedTexture2D or source is ImageTexture):
		return source
	if maxi(source.get_width(), source.get_height()) <= limit:
		return source
	var key := source.get_instance_id()
	if _texture_cache.has(key):
		var cached := (_texture_cache[key] as WeakRef).get_ref() as Texture2D
		if cached != null:
			return cached
	var image := source.get_image()
	if image == null or image.is_empty():
		return source
	if image.is_compressed() and image.decompress() != OK:
		return source
	var use_mipmaps := image.has_mipmaps()
	var ratio := float(limit) / maxf(image.get_width(), image.get_height())
	image.resize(maxi(1, roundi(image.get_width() * ratio)), maxi(1, roundi(image.get_height() * ratio)), Image.INTERPOLATE_BILINEAR)
	if use_mipmaps:
		image.generate_mipmaps()
	var result := ImageTexture.create_from_image(image)
	# Keep the original available for lossless restoration; never modify asset files.
	result.set_meta(SOURCE_TEXTURE, source)
	_texture_cache[key] = weakref(result)
	return result
