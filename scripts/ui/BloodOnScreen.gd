extends ColorRect
## Bounded, independently falling screen droplets. All randomness is cosmetic.

const MAX_DROPS := 48
const DROPS_PER_HIT := 6

var active_drops := 0
var splashes_spawned := 0
var _drops := PackedVector4Array()
var _motion := PackedVector4Array()
var _next_slot := 0
var _random := RandomNumberGenerator.new()
var _material: ShaderMaterial
@onready var _screen_copy: BackBufferCopy = $"../BloodRefractionCopy"


func _ready() -> void:
	_material = material.duplicate() as ShaderMaterial
	material = _material
	_random.randomize()
	clear()


func splash() -> void:
	var origin := Vector2(_random.randf_range(0.18, 0.82), _random.randf_range(0.16, 0.57))
	for index in range(DROPS_PER_HIT):
		var radius := _random.randf_range(0.022, 0.041) if index < 2 else _random.randf_range(0.004, 0.014)
		var position_uv := origin + Vector2(_random.randf_range(-0.15, 0.15), _random.randf_range(-0.10, 0.13))
		_drops[_next_slot] = Vector4(clampf(position_uv.x, 0.04, 0.96), clampf(position_uv.y, 0.05, 0.78), radius, 0.0)
		_motion[_next_slot] = Vector4(_random.randf_range(0.012, 0.032), _random.randf_range(4.5, 6.5), _random.randf_range(0.0, TAU), _random.randf_range(0.04, 0.11))
		_next_slot = (_next_slot + 1) % MAX_DROPS
	splashes_spawned += 1
	_upload()
	_screen_copy.show()
	show()
	set_process(true)


func _process(delta: float) -> void:
	for index in range(MAX_DROPS):
		var drop := _drops[index]
		if drop.z <= 0.0:
			continue
		drop.w += delta
		_drops[index] = Vector4.ZERO if drop.w >= _motion[index].y else drop
	_upload()
	if active_drops == 0:
		_screen_copy.hide()
		hide()
		set_process(false)


func clear() -> void:
	_drops.resize(MAX_DROPS)
	_drops.fill(Vector4.ZERO)
	_motion.resize(MAX_DROPS)
	_motion.fill(Vector4.ZERO)
	_next_slot = 0
	splashes_spawned = 0
	active_drops = 0
	if _material != null:
		_upload()
	if is_instance_valid(_screen_copy):
		_screen_copy.hide()
	hide()
	set_process(false)


func _upload() -> void:
	active_drops = 0
	for drop in _drops:
		if drop.z > 0.0:
			active_drops += 1
	_material.set_shader_parameter("drops", _drops)
	_material.set_shader_parameter("motion", _motion)
