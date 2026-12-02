extends RefCounted
## Retains the authored fragment/vertex effects on custom shaders and supplies
## StandardMaterial3D variants without changing gameplay's material resources.

const STANDARD := preload("res://assets/shader/ps1_standard.gdshader")
const JITTER_INCLUDE := '#include "res://assets/shader/ps1_vertex_jitter.gdshaderinc"\n'
const ORIGINAL_PS1 := "res://assets/shader/ps1.gdshader"
const CHANNELS := [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1), Vector4(1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0, 0)]
const PROPERTIES := {
	"albedo_color": "albedo_color", "albedo_texture": "albedo_texture",
	"metallic_amount": "metallic", "metallic_texture": "metallic_texture",
	"roughness_amount": "roughness", "roughness_texture": "roughness_texture",
	"specular_amount": "metallic_specular", "emission_color": "emission",
	"emission_energy": "emission_energy_multiplier", "emission_texture": "emission_texture",
	"normal_strength": "normal_scale", "normal_texture": "normal_texture",
	"ao_texture": "ao_texture", "ao_light_affect": "ao_light_affect",
	"uv1_scale": "uv1_scale", "uv1_offset": "uv1_offset",
	"uv2_scale": "uv2_scale", "uv2_offset": "uv2_offset",
	"triplanar_sharpness": "uv1_triplanar_sharpness", "grow_amount": "grow_amount",
	"point_size": "point_size",
}
const SHADER_PROPERTIES := [
	"blend_mode", "depth_draw_mode", "cull_mode", "shading_mode", "diffuse_mode",
	"specular_mode", "no_depth_test", "disable_receive_shadows", "disable_ambient_light",
	"disable_fog", "transparency", "vertex_color_use_as_albedo", "vertex_color_is_srgb",
	"emission_enabled", "emission_operator", "emission_on_uv2", "normal_enabled",
	"ao_enabled", "ao_on_uv2", "uv1_triplanar", "uv1_world_triplanar", "billboard_mode",
	"billboard_keep_scale", "grow", "use_point_size", "texture_filter", "texture_repeat",
]

var _shaders: Dictionary = {}
var _standard_cache: Dictionary = {}


func shader_for(source: Material) -> Shader:
	if source is ShaderMaterial:
		var original := (source as ShaderMaterial).shader
		if original == null or original.get_mode() != Shader.MODE_SPATIAL:
			return null
		# The supplied shader already performs this exact snap itself.
		if original.resource_path == ORIGINAL_PS1:
			return original
		var key := original.code
		if not _shaders.has(key):
			var result := original.duplicate() as Shader
			result.code = _add_jitter(original.code)
			_shaders[key] = result
		return _shaders[key]
	var standard := source as BaseMaterial3D
	var signature: Array = []
	if standard != null:
		for property: String in SHADER_PROPERTIES:
			signature.append(standard.get(property))
	var id := source.get_instance_id() if source != null else 0
	var cached: Dictionary = _standard_cache.get(id, {})
	if cached.get("signature") == signature:
		return cached["shader"]
	var defines := _standard_defines(standard)
	if not _shaders.has(defines):
		var result := Shader.new()
		var code := STANDARD.code.replace("render_mode blend_mix, depth_draw_opaque, cull_back;", defines)
		var filter_hint := _filter_hint(standard)
		# Preserve filtering/repeat for imported textures and live ViewportTextures.
		code = code.replace("hint_default_white;", "hint_default_white, " + filter_hint + ";")
		code = code.replace("hint_default_black;", "hint_default_black, " + filter_hint + ";")
		code = code.replace("hint_normal;", "hint_normal, " + filter_hint + ";")
		result.code = code
		_shaders[defines] = result
	_standard_cache[id] = {"signature": signature, "shader": _shaders[defines]}
	return _shaders[defines]


func sync(source: Material, target: ShaderMaterial) -> void:
	if source is ShaderMaterial:
		for uniform: Dictionary in (source as ShaderMaterial).shader.get_shader_uniform_list():
			var name: StringName = uniform["name"]
			_set_parameter(target, name, (source as ShaderMaterial).get_shader_parameter(name))
	elif source is BaseMaterial3D:
		for uniform: String in PROPERTIES:
			var value: Variant = source.get(PROPERTIES[uniform])
			if uniform == "emission_color":
				value = Vector3(value.r, value.g, value.b)
			_set_parameter(target, uniform, value)
		_set_parameter(target, "metallic_channel", CHANNELS[source.metallic_texture_channel])
		_set_parameter(target, "roughness_channel", CHANNELS[source.roughness_texture_channel])
		_set_parameter(target, "ao_channel", CHANNELS[source.ao_texture_channel])
		_set_parameter(target, "alpha_threshold", source.alpha_hash_scale if source.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH else source.alpha_scissor_threshold)
	if source != null:
		target.render_priority = source.render_priority


func _set_parameter(target: ShaderMaterial, name: StringName, value: Variant) -> void:
	if target.get_shader_parameter(name) != value:
		target.set_shader_parameter(name, value)


func _filter_hint(source: BaseMaterial3D) -> String:
	if source == null:
		return "filter_linear_mipmap, repeat_enable"
	return ["filter_nearest", "filter_linear", "filter_nearest_mipmap", "filter_linear_mipmap", "filter_nearest_mipmap_anisotropic", "filter_linear_mipmap_anisotropic"][source.texture_filter] + (", repeat_enable" if source.texture_repeat else ", repeat_disable")


func _standard_defines(source: BaseMaterial3D) -> String:
	if source == null:
		return "render_mode blend_mix, depth_draw_opaque, cull_back;\n// default"
	var modes: Array[String] = []
	modes.append(["blend_mix", "blend_add", "blend_sub", "blend_mul", "blend_premul_alpha"][source.blend_mode])
	modes.append(["depth_draw_opaque", "depth_draw_always", "depth_draw_never"][source.depth_draw_mode])
	modes.append(["cull_back", "cull_front", "cull_disabled"][source.cull_mode])
	if source.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		modes.append("unshaded")
	elif source.shading_mode == BaseMaterial3D.SHADING_MODE_PER_VERTEX:
		modes.append("vertex_lighting")
	modes.append(["diffuse_burley", "diffuse_lambert", "diffuse_lambert_wrap", "diffuse_toon"][source.diffuse_mode])
	modes.append(["specular_schlick_ggx", "specular_toon", "specular_disabled"][source.specular_mode])
	if source.no_depth_test:
		modes.append("depth_test_disabled")
	if source.disable_receive_shadows:
		modes.append("shadows_disabled")
	if source.disable_ambient_light:
		modes.append("ambient_light_disabled")
	if source.disable_fog:
		modes.append("fog_disabled")
	if source.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
		modes.append("depth_prepass_alpha")
	var flags: Array[String] = []
	var features := {
		"PS1_ALPHA": source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED,
		"PS1_SCISSOR": source.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,
		"PS1_HASH": source.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH,
		"PS1_VERTEX_COLOR": source.vertex_color_use_as_albedo,
		"PS1_VERTEX_SRGB": source.vertex_color_is_srgb,
		"PS1_EMISSION": source.emission_enabled,
		"PS1_EMISSION_MULTIPLY": source.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY,
		"PS1_EMISSION_UV2": source.emission_on_uv2,
		"PS1_NORMAL": source.normal_enabled,
		"PS1_AO": source.ao_enabled,
		"PS1_AO_UV2": source.ao_on_uv2,
		"PS1_TRIPLANAR": source.uv1_triplanar,
		"PS1_WORLD_TRIPLANAR": source.uv1_world_triplanar,
		"PS1_BILLBOARD": source.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED,
		"PS1_KEEP_SCALE": source.billboard_keep_scale,
		"PS1_GROW": source.grow,
		"PS1_POINT_SIZE": source.use_point_size,
	}
	for feature: String in features:
		if features[feature]:
			flags.append("#define " + feature)
	return "render_mode " + ", ".join(modes) + ";\n" + "\n".join(flags) + "\n// " + _filter_hint(source)


func _add_jitter(code: String) -> String:
	var clean := _mask_comments(code)
	var expression := RegEx.create_from_string("void\\s+vertex\\s*\\(\\s*\\)\\s*\\{")
	var vertex := expression.search(clean)
	var view_vertex := "(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz"
	if "skip_vertex_transform" in clean:
		view_vertex = "VERTEX"
	elif "world_vertex_coords" in clean:
		view_vertex = "(VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz"
	var snapping := "\n\tPOSITION = PROJECTION_MATRIX * vec4(ps1_snap_view_vertex(" + view_vertex + ", PROJECTION_MATRIX, VIEWPORT_SIZE, 0.5, true, true), 1.0);\n"
	if RegEx.create_from_string("\\bPOSITION\\s*=").search(clean) != null:
		snapping = "\n\tvec4 ps1_view = inverse(PROJECTION_MATRIX) * POSITION;\n\tPOSITION = PROJECTION_MATRIX * vec4(ps1_snap_view_vertex(ps1_view.xyz / ps1_view.w, PROJECTION_MATRIX, VIEWPORT_SIZE, 0.5, true, true), 1.0);\n"
	if vertex == null:
		code += "\nvoid vertex() {" + snapping + "}\n"
	else:
		var depth := 1
		var end := vertex.get_end()
		while end < clean.length() and depth > 0:
			if clean[end] == "{":
				depth += 1
			elif clean[end] == "}":
				depth -= 1
			end += 1
		code = code.insert(end - 1, snapping)
	# Includes must follow shader_type and precede the vertex function.
	var header_end := code.find(";", code.find("shader_type")) + 1
	return code.insert(header_end, "\n" + JITTER_INCLUDE)


func _mask_comments(code: String) -> String:
	var expression := RegEx.create_from_string("//[^\\n]*|/\\*[\\s\\S]*?\\*/")
	var clean := code
	for comment: RegExMatch in expression.search_all(code):
		clean = clean.substr(0, comment.get_start()) + " ".repeat(comment.get_string().length()) + clean.substr(comment.get_end())
	return clean
