extends RefCounted

const PRESENTATION := preload("res://scripts/ui/CollectionPresentation.gd")
const ITEM := preload("res://scripts/props/StoryItem3D.gd")


static func play(parent: Node, instance: Dictionary, camera: Camera3D, origin: Vector3, follow_camera: bool = false) -> Node3D:
	if not is_instance_valid(camera) or not parent.is_inside_tree():
		return null
	var data := CardData.merge_card_and_instance(CardDatabase.get_card(str(instance["card_id"])), instance)
	if ITEM.supports(data):
		return _play_object(data, camera, origin)
	var card := PRESENTATION.create(data, camera if follow_camera else parent)
	card.name = "DiscoveredUsbSecret" if instance.get("card_id") == "usb_stick" else "DiscoveredPropSecret"
	card.top_level = not follow_camera
	# The shared factory has already parented and configured this preview.
	_disable_picking(card)
	# A station can refocus as its item tray closes. Keep these optional
	# camera-relative reveals visible throughout that camera movement.
	var facing := Basis.IDENTITY if follow_camera else camera.global_basis.orthonormalized()
	var destination := Vector3(0, -0.08, -1.6) if follow_camera else camera.global_position - facing.z * 1.6 - facing.y * 0.08
	var transform_property := "transform" if follow_camera else "global_transform"
	card.set(transform_property, Transform3D(facing.scaled(Vector3.ONE * 0.15), camera.to_local(origin) if follow_camera else origin))
	var reveal := card.create_tween()
	reveal.tween_property(card, transform_property, Transform3D(facing, destination), 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for angle in [-18.0, 18.0, 0.0]:
		var pose := Transform3D(facing * Basis(Vector3.UP, deg_to_rad(angle)), destination)
		reveal.tween_property(card, transform_property, pose, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	reveal.tween_property(card, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	reveal.tween_callback(card.queue_free)
	return card


static func _play_object(data: Dictionary, camera: Camera3D, origin: Vector3) -> Node3D:
	# Camera parenting also follows tray refocus and room return camera movement.
	var item := PRESENTATION.create(data, camera) as ITEM
	item.name = "DiscoveredStoryItem"
	item.position = camera.to_local(origin)
	item.scale = Vector3.ONE * 0.12
	var reveal := item.create_tween()
	reveal.set_parallel(true)
	reveal.tween_property(item, "position", Vector3(0, -0.05, -1.6), 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	reveal.tween_property(item, "scale", Vector3.ONE, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	reveal.chain().tween_property(item.get_node("Turntable"), "rotation:y", TAU, 3.6).set_trans(Tween.TRANS_LINEAR)
	reveal.chain().tween_property(item, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	reveal.chain().tween_callback(item.queue_free)
	return item


static func _disable_picking(node: Node) -> void:
	if node is Area3D:
		node.input_ray_pickable = false
		node.collision_layer = 0
		node.collision_mask = 0
		node.set_meta("keep_input_ray_pickable_disabled", true)
	for child in node.get_children():
		_disable_picking(child)
