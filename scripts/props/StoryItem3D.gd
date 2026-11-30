extends Node3D
class_name StoryItem3D
## Shared physical presentation. Collection IDs stay compatible with saved games.

const MODEL_SCENES := {
	"silver_bullet": "res://scenes/props/story_items/SilverBullet.tscn",
	"holy_water": "res://scenes/props/story_items/HolyWater.tscn",
	"crucifix": "res://scenes/props/story_items/Crucifix.tscn",
	"jester_eye": "res://scenes/props/story_items/JesterEye.tscn",
	"toilet_paper": "res://scenes/props/story_items/ToiletPaper.tscn",
}

var card_data: Dictionary = {}
var model: Node3D
var bounds := AABB()
var _spin: Node3D


static func supports(data: Dictionary) -> bool:
	return MODEL_SCENES.has(str(data.get("id", data.get("card_id", ""))))


func setup(data: Dictionary) -> void:
	card_data = data.duplicate(true)
	if model != null:
		return
	var item_id := str(data.get("id", data.get("card_id", "")))
	_spin = Node3D.new()
	_spin.name = "Turntable"
	add_child(_spin)
	model = (load(MODEL_SCENES[item_id]) as PackedScene).instantiate() as Node3D
	_spin.add_child(model)
	bounds = model.get_meta("display_bounds", AABB())
	# This box is geometric picking only and never intercepts world input.
	var area := Area3D.new()
	area.name = "Area3D"
	area.collision_layer = 0
	area.collision_mask = 0
	area.input_ray_pickable = false
	area.monitoring = false
	area.monitorable = false
	area.set_meta("keep_input_ray_pickable_disabled", true)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = bounds.size.max(Vector3(0.36, 0.36, 0.18))
	collision.shape = shape
	area.add_child(collision)
	add_child(area)


func bounds_in_basis(basis: Basis) -> AABB:
	return _mesh_bounds(model, Transform3D(basis, Vector3.ZERO))


func _mesh_bounds(node: Node3D, parent_pose: Transform3D) -> AABB:
	var pose := parent_pose * node.transform
	var result := AABB()
	var found := false
	if node is MeshInstance3D and node.mesh != null:
		result = pose * node.get_aabb()
		found = true
	for child in node.get_children():
		if child is Node3D:
			var child_bounds := _mesh_bounds(child, pose)
			if child_bounds.size.length_squared() > 0.000001:
				result = result.merge(child_bounds) if found else child_bounds
				found = true
	return result


func surface_clearance() -> float:
	return bounds.size.z * 0.5
