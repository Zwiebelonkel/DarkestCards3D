extends RefCounted
## Both journal and upgrade wall use the same object/card choice.

const ITEM := preload("res://scripts/props/StoryItem3D.gd")
const CARD := preload("res://scenes/table/Card3D.tscn")


static func create(data: Dictionary, parent: Node) -> Node3D:
	var visual: Node3D = ITEM.new() if ITEM.supports(data) else CARD.instantiate()
	parent.add_child(visual)
	update(visual, data)
	return visual


static func update(visual: Node3D, data: Dictionary) -> void:
	visual.setup(data)
	if visual is Card3D:
		visual.description_label.skip()
	_disable_input(visual)


static func clearance(visual: Node3D) -> float:
	return visual.surface_clearance() if visual is ITEM else 0.0


static func _disable_input(node: Node) -> void:
	if node is CollisionObject3D:
		node.input_ray_pickable = false
		node.collision_layer = 0
		node.collision_mask = 0
		node.set_meta("keep_input_ray_pickable_disabled", true)
	for child in node.get_children():
		_disable_input(child)
