extends Node

var failures := 0


func _ready() -> void:
	if not CollectionManager.SAVE_PATH.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	PlaytimeManager.set_process(false)
	var before := preload("res://scripts/autoload/PlayerProfile.gd").snapshot()
	var credits = load("res://scenes/ui/credits.tscn").instantiate()
	credits.contributors = "Mitwirkende"
	add_child(credits)
	await get_tree().process_frame
	await get_tree().process_frame
	check(credits.music.playing and credits.music.bus == &"Music", "ending song starts on the settings-controlled music bus")
	check(not credits.music.stream.loop, "ending song plays once")
	check(credits.menu_button.has_focus(), "menu button supports keyboard/controller")
	check(preload("res://scripts/autoload/PlayerProfile.gd").snapshot() == before, "credits leave profile data unchanged")
	var csv := FileAccess.open("res://localization/menus.csv", FileAccess.READ)
	var header := csv.get_csv_line()
	var rows := {}
	while not csv.eof_reached():
		var row := csv.get_csv_line()
		if row.size() == header.size():
			rows[row[0]] = row
	var elapsed_before: float = credits._elapsed
	for locale in Localization.SUPPORTED_LOCALES:
		Localization.set_locale(locale)
		var translated := true
		for child in credits.roll.get_children():
			if child is Label:
				var source := str(child.get_meta("credits_source"))
				if source in ["DARKEST CARDS", "Godot Engine"]:
					continue
				if not rows.has(source):
					translated = false
					continue
				var expected: String = rows[source][header.find(locale)]
				translated = translated and not expected.is_empty() and child.text == expected + str(child.get_meta("credits_suffix", ""))
		check(translated and credits.menu_button.text == rows["Hauptmenü"][header.find(locale)], "all credits text localized in " + locale)
	check(is_equal_approx(credits._elapsed, elapsed_before) and credits.music.playing, "locale changes preserve scrolling and music")
	var initial_y: float = credits.roll.position.y
	credits._process(2.0)
	check(credits.roll.position.y < initial_y, "roll advances upward")
	credits._process(credits._duration)
	check(absf(credits.roll.position.y + (credits._end_label.position.y + credits._end_label.size.y * 0.5) * credits.roll.scale.y - credits.window.size.y * 0.5) < 1.0, "final thanks remain centered after song")
	credits._elapsed = credits._duration * 0.45
	credits._process(0.0)
	var sticker_count := 0
	var animated_count := 0
	var prop_count := 0
	var spinning_count := 0
	var used_images := {}
	var used_models := {}
	for row in credits.roll.get_children():
		if not row is Control or row is Label:
			continue
		for decoration in row.get_children():
			if decoration.has_meta("credits_card"):
				sticker_count += 1
				var card: Dictionary = CardDatabase.cards_by_id[str(decoration.get_meta("credits_card"))]
				check(not used_images.has(card.image), "image appears only once: " + str(card.id))
				used_images[card.image] = true
				if decoration.frame_count > 1:
					animated_count += 1
					check(decoration.texture is AtlasTexture and decoration.texture.region.size.x < decoration.texture.atlas.get_width(), "animated card displays one cropped frame: " + str(card.id))
					decoration._elapsed = 0.0
					decoration._process(1.1 / decoration.frame_fps)
					check(decoration.current_frame == 1, "card artwork advances at its configured speed")
					decoration._process(float(decoration.frame_count) / decoration.frame_fps)
					check(decoration.current_frame == 1, "card artwork loops correctly")
			elif decoration.get_script() == preload("res://scripts/ui/CreditsProp.gd"):
				prop_count += 1
				var model_path: String = decoration.model_scene.resource_path
				check(not used_models.has(model_path), "3D model appears only once: " + model_path.get_file())
				used_models[model_path] = true
				check(decoration.render_view.size == Vector2i(128, 128) and decoration.render_view.own_world_3d and decoration.render_view.transparent_bg, "3D prop uses a small isolated transparent viewport")
				var previous: Basis = decoration.pivot.basis
				decoration._process(0.5)
				if not decoration.pivot.basis.is_equal_approx(previous):
					spinning_count += 1
	check(sticker_count == 16 and animated_count == 6 and prop_count == 5 and spinning_count > 0, "unique static/animated artwork and spinning 3D props accompany the scrolling text")
	if "--capture" in OS.get_cmdline_user_args():
		for progress in [0.12, 0.45, 0.8]:
			credits._elapsed = credits._duration * progress
			credits._process(0.0)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://test-user/credits-%d.png" % int(progress * 100))
	# A press must reach the actual main-menu scene, without a second press racing it.
	remove_child(credits)
	get_tree().root.add_child(credits)
	get_tree().current_scene = credits
	credits.menu_button.pressed.emit()
	credits.return_to_menu()
	await get_tree().create_timer(0.6).timeout
	check(get_tree().current_scene != null and get_tree().current_scene.scene_file_path == "res://scenes/main/MainMenu.tscn", "button returns to the main menu")
	get_tree().current_scene.queue_free()
	credits = null
	await get_tree().process_frame
	await get_tree().process_frame
	print("CREDITS_TESTS: PASS" if failures == 0 else "CREDITS_TESTS: FAIL")
	get_tree().quit(0 if failures == 0 else 1)


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
	print(("PASS " if condition else "FAIL ") + description)
