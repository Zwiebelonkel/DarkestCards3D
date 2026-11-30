extends RefCounted

const LOG_DISTANCE := 775.0
# Offsets are measured from the central reservation. One carriageway has two lanes.
const LEFT_LIMIT := 2.6
const RIGHT_LIMIT := 9.25

static func frame(distance: float) -> Transform3D:
	var x := 23.0 * sin(distance / 84.0) + 13.0 * sin(distance / 132.0 + 1.7)
	var slope := 23.0 / 84.0 * cos(distance / 84.0) + 13.0 / 132.0 * cos(distance / 132.0 + 1.7)
	return Transform3D(Basis(Vector3.UP, -atan(slope)), Vector3(x, 0.0, -distance))

static func point(distance: float, offset: float, height := 0.0) -> Vector3:
	return frame(distance) * Vector3(offset, height, 0.0)
