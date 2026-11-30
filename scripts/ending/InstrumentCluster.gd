extends Node3D

@onready var speed_needle: Node3D = $Speedometer/Needle
@onready var rpm_needle: Node3D = $Tachometer/Needle

var kph := 0

func set_readings(speed: float, rpm: float) -> void:
	kph = roundi(speed)
	speed_needle.rotation.z = _needle_angle(speed / 160.0)
	rpm_needle.rotation.z = _needle_angle(rpm / 8000.0)

func _needle_angle(fraction: float) -> float:
	return deg_to_rad(133.0 - 266.0 * clampf(fraction, 0.0, 1.0))
