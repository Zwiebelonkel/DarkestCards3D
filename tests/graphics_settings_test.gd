extends Node

var checks := 0
var failures := 0
var stage: Node3D
var environment: Environment
var material: StandardMaterial3D
var original_texture: ImageTexture
var sun: DirectionalLight3D
var camera: Camera3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func check(condition: bool, description: String) -> void:
	checks += 1
	print(("PASS: " if condition else "FAIL: ") + description)
	if not condition:
		failures += 1


func settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _run() -> void:
	if not SettingsManager.CONFIG_PATH.begins_with("res://test-user/"):
		push_error("Run graphics tests in an isolated fixture to protect player settings.")
		get_tree().quit(1)
		return
	SettingsManager.set_fullscreen(false)
	_test_legacy_settings()
	_build_stage()
	await settle()
	await _test_rendering()
	await _test_pause_menu()
	stage.queue_free()
	await settle()
	print("GRAPHICS_SETTINGS_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _test_legacy_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("settings", "fullscreen", false)
	config.set_value("settings", "scale_3d", 1.25)
	config.set_value("settings", "master_volume", 0.42)
	config.save(SettingsManager.CONFIG_PATH)
	SettingsManager.load_settings()
	SettingsManager.apply_settings()
	check(SettingsManager.graphics_options == SettingsManager.GRAPHICS_DEFAULTS, "Old profiles keep the original rendering defaults")
	check(is_equal_approx(SettingsManager.scale_3d, 1.25) and is_equal_approx(SettingsManager.master_volume, 0.42), "Migration preserves existing render scale and audio preferences")
	SettingsManager.set_graphics_preset(2)
	check(SettingsManager.get_graphics_preset() == 2 and is_equal_approx(SettingsManager.scale_3d, 1.0), "Standard preset matches the original 100 percent rendering")
	check(get_tree().root.msaa_3d == Viewport.MSAA_DISABLED and get_tree().root.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED, "Standard retains the original disabled antialiasing")
	check(get_tree().root.positional_shadow_atlas_size == int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_size")), "Standard retains the project's original shadow atlas size")
	config.load(SettingsManager.CONFIG_PATH)
	config.set_value("settings", "texture_resolution", 999)
	config.set_value("settings", "shadow_quality", -5)
	config.set_value("settings", "anti_aliasing", "invalid")
	config.set_value("settings", "glow", "invalid")
	config.save(SettingsManager.CONFIG_PATH)
	SettingsManager.load_settings()
	check(SettingsManager.graphics_options["texture_resolution"] == 3 and SettingsManager.graphics_options["shadow_quality"] == 0 and SettingsManager.graphics_options["anti_aliasing"] == 0 and SettingsManager.graphics_options["glow"], "Invalid saved graphics values are clamped or restored to defaults")
	SettingsManager.set_graphics_preset(2)


func _build_stage() -> void:
	stage = Node3D.new()
	add_child(stage)
	environment = Environment.new()
	environment.glow_enabled = true
	environment.glow_intensity = 2.4
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.02
	environment.fog_enabled = true
	environment.fog_density = 0.005
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)
	camera = Camera3D.new()
	camera.position = Vector3(0, 1.0, 4)
	stage.add_child(camera)
	camera.look_at(Vector3.ZERO)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	stage.add_child(sun)
	var image := Image.create(1024, 512, true, Image.FORMAT_RGBA8)
	image.fill(Color(0.8, 0.16, 0.11))
	image.generate_mipmaps()
	original_texture = ImageTexture.create_from_image(image)
	material = StandardMaterial3D.new()
	material.albedo_texture = original_texture
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.material_override = material
	stage.add_child(mesh)


func _test_rendering() -> void:
	check(environment.glow_enabled and environment.volumetric_fog_enabled and not environment.ssao_enabled, "Standard preserves the scene's authored effect switches")
	check(is_equal_approx(environment.glow_intensity, 2.4) and is_equal_approx(environment.volumetric_fog_density, 0.02), "Standard preserves authored effect intensities")
	await capture("standard")
	SettingsManager.set_graphics_preset(0)
	await settle()
	check(is_equal_approx(get_tree().root.scaling_3d_scale, 0.65), "Performance really lowers the 3D render resolution")
	check(get_tree().root.positional_shadow_atlas_size == 0 and not sun.shadow_enabled, "Performance disables both local-light and directional shadows")
	check(not environment.glow_enabled and not environment.volumetric_fog_enabled and not environment.ssao_enabled, "Performance disables bloom, volumetric fog and SSAO")
	check(environment.fog_enabled and is_equal_approx(environment.fog_density, 0.005), "Ordinary atmosphere fog is preserved")
	check(material.albedo_texture.get_size() == Vector2(512, 256), "Texture setting creates a real smaller 3D texture with preserved aspect ratio")
	check(original_texture.get_size() == Vector2(1024, 512), "Texture setting preserves original assets for lossless restoration")
	check(material.albedo_texture.get_image().has_mipmaps(), "Downscaled textures retain mipmaps")
	await capture("performance")
	var late_viewport := SubViewport.new()
	late_viewport.size = Vector2i(100, 100)
	late_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(late_viewport)
	var late_world := WorldEnvironment.new()
	var late_environment := Environment.new()
	late_environment.glow_enabled = true
	late_environment.volumetric_fog_enabled = true
	late_world.environment = late_environment
	late_viewport.add_child(late_world)
	var late_material := StandardMaterial3D.new()
	late_material.albedo_texture = original_texture
	var late_mesh := MeshInstance3D.new()
	late_mesh.mesh = BoxMesh.new()
	late_mesh.material_override = late_material
	stage.add_child(late_mesh)
	await settle()
	check(late_viewport.positional_shadow_atlas_size == 0 and not late_environment.glow_enabled and not late_environment.volumetric_fog_enabled, "New viewports and rooms inherit the active performance options")
	check(late_material.albedo_texture == material.albedo_texture, "New props reuse the same cached downsized texture")
	var swapped_environment := Environment.new()
	swapped_environment.glow_enabled = true
	camera.environment = swapped_environment
	await get_tree().create_timer(0.6, true).timeout
	check(not swapped_environment.glow_enabled, "Camera environment changes also inherit the active graphics options")
	SettingsManager.set_graphics_preset(2)
	check(material.albedo_texture == original_texture and late_material.albedo_texture == original_texture, "Standard restores original texture resources without rescaling degraded copies")
	check(environment.glow_enabled and environment.volumetric_fog_enabled and sun.shadow_enabled, "Standard restores authored effects and shadows")
	check(late_viewport.msaa_3d == Viewport.MSAA_2X, "Standard restores the original antialiasing of specialized subviewports")
	for index in range(6):
		SettingsManager.set_graphics_option("anti_aliasing", index)
		check(get_tree().root.msaa_3d == maxi(index - 2, 0) and get_tree().root.screen_space_aa == (1 if index == 2 else 0), "Antialiasing mode %d updates the actual viewport" % index)
	SettingsManager.set_graphics_preset(1)
	check(SettingsManager.get_graphics_preset() == 1 and get_tree().root.positional_shadow_atlas_size > 0 and not environment.volumetric_fog_enabled, "Balanced reduces resolution and shadow quality while preserving light effects")
	SettingsManager.set_graphics_option("ambient_occlusion", true)
	check(environment.ssao_enabled and SettingsManager.get_graphics_preset() == 3, "Manual changes enable SSAO and switch the preset display to Custom")
	SettingsManager.set_vsync_enabled(false)
	var persisted := SettingsManager.graphics_options.duplicate()
	SettingsManager.graphics_options = SettingsManager.GRAPHICS_DEFAULTS.duplicate()
	SettingsManager.load_settings()
	SettingsManager.apply_settings()
	check(SettingsManager.graphics_options == persisted and not SettingsManager.vsync_enabled and is_equal_approx(SettingsManager.scale_3d, 0.85), "Graphics options, VSync and render scale survive a save/reload")
	check(is_equal_approx(SettingsManager.master_volume, 0.42) and SettingsManager.frame_limit == 60, "Graphics presets preserve audio and frame-limit preferences")
	late_viewport.queue_free()
	SettingsManager.set_graphics_preset(2)
	await settle()


func _test_pause_menu() -> void:
	var menu_viewport := SubViewport.new()
	menu_viewport.size = Vector2i(1280, 720)
	menu_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(menu_viewport)
	var pause := preload("res://scenes/ui/PauseMenu.tscn").instantiate() as PauseMenu
	menu_viewport.add_child(pause)
	pause.open()
	pause.settings_button.pressed.emit()
	await settle()
	var menu := pause.settings_menu
	check(not SettingsManager.show_fps and not SettingsManager.get_node("FpsOverlay").visible, "FPS overlay is disabled by default")
	menu.fps_check_box.button_pressed = true
	await settle()
	var overlay := SettingsManager.get_node("FpsOverlay") as CanvasLayer
	check(SettingsManager.show_fps and overlay.visible and str(overlay.get_node("Control/Label").text).ends_with(" FPS"), "FPS HUD toggle shows a live counter while paused")
	await capture("fps-hud")
	SettingsManager.load_settings()
	check(SettingsManager.show_fps, "FPS overlay preference survives reload")
	menu.fps_check_box.button_pressed = false
	check(not overlay.visible, "FPS HUD toggle hides the counter immediately")
	check(get_tree().paused and menu.visible and menu.graphics_preset_button.selected == 2, "Graphics settings open normally inside the paused game with Standard selected")
	menu.graphics_preset_button.item_selected.emit(0)
	check(menu.graphics_preset_button.selected == 0 and not environment.glow_enabled and is_equal_approx(menu.scale_3d_slider.value, 0.65), "Choosing Performance in the paused menu immediately updates rendering and controls")
	var shadows := menu.graphics_option_buttons["shadow_quality"] as OptionButton
	shadows.item_selected.emit(2)
	check(SettingsManager.graphics_options["shadow_quality"] == 2 and menu.graphics_preset_button.selected == 3, "Individual shadow selection updates only that option and displays Custom")
	var expected_labels := {"de": "Texturauflösung", "en": "Texture resolution", "es": "Resolución de texturas", "fr": "Résolution des textures", "pl": "Rozdzielczość tekstur"}
	for locale: String in expected_labels:
		SettingsManager.set_language(locale)
		await settle()
		check(Localization.text("Texture resolution") == expected_labels[locale], "%s includes translated graphics labels" % locale)
		check(menu.graphics_preset_button.get_item_text(0) == Localization.text("Performance") and shadows.get_item_text(0) == Localization.text("Off"), "%s refreshes graphics dropdowns immediately after switching language" % locale)
	SettingsManager.set_language("de")
	SettingsManager.set_graphics_preset(2)
	var scroll := menu.get_node("CenterContainer/PanelContainer/ScrollContainer") as ScrollContainer
	scroll.ensure_control_visible(menu.graphics_preset_button)
	await settle()
	check(menu.settings_panel.size.x <= menu_viewport.size.x and scroll.get_h_scroll_bar().max_value <= scroll.size.x, "Graphics section fits the settings panel without horizontal overflow")
	await capture("menu-top", menu_viewport)
	scroll.ensure_control_visible(menu.vsync_check_box)
	await settle()
	await capture("menu-options", menu_viewport)
	menu.close()
	pause.close()
	pause.queue_free()
	menu_viewport.queue_free()
	await settle()
	check(not get_tree().paused, "Closing the pause menu resumes the game")


func capture(stage_name: String, target: Viewport = null) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	if target == null:
		target = get_viewport()
	target.get_texture().get_image().save_png("res://test-user/graphics-%s.png" % stage_name)
