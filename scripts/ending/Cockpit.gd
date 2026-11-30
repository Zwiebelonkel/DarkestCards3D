extends Node3D

@onready var rear_view: SubViewport = $RearView
@onready var mirror_camera: Camera3D = $RearView/RearCamera
var _mirror_elapsed := 0.0

func _ready() -> void:
	rear_view.world_3d = get_viewport().find_world_3d()
	var mirror := _bind_screen($MirrorGlass, rear_view, Color(0.65,0.74,0.80))
	mirror.uv1_scale.x = -1.0
	mirror.uv1_offset.x = 1.0
	_update_mirror()

func _process(delta: float) -> void:
	_mirror_elapsed += delta
	if _mirror_elapsed >= 0.125:
		_mirror_elapsed = 0.0
		_update_mirror()

func _update_mirror() -> void:
	mirror_camera.global_transform = global_transform * Transform3D(Basis(Vector3.UP,PI), Vector3(0,1.42,0.94))
	rear_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _bind_screen(surface: MeshInstance3D, screen: SubViewport, tint: Color) -> StandardMaterial3D:
	var display := StandardMaterial3D.new()
	display.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	display.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	display.albedo_color = tint
	display.albedo_texture = screen.get_texture()
	surface.material_override = display
	return display
