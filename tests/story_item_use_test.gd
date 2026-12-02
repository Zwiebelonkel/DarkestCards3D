extends "res://tests/prisoner_dialogue_test.gd"


func _run() -> void:
	if not CollectionManager.SAVE_PATH.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	GameCurrency.set_process(false)
	PlaytimeManager.set_process(false)
	PlaytimeManager.encounter_completed = true
	CollectionManager.clear_profile_state()
	DeckManager.clear_profile_state()
	GameCurrency.reset_progression()
	GameCurrency._rescued_npcs["jester"] = true
	GameCurrency._rescued_npcs["prisoner"] = true
	CollectionManager.add_card("jester_eye")
	CollectionManager.add_card("toilet_paper")
	var collection_before := FileAccess.get_file_as_bytes(CollectionManager.SAVE_PATH)
	var currency_before := GameCurrency.get_coin_cents()
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.own_world_3d = true
	viewport.physics_object_picking = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	viewport.notify_mouse_entered()
	main = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate() as MainScene
	main.greeting_enabled = false
	main.wakeup_blur_duration = 0.01
	main.mouse_tilt_strength = 0
	viewport.add_child(main)
	await _settle(0.3)
	get_tree().paused = false
	main._wakeup_blur_tween.kill()
	main._wakeup_blur_material.set_shader_parameter("blur_strength", main.WAKEUP_BLUR_END)
	check(not main._can_play_tray_item("basement_key"), "ordinary keys cannot trigger cosmetic item gestures")
	for room in range(6):
		main._active_room = room
		main._active_side = 0
		check(main._can_play_tray_item("jester_eye") and main._can_play_tray_item("toilet_paper") and main._access_key_context_is_safe(), "owned cosmetic items and their tray work away from recipients in room %d" % room)
	main._active_room = 0
	main.pause_menu.open()
	check(not main._can_play_tray_item("jester_eye"), "Pause prevents starting an item gesture")
	main.pause_menu.close()
	await _settle()
	await _click_item("jester_eye")
	check(main._is_tray_item_busy(), "a real bottom-tray eye click starts the toss")
	if not main._is_tray_item_busy():
		get_tree().quit(1)
		return
	var gesture := main._tray_item_use
	check(gesture._rig.find_children("*", "Sprite3D", true, false).is_empty(), "the gesture contains no hand sprites")
	gesture.set_process(false)
	var saved_pose: Transform3D = gesture._camera_pose
	var saved_fov: float = main.main_camera.fov
	check(not main.access_key_tray.is_expanded() and not main._can_turn(false) and not main._can_travel_between_rooms() and not main._journal_context_is_safe(), "the gesture folds the tray and locks navigation, doors and journal")
	check(not main._request_turn(1) and main._active_side == 0, "turn input cannot steal the gesture camera")
	main._on_access_key_requested("toilet_paper")
	check(gesture.item_id == "jester_eye" and gesture.get_child_count() == 1, "another item request cannot overlap the current gesture")
	gesture._apply_pose(0.5)
	var launch: Vector3 = gesture._item.position
	await _capture("eye-raised")
	gesture._apply_pose(1.2)
	var apex: Vector3 = gesture._item.position
	var direction: Vector3 = (gesture._item.global_position - main.main_camera.global_position).normalized()
	check(apex.y > launch.y + 0.8 and is_equal_approx(apex.x, 0.0), "the eye follows a high left-to-right throwing arc")
	check((-main.main_camera.global_basis.z).dot(direction) > 0.98 and not main.main_camera.global_basis.is_equal_approx(saved_pose.basis), "the camera looks upward to track the actual eye position")
	check(gesture._rig.global_transform.is_equal_approx(saved_pose), "tracking never drags the world-space trajectory with the camera")
	await _capture("eye-apex")
	gesture._apply_pose(1.85)
	check(gesture._item.position.x > launch.x + 0.55, "the eye lands on the opposite side of its throwing arc")
	await _capture("eye-caught")
	gesture._apply_pose(2.6)
	check(main.main_camera.unproject_position(gesture._item.global_position).y > viewport.size.y, "after the arc the eye stows below the screen")
	gesture.cancel()
	check(main.main_camera.global_transform.is_equal_approx(saved_pose) and main.main_camera.fov == saved_fov, "the eye restores the exact camera pose and lens")
	await _settle()
	await _click_item("toilet_paper")
	check(main._is_tray_item_busy() and gesture.item_id == "toilet_paper", "a real tray click also starts the paper gesture")
	gesture.set_process(false)
	saved_pose = gesture._camera_pose
	gesture._apply_pose(1.15)
	check(gesture._sheet.visible and gesture._sheet.mesh.get_surface_count() == 1, "a separate curved sheet visibly pulls out of the original roll model")
	var attached: Vector3 = gesture._sheet.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0] - gesture._item.position
	var tip: Vector3 = gesture._item.transform * gesture._paper_edge_a
	check((gesture._sheet.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0] as Vector3).distance_to(tip) < 0.0001, "the pulled sheet joins the model's actual protruding paper edge")
	await _capture("paper-pull")
	gesture._apply_pose(1.45)
	var torn: Vector3 = gesture._sheet.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0] - gesture._item.position
	check(torn.distance_to(attached) > 0.15, "the paper separates from the roll at the tear")
	await _capture("paper-tear")
	gesture._apply_pose(1.6)
	var stow_start := main.main_camera.unproject_position(gesture._item.global_position).y
	await _capture("roll-stow-start")
	gesture._apply_pose(1.8)
	check(gesture._item.visible and main.main_camera.unproject_position(gesture._item.global_position).y > stow_start + 100.0, "the roll moves smoothly toward the bottom of the live camera view")
	await _capture("roll-stow-moving")
	gesture._apply_pose(1.9)
	var below_screen := true
	for vertex: Vector3 in gesture._sheet.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		below_screen = below_screen and main.main_camera.unproject_position(gesture._sheet.to_global(vertex)).y > viewport.size.y
	check(gesture._sheet.visible and below_screen, "the torn sheet travels completely below the screen before it is hidden")
	gesture._apply_pose(2.05)
	check(gesture._item.visible and _roll_is_below_screen(gesture._item), "the entire roll exits below the frame without being switched invisible")
	await _capture("roll-stowed")
	gesture._apply_pose(2.1)
	check((-main.main_camera.global_basis.z).dot(saved_pose.basis.y) < -0.5, "the camera dips downward after tearing the sheet")
	var first_shake := main.main_camera.global_transform
	gesture._apply_pose(2.23)
	check(not main.main_camera.global_basis.is_equal_approx(first_shake.basis) and main.main_camera.global_position.distance_to(saved_pose.origin) < 0.02, "the downward gesture adds a small bounded camera shake")
	check(not gesture._sheet.visible and _roll_is_below_screen(gesture._item), "the roll and detached sheet remain below the screen during the downward gesture")
	await _capture("paper-look-down")
	gesture._apply_pose(3.2)
	check(_roll_is_below_screen(gesture._item), "the roll stays outside the frame as the camera returns to its original view")
	_key(KEY_ESCAPE)
	check(not main._is_tray_item_busy() and main.main_camera.global_transform.is_equal_approx(saved_pose), "Escape cancels the gesture and restores the camera immediately")
	await _settle()
	main._active_room = 2
	main._active_side = main.graveyard_jester.view_side
	check(not main._can_play_tray_item("jester_eye") and main._can_play_tray_item("toilet_paper"), "the Jester's own viewpoint reserves the eye for its exchange")
	main._crypt_gate_close = true
	main._active_side = 0
	check(not main._can_play_tray_item("toilet_paper") and main._can_play_tray_item("jester_eye"), "the prisoner's own viewpoint reserves paper for its exchange")
	main._crypt_gate_close = false
	main._active_room = 0
	main._active_side = 0
	main._on_access_key_requested("jester_eye")
	check(main._is_tray_item_busy(), "the same owned eye can be used again after cancellation")
	gesture._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not main._is_tray_item_busy(), "focus loss safely ends a gesture")
	check(get_tree().get_nodes_in_group("used_toilet_paper").is_empty(), "cancelling either gesture throws no used paper")
	await _settle()
	main._on_access_key_requested("toilet_paper")
	check(await _wait_until(func(): return not main._is_tray_item_busy(), 6000), "the complete paper animation ends automatically without input")
	var litter := get_tree().get_nodes_in_group("used_toilet_paper")
	check(litter.size() == 1 and litter[0] is RigidBody3D and litter[0].get_parent() == main, "completing the paper gesture throws exactly one independent physics sheet")
	await _capture("paper-thrown")
	await _settle()
	check(main._can_turn(false) and not main.pause_menu._cinematic_locked and not main.level_progress.is_queued_for_deletion(), "normal navigation and menus are restored after the animation")
	check(CollectionManager.get_amount("jester_eye") == 1 and CollectionManager.get_amount("toilet_paper") == 1 and GameCurrency.get_coin_cents() == currency_before, "repeated gestures consume no items, rewards or money")
	check(FileAccess.get_file_as_bytes(CollectionManager.SAVE_PATH) == collection_before, "cosmetic use leaves the collection save byte-for-byte unchanged")
	main._on_access_key_requested("jester_eye")
	main.queue_free()
	await get_tree().process_frame
	viewport.queue_free()
	await get_tree().process_frame
	check(get_tree().get_nodes_in_group("used_toilet_paper").is_empty(), "scene teardown removes any remaining used paper")
	print("STORY_ITEM_USE_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _roll_is_below_screen(item: Node3D) -> bool:
	var bounds: AABB = item.get_meta("display_bounds")
	for corner in range(8):
		var point := item.to_global(bounds.get_endpoint(corner))
		if main.main_camera.is_position_behind(point) or main.main_camera.unproject_position(point).y <= viewport.size.y:
			return false
	return true


func _click_item(id: String) -> void:
	_move_pointer(Vector2(640, 719))
	await _settle(0.6)
	var tray := main.access_key_tray
	check(tray.is_expanded() and tray._key_can_be_used(id), "the tray offers its contextual action for " + id)
	var tile: MeshInstance3D = tray._key_tiles[id]
	_button(MOUSE_BUTTON_LEFT, main.main_camera.unproject_position(tile.global_position))


func _capture(stage: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	viewport.get_texture().get_image().save_png("res://test-user/item-use-" + stage + ".png")
