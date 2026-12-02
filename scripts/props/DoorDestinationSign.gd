extends Node3D
class_name DoorDestinationSign
## A room's saved key activation powers both sides of its doorway.

const DARK_TEXT := Color(0.075, 0.055, 0.025, 1.0)
const LIT_TEXT := Color(1.0, 0.68, 0.32, 1.0)
const FLICKER_LEVELS := [1.0, 0.0, 0.7, 0.0, 1.0, 0.15, 1.0]
const FLICKER_TIMES := [0.07, 0.09, 0.05, 0.12, 0.08, 0.12, 0.18]

var access_area_id := ""
var powered := false
var _flicker_tween: Tween

@onready var lettering: Label3D = $Lettering
@onready var glow: OmniLight3D = $Glow


func _ready() -> void:
	for node in $Model.find_children("*", "MeshInstance3D", true, false):
		var model := node as MeshInstance3D
		for surface in range(model.mesh.get_surface_count()):
			var source := model.get_active_material(surface) as BaseMaterial3D
			if source != null:
				var material := source.duplicate() as BaseMaterial3D
				material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				model.set_surface_override_material(surface, material)
	CollectionManager.collection_changed.connect(_refresh_access)
	_apply_brightness(0.0)
	hide()


func configure(destination: String, area_id: String) -> void:
	access_area_id = area_id
	lettering.text = destination
	# Existing saves start steadily lit, without replaying the first-use flicker.
	_stop_flicker()
	powered = CollectionManager.has_area_access(access_area_id)
	_apply_brightness(1.0 if powered else 0.0)
	visible = not destination.is_empty() and not access_area_id.is_empty()


func show_demo_lock() -> void:
	access_area_id = ""
	lettering.text = "Out of Demo"
	Localization.fit_text_3d(lettering, 0.82)
	_stop_flicker()
	powered = false
	_apply_brightness(1.0)
	glow.hide()
	show()


func _refresh_access(_card_ids: Array[String] = []) -> void:
	if access_area_id.is_empty():
		return
	var accessible := CollectionManager.has_area_access(access_area_id)
	if accessible == powered:
		return
	powered = accessible
	_stop_flicker()
	if not powered:
		_apply_brightness(0.0)
		return
	_flicker_tween = create_tween()
	for index in range(FLICKER_LEVELS.size()):
		_flicker_tween.tween_callback(_apply_brightness.bind(FLICKER_LEVELS[index]))
		_flicker_tween.tween_interval(FLICKER_TIMES[index])
	_flicker_tween.tween_callback(_finish_flicker)


func _finish_flicker() -> void:
	_flicker_tween = null
	_apply_brightness(1.0)


func _apply_brightness(amount: float) -> void:
	lettering.modulate = DARK_TEXT.lerp(LIT_TEXT, amount)
	glow.light_energy = 0.06 * amount
	glow.visible = amount > 0.0


func _stop_flicker() -> void:
	if _flicker_tween != null:
		_flicker_tween.kill()
		_flicker_tween = null


func _exit_tree() -> void:
	_stop_flicker()
