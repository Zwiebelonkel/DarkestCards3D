extends Node3D
## Only the eyes, shaft and dialogue are visible during the return to the dark room.
## Keep this finale independent of the interactive table and its initialization.

func _ready() -> void:
	$SatanGreeting.finished.connect(_show_ending)
	$SatanGreeting.start(self, $Camera, $Satan, true)

func _show_ending() -> void:
	var title: Label = $ReturnEnding/Black/Title
	title.text = Localization.text("ENDE")
	$ReturnEnding.show()
	var fade := create_tween()
	fade.tween_property(title, "modulate:a", 1.0, 0.55)
	fade.tween_interval(2.0)
	fade.tween_property(title, "modulate:a", 0.0, 0.65)
	fade.tween_callback(func(): get_tree().change_scene_to_file("res://scenes/ui/credits.tscn"))
