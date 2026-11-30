@tool
extends PanelContainer

const BRASS := Color("94754a")
const DARK_BRASS := Color("524027")
const SCREW := Color("827660")


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	# The inset face, brass trim and four slotted screws match LevelProgress.
	draw_rect(Rect2(Vector2(9, 9), size - Vector2(18, 18)), DARK_BRASS, false, 2)
	draw_rect(Rect2(Vector2(11, 11), size - Vector2(22, 22)), BRASS, false)
	draw_rect(Rect2(Vector2(13, 13), size - Vector2(26, 26)), Color("24272b"), false)
	draw_line(Vector2(12, 12), Vector2(size.x - 12, 12), BRASS.lightened(0.22))
	for corner in [Vector2(11, 11), Vector2(size.x - 11, 11),
			Vector2(11, size.y - 11), size - Vector2(11, 11)]:
		draw_circle(corner, 5.0, Color("101012"))
		draw_circle(corner - Vector2(0, 1), 3.0, SCREW)
		draw_line(corner + Vector2(-2, 0), corner + Vector2(2, -2), Color("352d20"))
