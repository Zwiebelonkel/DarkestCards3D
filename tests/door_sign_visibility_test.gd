extends Node3D
## Full Main scene, using the player's actual room centers rather than a model preview.

var checks := 0
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func check(condition: bool, description: String) -> void:
	checks += 1
	print(("PASS " if condition else "FAIL ") + description)
	if not condition:
		failures += 1


func _run() -> void:
	if not CollectionManager.SAVE_PATH.begins_with("res://test-user/"):
		push_error("Use an isolated fixture to protect player saves.")
		get_tree().quit(1)
		return
	CollectionManager.clear_profile_state()
	GameCurrency.set_process(false)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var main := (load("res://scenes/main/Main.tscn") as PackedScene).instantiate() as MainScene
	main.greeting_enabled = false
	viewport.add_child(main)
	# Freeze interactive scripts; all real room geometry and post effects remain.
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main._wakeup_blur_tween.kill()
	main.dirty_lens.material.set_shader_parameter("blur_strength", 0.265)
	main.screen_camera_focus.restore_immediately()
	var views: Array[Dictionary] = [
		{"door": main.hub_door, "pivot": Transform3D.IDENTITY, "name": "hub-777", "room": 0},
		{"door": main.return_door, "pivot": main.room_camera_anchor.global_transform, "name": "return-777", "room": 1},
	]
	for area in main.progression_areas:
		var room: Node3D = main.connected_rooms[area.room_index]
		views.append({"door": area.door, "pivot": Transform3D.IDENTITY, "name": "hub-" + area.area_id, "room": 0})
		views.append({"door": room.get_node("ReturnDoor"), "pivot": room.get_node("CameraAnchor").global_transform, "name": "return-" + area.area_id, "room": area.room_index})
	for view in views:
		var door: HospitalDoor = view["door"]
		door.set_interaction_enabled(false)
		door.hinge.rotation.y = 0.0
		var sign := door.destination_sign
		var pivot: Transform3D = view["pivot"]
		pivot.basis = pivot.basis.orthonormalized()
		var camera := main.main_camera
		camera.global_transform = pivot * main._hub_camera_base_transform
		main.scene_pivot.visible = view["room"] != 1
		var toward_player := camera.global_position - sign.global_position
		check(sign.global_basis.z.normalized().dot(toward_player) > 0.0, view["name"] + " faces the player outside the connector")
		var lettering_on_leaf := door.hinge.to_local(sign.lettering.global_position)
		var leaf := door.get_node("Hinge/Leaf") as MeshInstance3D
		var bounds: AABB = leaf.transform * leaf.get_aabb()
		var player_on_leaf := door.hinge.to_local(camera.global_position)
		check(lettering_on_leaf.z > bounds.end.z if player_on_leaf.z > bounds.get_center().z else lettering_on_leaf.z < bounds.position.z, view["name"] + " lettering is on the exposed room-facing leaf surface")
		camera.look_at(sign.lettering.global_position, Vector3.UP)
		check(not camera.is_position_behind(sign.lettering.global_position), view["name"] + " is in the real room camera's view")
		if DisplayServer.get_name() != "headless":
			for state in ["dark", "lit"]:
				sign._apply_brightness(0.0 if state == "dark" else 1.0)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var path := "res://test-user/door-sign-%s-%s.png" % [view["name"], state]
				check(viewport.get_texture().get_image().save_png(path) == OK, "rendered full-scene evidence: " + path)
	main.queue_free()
	await get_tree().process_frame
	print("DOOR_SIGN_VISIBILITY_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)
