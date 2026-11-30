extends "res://tests/prisoner_dialogue_test.gd"

var table: GameTable
var finisher: Node3D
var captures: Array[String] = []
var shot_count := 0
var panic_shake_peaks: Array[float] = []


func _run() -> void:
	if not CollectionManager.SAVE_PATH.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute("res://test-user/finisher")
	CollectionManager.clear_profile_state()
	GameCurrency.clear_profile_state()
	GameCurrency.set_process(false)
	PlaytimeManager.set_process(false)
	PlaytimeManager.encounter_completed = true
	Localization.set_locale("de")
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
	main.mouse_tilt_strength = 0.0
	viewport.add_child(main)
	table = main.get_node("ScenePivot/GameTable") as GameTable
	finisher = main.shotgun_encounter
	table.win_shot_fired.connect(func(): shot_count += 1)
	await _settle(0.5)
	check(not finisher.is_busy() and not finisher.gun.visible and not main.level_progress.shotgun_rack.visible, "no gun is equipped or displayed in the inventory")
	check(not finisher.fists.is_visible_in_tree(), "authored fists start hidden")
	_configure_timings()
	await _begin_win(false)
	check(not finisher.can_offer(), "without shotgun ownership a story win retains its pistol exit")
	table._on_exit_button_pressed()
	check(await _wait_until(func(): return table.player_gun_mount.visible), "unowned win raises the original pistol")
	_send_key(KEY_SPACE, true)
	await _settle(0.15)
	check(not table._loss_exit_running, "ordinary pistol victory can still be skipped")
	_send_key(KEY_SPACE, false)
	for id: String in CollectionManager.RITUAL_CARD_IDS:
		CollectionManager.add_card(id)
		CollectionManager.place_vault_ritual_card(id, CollectionManager.RITUAL_CARD_IDS.find(id))
	check(CollectionManager.claim_vault_ritual_shotgun(), "the actual ritual saves shotgun ownership")
	check(not finisher.gun.visible and not main.level_progress.shotgun_rack.visible, "owned shotgun stays out of the inventory and hub view")
	CollectionManager.reload_profile()
	check(CollectionManager.get_vault_ritual_state().shotgun_collected, "shotgun unlock survives reload")
	await _begin_win(true)
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.CHOICE), "every owned story victory automatically offers a weapon choice")
	await _capture("choice")
	var coins := GameCurrency.get_coin_cents()
	_send_key(KEY_SPACE, true)
	_send_key(KEY_SPACE, false)
	await _settle()
	check(finisher.stage == finisher.Stage.CHOICE and not table._exit_skip_requested, "Space cannot skip or accidentally choose a weapon")
	check(GameCurrency.get_coin_cents() == coins, "weapon-choice input cannot activate the clicker")
	await _click_control(finisher._pistol_button)
	check(await _wait_until(func(): return table.player_gun_mount.visible), "pistol choice uses the previous win cinematic")
	check(not finisher.gun.visible, "pistol choice never raises the shotgun")
	_send_key(KEY_SPACE, true)
	_send_key(KEY_SPACE, false)
	await _settle(0.15)
	await _begin_win(true)
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.CHOICE), "choosing pistol does not consume ownership or remember the previous choice")
	await _click_control(finisher._shotgun_button)
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.RAISING), "shotgun choice starts the 3D weapon raise")
	check(finisher.gun.visible and not table.player_gun_mount.visible, "the shotgun replaces the pistol viewmodel")
	await _settle(table.win_gun_raise_duration + 0.035)
	await _capture("shotgun-raised")
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.FALLING), "the shotgun fires before Satan falls")
	check(finisher.shots_fired == 1 and table.dealer_satan.texture == table.SATAN_PANIC_TEXTURE, "one shot starts the looping Panic pose without dialogue")
	check(not is_instance_valid(finisher.story_dialogue), "the fall and initial punches have no conversation")
	await _capture("falling")
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.CIRCLING), "the camera jumps over the table after the fall")
	await _capture("camera-jumping")
	await _check_approach_camera()
	check(absf(table.satan_motion_root.global_position.y - finisher._floor_height(table.satan_motion_root.global_position) - 0.008) < 0.001, "Satan lies directly on the authored hospital floor")
	check(table.satan_motion_root.global_basis.z.normalized().dot(Vector3.UP) > 0.999 and table.dealer_satan.material_override.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED, "both the sprite plane and its material remain completely flat")
	check(table.dealer_satan.billboard == BaseMaterial3D.BILLBOARD_DISABLED and table.dealer_satan.loop, "fallen Satan uses a floor-aligned, looping Panic sprite")
	check(finisher.fists.frame == 0 and finisher.fists.is_visible_in_tree(), "frame one is the visible idle pose")
	check(finisher.punches_required == 30, "the ending requires three phases of ten punches")
	await _capture("fists-idle")
	var pool: MeshInstance3D = finisher._blood_pool
	check(pool != null and pool.get_active_material(0).albedo_texture.resource_path == "res://assets/characters/blood.png", "the floor pool uses the requested blood.png")
	check(pool.global_position.y < table.satan_motion_root.global_position.y and pool.global_position.y > finisher._floor_height(pool.global_position), "blood stays above the floor and underneath Satan")
	check(pool.global_basis.z.normalized().dot(Vector3.UP) > 0.999, "the blood pool lies flat with Satan")
	var initial_pool_size := pool.scale.x
	var initial_fists_y: float = finisher._fists_mount.offset_top
	await _settle(0.6)
	check(pool.scale.x > initial_pool_size and finisher.punches == 0, "blood grows slowly without requiring a punch")
	check(absf(finisher._fists_mount.offset_top - initial_fists_y) > 1.0 and absf(finisher._fists_mount.offset_top) <= finisher.fists_bob_amplitude + 0.1, "idle fists float gently up and down within their small movement range")
	check(finisher.fists.frame == 0, "floating preserves the authored idle frame")
	await _capture("blood-growing-idle")
	await _capture_flat_side()
	await _check_panic_phase(1)
	var pool_target_before: float = finisher._blood_target_size
	var camera_rest := table.table_camera.global_transform
	var blur_base := float((main.dirty_lens.material as ShaderMaterial).get_shader_parameter("blur_strength"))
	_send_key(KEY_SPACE, true)
	check(finisher.punches == 1 and finisher.fists.frame == 1, "first real Space press selects the left punch")
	var camera_pull := table.table_camera.global_position - camera_rest.origin
	check(camera_pull.length() > 0.05 and camera_pull.length() < 0.18 and camera_pull.normalized().dot(-camera_rest.basis.z.normalized()) > 0.999, "each hit immediately pulls the camera a short distance toward Satan")
	check(finisher._blood_bursts_spawned == 1 and finisher._blood_target_size > pool_target_before, "each real punch creates blood and enlarges the pool")
	var border_first: float = main.blood_overlay.strength
	check(border_first > 0.0 and main.blood_overlay.blood_rect.visible, "the first hit starts a light blood border")
	check(main.blood_overlay.blood_splashes.splashes_spawned == 1 and main.blood_overlay.blood_splashes.active_drops == 6, "the real punch also sprays six droplets onto the screen")
	var first_burst: Node3D = finisher._blood_bursts.back()
	var face_emitter := first_burst.get_node("Particles").process_material as ParticleProcessMaterial
	check(face_emitter.emission_shape == ParticleProcessMaterial.EMISSION_SHAPE_BOX and face_emitter.emission_box_extents == Vector3(0.23, 0.015, 0.28), "ending blood emits across the face instead of a single point")
	var shared_burst := (load("res://scenes/BloodBurst3D.tscn") as PackedScene).instantiate()
	check(shared_burst.get_node("Particles").process_material.emission_shape == ParticleProcessMaterial.EMISSION_SHAPE_POINT, "ordinary blood bursts retain their original point emitter")
	shared_burst.free()
	check(first_burst.scene_file_path == "res://scenes/BloodBurst3D.tscn" and first_burst.get_node("Particles").emitting, "the existing BloodBurst effect emits from the hit")
	check(first_burst.global_position.distance_to(table.satan_motion_root.global_position + Vector3(0, 0.12, -0.55)) < 0.01, "blood bursts originate at Satan's face")
	await _settle(0.04)
	var blur_peak := float((main.dirty_lens.material as ShaderMaterial).get_shader_parameter("blur_strength"))
	check(blur_peak > blur_base and blur_peak <= blur_base + 0.13, "each punch briefly increases blur by only a minimal amount")
	await _capture("left-punch")
	_send_key(KEY_SPACE, true, true)
	_send_key(KEY_SPACE, true)
	check(finisher.punches == 1, "holding Space and repeated keydown events cannot add punches")
	check(finisher._blood_bursts_spawned == 1, "held keys cannot create additional blood bursts")
	check(main.blood_overlay.blood_splashes.splashes_spawned == 1, "held keys cannot add screen splashes")
	check(is_equal_approx(main.blood_overlay.strength, border_first), "held keys cannot strengthen the blood border")
	_send_key(KEY_SPACE, false)
	await _settle(1.35)
	check(finisher.fists.frame == 0, "inactivity returns the fists to frame one")
	check(not is_instance_valid(first_burst), "a later punch can follow a completely expired blood burst")
	check(table.table_camera.global_transform.is_equal_approx(camera_rest), "the camera quickly returns to its exact resting pose after a hit")
	check(is_equal_approx(float((main.dirty_lens.material as ShaderMaterial).get_shader_parameter("blur_strength")), blur_base), "the short blur pulse restores the precise previous value")
	check(is_equal_approx(main.blood_overlay.strength, border_first), "the cumulative border stays visible between hits without fading")
	_send_key(KEY_SPACE, true)
	check(finisher.punches == 2 and finisher.fists.frame == 2, "the next distinct Space press selects the right punch")
	check(main.blood_overlay.strength > border_first, "each additional punch strengthens the border")
	await _capture("right-punch")
	await _settle(0.08)
	await _capture("blood-burst-visible")
	_send_key(KEY_SPACE, false)
	_send_key(KEY_J, true)
	_send_key(KEY_J, false)
	check(not main.journal.is_active() and not table._exit_skip_requested, "finisher input cannot open the journal or skip")
	for index in range(2, finisher.punches_required - 2):
		_send_key(KEY_SPACE, true)
		check(finisher.fists.frame == (1 if index % 2 == 0 else 2), "rapid presses alternate the correct hand")
		_send_key(KEY_SPACE, false)
		if finisher.punches in [9, 19]:
			check(finisher.panic_phase == (1 if finisher.punches == 9 else 2), "the current Panic phase lasts until the tenth hit")
		if finisher.punches in [10, 20]:
			await _check_panic_phase(2 if finisher.punches == 10 else 3)
	check(finisher.punches == 28 and finisher.stage == finisher.Stage.PLEA and table.dealer_satan.texture == table.SATAN_PANIC_3_TEXTURE, "the twenty-eighth hit interrupts Panic 3 while Satan is alive")
	check(finisher._blood_bursts_spawned == finisher.punches, "rapid alternating punches each create exactly one burst")
	check(main.blood_overlay.blood_splashes.splashes_spawned == finisher.punches and main.blood_overlay.blood_splashes.active_drops <= 48, "rapid punches each add one screen splash within a fixed budget")
	check(is_equal_approx(finisher._punch_blur_base, blur_base), "rapid hits preserve the original blur baseline without accumulating strength")
	check(table.table_camera.global_position.distance_to(camera_rest.origin) < 0.18, "rapid punches cannot accumulate camera movement")
	check(await _wait_until(func(): return is_instance_valid(finisher.story_dialogue) and finisher.story_dialogue.is_dialog_open()), "the existing NPC panel opens for the plea")
	check(finisher.story_dialogue._message == "Du hast gewonnen." and finisher.story_dialogue._title_label.text == "Satan", "Satan delivers the first requested line")
	await _finish_line()
	await _capture("plea-first-line")
	_tap_space()
	check(finisher.story_dialogue._message == "Lass mich leben und ich lasse dich gehen.", "Satan then delivers the second requested line")
	await _finish_line()
	await _settle(0.3)
	check(finisher.story_dialogue._choices.visible and finisher.story_dialogue.choice_buttons.size() == 2, "both choices appear inside the dialogue panel after the final line")
	check(finisher.story_dialogue.choice_buttons[0].text == "Weitermachen" and finisher.story_dialogue.choice_buttons[1].text == "Gnade zeigen", "the choices have the requested labels")
	for ignored in range(5): _tap_space()
	_send_key(KEY_ESCAPE, true)
	_send_key(KEY_ESCAPE, false)
	await _settle()
	check(finisher.punches == 28 and finisher.story_dialogue.selected_choice == -1, "rapid Space and Escape cannot bypass or accept the mercy choice")
	check(not finisher.fists.is_visible_in_tree() and table.table_camera.global_transform.is_equal_approx(camera_rest), "the player stops punching and the camera settles for the plea")
	await _capture("mercy-choice")
	await _click_control(finisher.story_dialogue.choice_buttons[0])
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.FISTS), "continue dismisses the dialogue and restores punching")
	_tap_space()
	check(finisher.punches == 29 and finisher.fists.frame == 1 and not is_instance_valid(finisher.story_dialogue), "continuing keeps the count and hand alternation with no repeated plea")
	check(table.dealer_satan.texture == table.SATAN_PANIC_3_TEXTURE, "the twenty-ninth hit still shows Panic 3")
	_send_key(KEY_SPACE, true)
	_send_key(KEY_SPACE, false)
	check(await _wait_until(func(): return table.dealer_satan.texture == table.SATAN_KILL_TEXTURE), "the final punch starts the authored Kill sheet")
	check(not table.dealer_satan.loop, "the Kill animation plays once")
	check(finisher.punches == 30 and table.dealer_satan.hframes == 2 and table.dealer_satan.frame == 0, "hit thirty starts the new two-frame Kill animation at frame zero")
	check(table.dealer_satan.transform.is_equal_approx(finisher._saved_satan_sprite_pose), "Kill completely stops the Panic trembling")
	check(table.table_camera.global_transform.is_equal_approx(camera_rest), "the final punch returns the camera before the Kill animation")
	check(finisher._blood_bursts_spawned == finisher.punches_required and pool.scale.x > initial_pool_size, "the final punch also emits blood and the pool has visibly grown")
	var particles_total := 0
	for burst in finisher._blood_bursts:
		if is_instance_valid(burst):
			particles_total += (burst.get_node("Particles") as GPUParticles3D).amount
	check(particles_total <= finisher.punches_required * 250, "the thirty-hit finisher retains its per-hit blood particle budget")
	await _settle(0.12)
	check(table.dealer_satan.frame == 1, "the second Kill frame is shown before the camera stands up")
	await _capture("kill")
	NetworkManager.test_persona_name = "Test Steam Name"
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.ROLE_REVERSAL), "after the Kill animation the camera stands up on Satan's side")
	check(not finisher.fists.is_visible_in_tree(), "the hands leave the screen for the role reversal")
	await _capture("role-reversal")
	await _settle(1.35)
	var standing_pose := table.table_camera.global_transform
	check(finisher.stage == finisher.Stage.ROLE_REVERSAL and not is_instance_valid(finisher.new_player), "the newly upright camera waits at an empty seat before newPlayer appears")
	await _settle(0.3)
	check(table.table_camera.global_transform.is_equal_approx(standing_pose) and not is_instance_valid(finisher.new_player), "the short pause holds the camera still with no new player")
	await _capture("empty-seat-pause")
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.NEW_PLAYER), "a new player rises after the camera reaches the opposite seat")
	var new_player: Sprite3D = finisher.new_player
	check(new_player.name == "newPlayer" and new_player.texture.resource_path == "res://assets/characters/player/faces/1.png", "newPlayer uses only face 1 from player/faces")
	check(new_player.get_child_count() == 0 and new_player.material_override.emission == Color.WHITE, "the new player has white eyes and no hat or extra costume")
	check(new_player.material_override.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY, "only the white eye pixels emit light while the silhouette remains black")
	var rise_start := new_player.global_position
	var opposite_camera := table.to_local(table.table_camera.global_position)
	check(opposite_camera.z < -4.0 and table.table_camera.global_basis.y.dot(Vector3.UP) > 0.9, "the upright camera occupies the opposite side of the table")
	await _settle(0.4)
	check(new_player.global_position.y > rise_start.y, "the new player visibly rises from underneath the table")
	await _capture("new-player-rising")
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.INTRO), "the role-reversed intro starts once the new player is seated")
	check(table.to_local(new_player.global_position).z > 2.0, "the new player sits across the table from the new viewpoint")
	check(finisher.story_dialogue._title_label.text == "Test Steam Name", "the returning intro names the player using their Steam persona")
	check(finisher.story_dialogue.voice_origin == table.table_camera, "the intro is spoken from the player's new seat")
	var intro: Array[String] = preload("res://scripts/main/SatanGreeting.gd").localized_sentences()
	for index in range(intro.size()):
		check(finisher.story_dialogue._message == intro[index], "the ending reuses original intro line %d" % (index + 1))
		await _finish_line()
		await _settle(0.3)
		if index == 0 or index == intro.size() - 1: await _capture("intro-line-%d" % index)
		_tap_space()
	check(await _wait_until(func(): return finisher.is_ending()), "the full role-reversed intro ends on the ending screen")
	check(table.dealer_satan.frame == table.dealer_satan.hframes - 1, "all Kill frames finish before the ending")
	check(bool(CollectionManager.collection.metadata.get("satan_finished", false)), "completion is stored in this save slot")
	check(CollectionManager.collection.metadata.get("story_ending") == "kill", "the kill ending is stored separately from mercy")
	check(not finisher.fists.is_visible_in_tree() and not finisher.gun.visible and not table.end_buttons.visible, "the ending hides weapons and normal match controls")
	await _capture("ending")
	CollectionManager.reload_profile()
	check(bool(CollectionManager.collection.metadata.get("satan_finished", false)), "the completed story flag survives reload")
	await _settle(1.3)
	check(finisher._blood_bursts.all(func(burst): return not is_instance_valid(burst)), "blood bursts free themselves after playback")
	# Cleanup during another finisher must retire all animation/input state.
	table._show_main_menu()
	await _settle()
	check(not finisher.is_busy() and not table.satan_motion_root.top_level and table.dealer_satan.billboard != BaseMaterial3D.BILLBOARD_DISABLED, "reset restores Satan's normal hierarchy and billboard")
	check(finisher._blood_pool == null and finisher._blood_root.get_child_count() == 0 and is_zero_approx(finisher._fists_bob_time), "reset removes the pool, particles and floating motion")
	check(is_zero_approx(main.blood_overlay.strength) and not main.blood_overlay.active, "reset clears the cumulative blood border")
	check(main.blood_overlay.blood_splashes.active_drops == 0 and not main.blood_overlay.blood_splashes.visible, "reset also removes every falling screen droplet")
	check(is_zero_approx(finisher._camera_punch_left), "reset also cancels the punch camera impulse")
	check(finisher.panic_phase == 0 and is_zero_approx(finisher._panic_tremble_time) and table.dealer_satan.transform.is_equal_approx(finisher._saved_satan_sprite_pose), "reset clears Panic phase and restores the sprite's original pose")
	check(not is_instance_valid(finisher.story_dialogue) and not is_instance_valid(finisher.new_player), "reset removes the ending dialogue and new player")
	# Mercy must finish without a Kill animation or a role reversal.
	CollectionManager.collection.metadata.erase("satan_finished")
	NetworkManager.test_persona_name = ""
	await _begin_win(true)
	await _click_control(finisher._shotgun_button)
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.FISTS), "a fresh victory can reach the mercy branch")
	for ignored in range(28): _tap_space()
	check(await _wait_until(func(): return is_instance_valid(finisher.story_dialogue) and finisher.story_dialogue.is_dialog_open()), "the plea is offered again on a later victory")
	await _finish_line()
	_tap_space()
	await _finish_line()
	await _settle(0.3)
	await _click_control(finisher.story_dialogue.choice_buttons[1])
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.MERCY), "mercy starts the white fade")
	_tap_space()
	await _settle(0.45)
	check(finisher._ending_panel.color == Color.WHITE and finisher._ending_panel.modulate.a > 0.0 and finisher._ending_panel.modulate.a < 1.0, "mercy fades gradually to white")
	await _capture("mercy-fading")
	check(await _wait_until(func(): return finisher.is_ending()), "mercy reaches its white ending")
	check(finisher.punches == 28 and table.dealer_satan.texture == table.SATAN_PANIC_3_TEXTURE and not is_instance_valid(finisher.new_player), "mercy stops all hits in Panic 3 and never kills Satan or summons the new player")
	check(table.dealer_satan.transform.is_equal_approx(finisher._saved_satan_sprite_pose), "mercy also stops the sprite trembling")
	check(finisher._ending_panel.color == Color.WHITE and is_equal_approx(finisher._ending_panel.modulate.a, 1.0), "the mercy ending is fully white")
	check(CollectionManager.collection.metadata.get("story_ending") == "mercy" and not bool(CollectionManager.collection.metadata.get("satan_finished", false)), "mercy is saved without recording Satan as killed")
	CollectionManager.reload_profile()
	check(CollectionManager.collection.metadata.get("story_ending") == "mercy", "the mercy ending survives profile reload")
	await _capture("mercy-ending")
	table._show_main_menu()
	await _settle()
	# The non-Steam fallback and interruption of the final conversation use
	# the same real match/choice/kill path, without invoking private cutscenes.
	await _begin_win(true)
	await _click_control(finisher._shotgun_button)
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.FISTS), "the non-Steam fixture reaches the real finisher")
	for ignored in range(28): _tap_space()
	check(await _wait_until(func(): return is_instance_valid(finisher.story_dialogue) and finisher.story_dialogue.is_dialog_open()), "the fallback fixture reaches the mercy decision")
	await _finish_line()
	_tap_space()
	await _finish_line()
	await _settle(0.3)
	await _click_control(finisher.story_dialogue.choice_buttons[0])
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.FISTS), "continue remains available after a previous mercy ending")
	_tap_space()
	_tap_space()
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.INTRO, 9000), "the role-reversed intro also works without a Steam persona")
	check(finisher.story_dialogue._title_label.text == "Du", "without a Steam name the speaker is Du")
	await _finish_line()
	await _settle(0.3)
	await _capture("intro-without-steam")
	finisher.story_dialogue.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(finisher.story_dialogue.is_dialog_open(), "losing focus cannot silently skip the final conversation")
	table._show_main_menu()
	await _settle(0.5)
	check(not finisher.is_busy() and not is_instance_valid(finisher.story_dialogue) and not is_instance_valid(finisher.new_player), "reset during the intro removes its actor, panel and voice")
	check(not table._loss_exit_running and not main._loss_cinematic_active, "interrupting the final conversation releases the cinematic locks")
	await _begin_win(true)
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.CHOICE), "a later win offers a fresh weapon choice")
	await _click_control(finisher._shotgun_button)
	check(await _wait_until(func(): return finisher.stage == finisher.Stage.FALLING), "cancellation fixture reaches the actual fall")
	table._show_main_menu()
	await _settle(1.0)
	check(not finisher.is_busy() and not table._loss_exit_running and not main._loss_cinematic_active, "reset during the fall retires the cinematic and releases the input locks")
	check(not finisher.gun.visible and not finisher.fists.is_visible_in_tree() and not table.satan_motion_root.top_level, "a cancelled flight cannot reappear as fists or an ending")
	table._online_mode = true
	table._last_match_outcome = GameTable.MatchOutcome.WIN
	check(not finisher.can_offer(), "online victories never offer the story finisher")
	table._online_mode = false
	table._local_mode = "training"
	check(not finisher.can_offer(), "training never offers the story finisher")
	table._local_mode = "story"
	table._last_match_outcome = GameTable.MatchOutcome.LOSS
	check(not finisher.can_offer(), "a loss never offers a weapon choice")
	await _check_credits_routes()
	var report := FileAccess.open("res://test-user/finisher/review_report.json", FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks": checks, "failures": failures, "captures": captures, "audio": AudioServer.get_driver_name()}, "\t"))
	print("SHOTGUN_FINISHER_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _check_approach_camera() -> void:
	var actor := table.dealer_satan
	var camera := table.table_camera
	var frame_size := Vector2(actor.texture.get_width() / actor.hframes, actor.texture.get_height() / actor.vframes) * actor.pixel_size
	var deadline := Time.get_ticks_msec() + 5000
	var samples := 0
	var exposed := 0
	var next_capture := Time.get_ticks_msec()
	while finisher.stage == finisher.Stage.CIRCLING and Time.get_ticks_msec() < deadline:
		for index in range(17):
			var local_edge := Vector3(lerpf(-frame_size.x * 0.5, frame_size.x * 0.5, float(index) / 16.0), -frame_size.y * 0.5, 0.0)
			if camera.is_position_in_frustum(actor.to_global(local_edge)):
				exposed += 1
			samples += 1
		if Time.get_ticks_msec() >= next_capture:
			await _capture("approach-%03d" % samples)
			next_capture = Time.get_ticks_msec() + 100
		await get_tree().process_frame
	check(finisher.stage == finisher.Stage.FISTS, "the camera arrives over Satan and raises the authored fists")
	check(samples > 100 and exposed == 0, "the whole portrait bottom edge stays outside the camera frustum during the jump and downward reveal (%d/%d exposed)" % [exposed, samples])
	check(camera.is_position_in_frustum(finisher._floor_pose.origin + Vector3(0, 0.02, -0.55)), "the final close-up still frames Satan's face")


func _check_panic_phase(expected: int) -> void:
	var sheets := [table.SATAN_PANIC_TEXTURE, table.SATAN_PANIC_2_TEXTURE, table.SATAN_PANIC_3_TEXTURE]
	var actor := table.dealer_satan
	check(finisher.panic_phase == expected and actor.texture == sheets[expected - 1], "the real hit count selects Panic %d" % expected)
	check(actor.hframes == 2 and actor.loop and actor.is_processing(), "Panic %d loops both authored frames" % expected)
	check(actor.material_override.emission_enabled and actor.material_override.emission_texture.get_size() == actor.texture.get_size(), "Panic %d has its matching emission map" % expected)
	await _settle(0.22)
	var largest := 0.0
	for sample_index in range(12):
		await _settle(0.015)
		var offset: Vector3 = actor.position - finisher._saved_satan_sprite_pose.origin
		largest = maxf(largest, maxf(absf(offset.x), absf(offset.y)))
		check(is_zero_approx(offset.z), "Panic trembling stays in the sprite plane")
	var amplitude: float = finisher.PANIC_TREMBLE_AMPLITUDES[expected - 1]
	check(largest > amplitude * 0.45 and largest <= amplitude * 1.01, "Panic %d visibly trembles within its own amplitude" % expected)
	if not panic_shake_peaks.is_empty():
		check(largest > panic_shake_peaks.back() * 1.3, "each later Panic phase trembles more strongly")
	panic_shake_peaks.append(largest)
	if expected == 2:
		var paused_pose := actor.transform
		get_tree().paused = true
		await get_tree().create_timer(0.1, true).timeout
		check(actor.transform.is_equal_approx(paused_pose), "offline pause freezes Panic trembling")
		get_tree().paused = false
	await _capture("panic-%d" % expected)


func _configure_timings() -> void:
	table.loss_player_view_return_duration = 0.08
	table.loss_camera_approach_duration = 0.12
	table.win_gun_raise_duration = 0.30
	table.pistol_aim_pause = 0.25
	finisher.fall_duration = 0.55
	finisher.camera_run_duration = 0.9


func _begin_win(owned: bool) -> void:
	table._show_main_menu()
	await _settle(0.12)
	table._online_mode = false
	table._local_mode = "story"
	table._story_level = 1
	table._table_state = GameTable.TableState.PLAYING
	table._game_over = false
	table._match_reward_granted = false
	table._last_match_outcome = GameTable.MatchOutcome.NONE
	table._player_deck.append(CardDatabase.get_combat_cards()[0].duplicate(true))
	check(table._check_game_over(), "the real story result settles before weapon selection")
	check(owned == CollectionManager.get_vault_ritual_state().shotgun_collected, "the fixture uses actual saved ownership")
	await get_tree().process_frame


func _click_control(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	viewport.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		viewport.push_input(event, true)
	await get_tree().process_frame


func _capture_flat_side() -> void:
	if DisplayServer.get_name() == "headless": return
	finisher.set_process(false)
	var camera := table.table_camera
	var saved := camera.global_transform
	var target := table.satan_motion_root.global_position
	camera.global_position = target + Vector3(1.9, 0.20, 0.5)
	camera.look_at(target)
	finisher._fists_mount.hide()
	await _capture("flat-side")
	camera.global_transform = saved
	finisher._fists_mount.show()
	finisher.set_process(true)


func _send_key(code: Key, pressed: bool, echo_event: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo_event
	viewport.push_input(event, true)


func _tap_space() -> void:
	_send_key(KEY_SPACE, true)
	_send_key(KEY_SPACE, false)


func _finish_line() -> void:
	if finisher.story_dialogue._is_typing():
		_tap_space()
	await get_tree().process_frame


func _check_credits_routes() -> void:
	for kind in ["kill", "mercy"]:
		# Preserve this runner while allowing the actual SceneTree change to
		# dispose Main, its cameras, blood border and all ending actors.
		viewport.remove_child(main)
		get_tree().root.add_child(main)
		get_tree().current_scene = main
		table._loss_exit_running = true
		table.loss_exit_started.emit(0.01)
		finisher.ending_hold_duration = 0.15
		finisher.ending_fade_duration = 0.15
		finisher._show_ending(kind)
		check(not finisher._credits_button.visible and not finisher._ending_body.visible, "both endings omit the defeated line and extra button")
		var target := "res://scenes/ending/NightHighway.tscn" if kind == "mercy" else "res://scenes/ui/credits.tscn"
		check(await _wait_until(func(): return get_tree().current_scene != null and get_tree().current_scene.scene_file_path == target), kind + " ending opens its destination")
		check(CollectionManager.collection.metadata.get("story_ending") == kind, "the ending branch is saved before opening credits")
		var credits := get_tree().current_scene
		if kind == "kill":
			check(credits.get_node("EndingSong").playing, "the existing credits begin their ending music")
		get_tree().current_scene = null
		credits.queue_free()
		await _settle()
		if kind == "kill":
			main = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate() as MainScene
			main.greeting_enabled = false
			viewport.add_child(main)
			table = main.get_node("ScenePivot/GameTable") as GameTable
			finisher = main.shotgun_encounter
			await _settle()


func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var path := "res://test-user/finisher/%s.png" % label
	viewport.get_texture().get_image().save_png(path)
	captures.append(path)
