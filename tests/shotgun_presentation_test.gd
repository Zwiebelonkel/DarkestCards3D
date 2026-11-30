extends "res://tests/shotgun_finisher_test.gd"
## Exercises the real victory path; saves are redirected in the copied fixture.

var motion_samples: Array[Dictionary] = []


func _run() -> void:
	if not CollectionManager.SAVE_PATH.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute("res://test-user/shotgun-presentation")
	CollectionManager.clear_profile_state()
	GameCurrency.clear_profile_state()
	GameCurrency.set_process(false)
	PlaytimeManager.set_process(false)
	PlaytimeManager.encounter_completed = true
	Localization.set_locale("de")
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	main = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate() as MainScene
	main.greeting_enabled = false
	main.wakeup_blur_duration = 0.01
	main.mouse_tilt_strength = 0.0
	viewport.add_child(main)
	table = main.get_node("ScenePivot/GameTable") as GameTable
	finisher = main.shotgun_encounter
	table.win_shot_fired.connect(func(): shot_count += 1)
	await _settle(0.3)
	for id: String in CollectionManager.RITUAL_CARD_IDS:
		CollectionManager.add_card(id)
		CollectionManager.place_vault_ritual_card(id, CollectionManager.RITUAL_CARD_IDS.find(id))
	check(CollectionManager.claim_vault_ritual_shotgun(), "fixture earns actual ritual ownership")
	table.loss_player_view_return_duration = 0.08
	table.loss_camera_approach_duration = 0.12
	table.pistol_aim_pause = 3.0
	await _start_shotgun()
	await _settle(0.20)
	await _capture("raise")
	await _settle(0.5)
	_pointer(Vector2(640, 360))
	await _settle(0.35)
	var camera_rest := table.table_camera.transform
	var idle_start: Transform3D = finisher.gun.transform
	await _settle(0.35)
	var idle_move := idle_start.origin.distance_to(finisher.gun.position)
	check(idle_move > 0.0001 and idle_move < 0.02, "idle breathes visibly but remains within two centimetres")
	check(table.table_camera.transform.is_equal_approx(camera_rest), "idle moves the weapon without moving the camera")
	await _capture("idle")
	var centered: Quaternion = finisher.gun.basis.get_rotation_quaternion()
	_pointer(Vector2(12800, -7200))
	await _settle(0.35)
	var moved: Quaternion = finisher.gun.basis.get_rotation_quaternion()
	var angle := centered.angle_to(moved)
	check(angle > deg_to_rad(0.15) and angle < deg_to_rad(1.5), "even offscreen mouse movement produces only minimal clamped rotation")
	check(table.table_camera.transform.is_equal_approx(camera_rest), "mouse sway never changes cinematic camera aim")
	await _capture("mouse-limit")
	finisher.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _settle(0.3)
	check(finisher._gun_mouse.length() < 0.12, "losing focus relaxes mouse sway toward neutral")
	_pointer(Vector2(640, 360))
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.FALLING), "one automatic shot starts the fall")
	var shot_pose: Transform3D = finisher.gun.transform
	var elapsed := 0.0
	var shot_started := Time.get_ticks_usec()
	var next_capture := 0.0
	var peak_camera_move := 0.0
	var peak_lift := 0.0
	var peak_back := 0.0
	var peak_upward_barrel := 0.0
	while finisher.stage == finisher.Stage.FALLING:
		var pose: Transform3D = finisher.gun.transform
		peak_camera_move = maxf(peak_camera_move, camera_rest.origin.distance_to(table.table_camera.position))
		peak_lift = maxf(peak_lift, pose.origin.y - shot_pose.origin.y)
		peak_back = maxf(peak_back, pose.origin.z - shot_pose.origin.z)
		peak_upward_barrel = maxf(peak_upward_barrel, pose.basis.z.normalized().y)
		motion_samples.append({"time": elapsed, "position": var_to_str(pose.origin), "barrel_up": pose.basis.z.normalized().y, "visible": finisher.gun.visible})
		if elapsed >= next_capture and elapsed < 0.43:
			await _capture("shot-%03dms" % roundi(elapsed * 1000.0))
			next_capture += 0.05
		await get_tree().process_frame
		elapsed = (Time.get_ticks_usec() - shot_started) / 1000000.0
	check(shot_count == 1 and finisher.shots_fired == 1, "the presentation emits exactly one gameplay shot")
	check(peak_upward_barrel > 0.7 and peak_lift > 1.0 and peak_back > 0.7, "recoil pitches the barrel upward and throws the gun above and behind the camera")
	check(peak_camera_move > 0.04 and peak_camera_move < 0.25, "shotgun produces a strong bounded camera jolt")
	check(not finisher.gun.visible and not finisher._muzzle_flash.visible and not table.player_muzzle_flash.visible, "flight finishes with no weapon or duplicate pistol flash left on screen")
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.FISTS), "the revised shot still reaches the punch sequence")
	table._show_main_menu()
	await _settle()
	# Interrupt each new animation phase, then replay through the real choice.
	for interrupt_at: String in ["raise", "flight"]:
		await _start_shotgun()
		if interrupt_at == "flight":
			table.pistol_aim_pause = 0.01
			check(await _wait_until(func(): return finisher.stage == finisher.Stage.FALLING), "cancellation fixture reaches the flight")
			await _settle(0.08)
		else:
			await _settle(0.12)
		table._show_main_menu()
		await _settle(0.6)
		check(not finisher.is_busy() and not finisher.gun.visible and finisher._gun_tween == null, "reset during %s cannot resurrect the gun" % interrupt_at)
		check(not finisher._muzzle_flash.visible and not finisher.gun.get_node("ShotSound").playing, "reset during %s clears flash and sound" % interrupt_at)
	# Same hand-space path in a taller viewport, without scaling the model.
	viewport.size = Vector2i(960, 720)
	table.pistol_aim_pause = 0.6
	await _start_shotgun()
	_pointer(Vector2(480, 360))
	await _settle(0.65)
	await _capture("aim-4by3")
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.FALLING), "a 4:3 viewport can fire after an interrupted flight")
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.FISTS), "a 4:3 viewport completes the flight and camera transition")
	table._show_main_menu()
	await _settle()
	var report := FileAccess.open("res://test-user/shotgun-presentation/review_report.json", FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks": checks, "failures": failures, "motion_samples": motion_samples, "captures": captures, "audio_driver": AudioServer.get_driver_name()}, "\t"))
	print("SHOTGUN_PRESENTATION_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _start_shotgun() -> void:
	await _begin_win(true)
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.CHOICE), "real victory opens weapon selection")
	await _click_control(finisher._shotgun_button)
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.RAISING), "real shotgun choice raises the weapon")


func _pointer(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	viewport.push_input(event, true)


func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var path := "res://test-user/shotgun-presentation/%s.png" % label
	viewport.get_texture().get_image().save_png(path)
	captures.append(path)
