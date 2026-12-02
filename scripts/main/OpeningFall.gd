extends Node3D

signal landed
signal finished

const SHAFT_LAYER := 1 << 18
const START_HEIGHT := 218.0
const MOUTH_ABOVE_PLAYER := 4.0
const LANDING_DIP := 2.85
const DESCENT_SECONDS := 6.8
const RECOVERY_SECONDS := 0.68

@export var shaft_environment: Environment
@onready var _canvas: CanvasLayer = $FallingCanvas
@onready var _effect: ShaderMaterial = $FallingCanvas/FallEffect.material
@onready var _falling_audio: AudioStreamPlayer = $Falling
@onready var _landing_audio: AudioStreamPlayer = $Landing

var _camera: Camera3D
var _hub_pose: Transform3D
var _hub_fov: float
var _landing_mask: int
var _landing_environment: Environment
var _elapsed := 0.0
var _has_landed := false


func start(camera: Camera3D) -> void:
	_camera = camera
	_hub_pose = camera.global_transform
	_hub_fov = camera.fov
	_landing_mask = camera.cull_mask
	_landing_environment = camera.environment
	global_position = _hub_pose.origin + Vector3.UP * MOUTH_ABOVE_PLAYER
	for child in get_children():
		if child is MultiMeshInstance3D:
			child.set_instance_shader_parameter("palette_offset", randf())
	_canvas.show()
	_apply_descent(0.0)
	_falling_audio.pitch_scale = _falling_audio.stream.get_length() / DESCENT_SECONDS
	_falling_audio.play()


func _process(delta: float) -> void:
	if not is_instance_valid(_camera):
		return
	_elapsed += delta
	if _elapsed < DESCENT_SECONDS:
		_apply_descent(_elapsed / DESCENT_SECONDS)
		return
	if not _has_landed:
		_apply_descent(1.0)
		_has_landed = true
		_falling_audio.stop()
		_landing_audio.play()
		landed.emit()
	var recovery := clampf((_elapsed - DESCENT_SECONDS) / RECOVERY_SECONDS, 0.0, 1.0)
	# Compress and rebound from floor level before the dialogue takes the camera.
	var dip := 0.20 * sin(PI * minf(recovery * 4.0, 1.0))
	var lift := smoothstep(0.12, 1.0, recovery)
	_camera.global_position = _hub_pose.origin - Vector3.UP * (LANDING_DIP * (1.0 - lift) + dip)
	var kick := deg_to_rad(-8.0) * sin(PI * minf(recovery * 2.5, 1.0))
	_camera.global_basis = _hub_pose.basis * Basis(Vector3.RIGHT, kick)
	_camera.fov = lerpf(78.0, _hub_fov, lift)
	_effect.set_shader_parameter("speed", 0.32 * (1.0 - lift))
	_effect.set_shader_parameter("blackout", smoothstep(0.58, 0.97, recovery))
	if recovery >= 1.0:
		_restore_camera()
		finished.emit()
		if _landing_audio.playing:
			await _landing_audio.finished
		queue_free()


func _apply_descent(t: float) -> void:
	var travel := t * (0.26 + 0.74 * t)
	var height := lerpf(START_HEIGHT, -MOUTH_ABOVE_PLAYER - LANDING_DIP, travel)
	var approach := 1.0 - smoothstep(-MOUTH_ABOVE_PLAYER - LANDING_DIP, 9.0, height)
	var spin := TAU * 1.75 * travel
	var sway := Vector3(sin(spin * 1.3) * 0.65, 0, cos(spin * 0.8) * 0.42)
	_camera.global_position = global_position + Vector3.UP * height + sway * (1.0 - approach)
	var down := Basis(Vector3.UP, spin) * Basis(Vector3.RIGHT, deg_to_rad(-78.0))
	_camera.global_basis = down.slerp(_hub_pose.basis, approach)
	# Layer fast, irregular buffeting over the slower spiral, easing out before impact.
	var shake_strength := lerpf(0.35, 1.0, travel) * smoothstep(0.0, 0.12, t) * (1.0 - approach)
	var shake_time := t * DESCENT_SECONDS
	var shake := Vector3(
		sin(shake_time * 49.0) + 0.45 * sin(shake_time * 83.0),
		sin(shake_time * 61.0 + 1.7) + 0.40 * sin(shake_time * 97.0),
		sin(shake_time * 43.0 + 0.8) + 0.35 * sin(shake_time * 71.0)
	) * shake_strength
	_camera.global_position += _camera.global_basis * (shake * Vector3(0.055, 0.045, 0.018))
	_camera.global_basis *= Basis.from_euler(shake * Vector3(deg_to_rad(1.8), deg_to_rad(1.4), deg_to_rad(2.3)))
	_camera.fov = lerpf(lerpf(76.0, 94.0, travel), 78.0, approach)
	_camera.cull_mask = (SHAFT_LAYER | _landing_mask) if height > 0.0 else _landing_mask
	_camera.environment = shaft_environment if height > 0.0 else _landing_environment
	_effect.set_shader_parameter("speed", lerpf(0.38 + 0.62 * travel, 0.32, approach))


func stop() -> void:
	_falling_audio.stop()
	_landing_audio.stop()
	_restore_camera()


func _restore_camera() -> void:
	if is_instance_valid(_camera):
		_camera.cull_mask = _landing_mask
		_camera.environment = _landing_environment
		_camera.fov = _hub_fov
		if _camera.is_inside_tree():
			_camera.global_transform = _hub_pose
	_camera = null
	_canvas.hide()
	hide()

