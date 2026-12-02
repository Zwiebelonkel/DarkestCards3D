extends Node3D
## Per-card status presentation. Separate meshes preserve blood overlays and
## the base material's shine/Holo passes without editing any shared resources.

const POISON_SHADER := preload("res://assets/shader/poison.gdshader")
const CURSE_SHADER := preload("res://assets/shader/curse.gdshader")
const HEAL_SHADER := preload("res://assets/shader/heal.gdshader")
const CURSE_SOUND := preload("res://assets/sounds/SFX/effects/curse.mp3")
const POISON_FADE := 0.2
const CURSE_APPEAR := 0.35
const CURSE_HOLD := 0.55
const CURSE_FADE := 0.4
const HEAL_DURATION := 0.7

var _body: MeshInstance3D
var _artwork: MeshInstance3D
var _poison_meshes: Array[MeshInstance3D] = []
var _poison_materials: Array[ShaderMaterial] = []
var _poison_active := false
var _poison_strength := 0.0
var _poison_tween: Tween
var _curse_mesh: MeshInstance3D
var _curse_material: ShaderMaterial
var _curse_tween: Tween
var _heal_meshes: Array[MeshInstance3D] = []
var _heal_materials: Array[ShaderMaterial] = []
var _heal_tween: Tween


func configure(body: MeshInstance3D, artwork: MeshInstance3D) -> void:
	_body = body
	_artwork = artwork


func sync_poison(active: bool, animate: bool = true) -> void:
	if active == _poison_active:
		return
	_poison_active = active
	if is_instance_valid(_poison_tween):
		_poison_tween.kill()
	if active:
		_ensure_poison_meshes()
		for mesh in _poison_meshes:
			mesh.show()
	var target := 1.0 if active else 0.0
	if not animate:
		_set_poison_strength(target)
		return
	_poison_tween = create_tween()
	_poison_tween.tween_method(_set_poison_strength, _poison_strength, target, POISON_FADE)


func play_curse() -> void:
	var sound := AudioStreamPlayer.new()
	sound.stream = CURSE_SOUND
	sound.bus = &"SFX"
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()
	_ensure_curse_mesh()
	if is_instance_valid(_curse_tween):
		_curse_tween.kill()
	_curse_material.set_shader_parameter("appear", 0.0)
	_curse_material.set_shader_parameter("intensity", 2.2)
	_curse_mesh.show()
	_curse_tween = create_tween()
	_curse_tween.tween_method(_set_curse_appear, 0.0, 1.0, CURSE_APPEAR)
	_curse_tween.tween_interval(CURSE_HOLD)
	_curse_tween.tween_method(_set_curse_appear, 1.0, 0.0, CURSE_FADE)
	_curse_tween.parallel().tween_method(_set_curse_intensity, 2.2, 0.0, CURSE_FADE)
	_curse_tween.tween_callback(_curse_mesh.hide)


func play_sweep(use_strength_palette: bool) -> void:
	_ensure_heal_meshes()
	if is_instance_valid(_heal_tween):
		_heal_tween.kill()
	_set_heal_progress(0.0)
	for material in _heal_materials:
		material.set_shader_parameter("use_strength_palette", use_strength_palette)
	for mesh in _heal_meshes:
		mesh.show()
	_heal_tween = create_tween()
	_heal_tween.tween_method(_set_heal_progress, 0.0, 1.0, HEAL_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_heal_tween.tween_callback(_hide_heal_meshes)


func reset() -> void:
	if is_instance_valid(_poison_tween):
		_poison_tween.kill()
	if is_instance_valid(_curse_tween):
		_curse_tween.kill()
	if is_instance_valid(_heal_tween):
		_heal_tween.kill()
	_set_heal_progress(1.0)
	_hide_heal_meshes()
	_poison_active = false
	_set_poison_strength(0.0)
	if is_instance_valid(_curse_mesh):
		_curse_mesh.hide()


func _set_poison_strength(value: float) -> void:
	_poison_strength = value
	for material in _poison_materials:
		material.set_shader_parameter("strength", value)
	if value <= 0.0:
		for mesh in _poison_meshes:
			mesh.hide()


func _ensure_poison_meshes() -> void:
	if not _poison_meshes.is_empty():
		return
	_poison_meshes = _make_surface_meshes(POISON_SHADER, "Poison", 3)
	for mesh in _poison_meshes:
		var material := mesh.material_override as ShaderMaterial
		material.set_shader_parameter("strength", 0.0)
		_poison_materials.append(material)


func _ensure_heal_meshes() -> void:
	if not _heal_meshes.is_empty():
		return
	_heal_meshes = _make_surface_meshes(HEAL_SHADER, "Heal", 4)
	var body_bounds: AABB = (global_transform.affine_inverse() * _body.global_transform) * _body.get_aabb()
	for mesh in _heal_meshes:
		var material := mesh.material_override as ShaderMaterial
		material.set_shader_parameter("card_y_min", body_bounds.position.y)
		material.set_shader_parameter("card_y_max", body_bounds.end.y)
		_heal_materials.append(material)


func _set_heal_progress(value: float) -> void:
	for material in _heal_materials:
		material.set_shader_parameter("progress", value)


func _hide_heal_meshes() -> void:
	for mesh in _heal_meshes:
		mesh.hide()


func _make_surface_meshes(shader: Shader, prefix: String, priority: int) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	var card_inverse := global_transform.affine_inverse()
	var artwork_transform := card_inverse * _artwork.global_transform
	var artwork_bounds: AABB = artwork_transform * _artwork.get_aabb()
	var artwork_rect := Vector4(artwork_bounds.position.x, artwork_bounds.position.y, artwork_bounds.end.x, artwork_bounds.end.y)
	for source: MeshInstance3D in [_body, _artwork]:
		if source == null or source.mesh == null:
			continue
		var mesh := MeshInstance3D.new()
		mesh.name = prefix + ("Body" if source == _body else "Artwork")
		mesh.mesh = source.mesh
		mesh.transform = card_inverse * source.global_transform
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var material := ShaderMaterial.new()
		material.shader = shader
		material.render_priority = priority
		material.set_shader_parameter("grow", 0.001 / maxf(mesh.transform.basis.get_scale().z, 0.001))
		material.set_shader_parameter("use_card_projection", true)
		material.set_shader_parameter("card_space_transform", mesh.transform)
		material.set_shader_parameter("exclude_artwork", source == _body)
		material.set_shader_parameter("artwork_rect", artwork_rect)
		mesh.material_override = material
		add_child(mesh)
		meshes.append(mesh)
	return meshes


func _ensure_curse_mesh() -> void:
	if is_instance_valid(_curse_mesh):
		return
	_curse_material = ShaderMaterial.new()
	_curse_material.shader = CURSE_SHADER
	_curse_material.set_shader_parameter("appear", 0.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 1.6)
	_curse_mesh = MeshInstance3D.new()
	_curse_mesh.name = "CurseCircle"
	_curse_mesh.mesh = quad
	_curse_mesh.material_override = _curse_material
	_curse_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_curse_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# Card-local XY is parallel to the tabletop. Put the circle inside the
	# underside so it stays above the table and the card occludes its centre.
	var body_bounds: AABB = (global_transform.affine_inverse() * _body.global_transform) * _body.get_aabb()
	_curse_mesh.position.z = body_bounds.position.z + 0.003
	add_child(_curse_mesh)


func _set_curse_appear(value: float) -> void:
	_curse_material.set_shader_parameter("appear", value)


func _set_curse_intensity(value: float) -> void:
	_curse_material.set_shader_parameter("intensity", value)
