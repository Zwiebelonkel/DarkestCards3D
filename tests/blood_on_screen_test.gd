extends Node

var checks := 0
var failures := 0
var viewport: SubViewport
var overlay
var drops


func _ready() -> void:
	_run.call_deferred()


func check(condition: bool, message: String) -> void:
	checks += 1
	failures += 0 if condition else 1
	print(("PASS " if condition else "FAIL ") + message)


func _run() -> void:
	if not CollectionManager.SAVE_PATH.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	GameCurrency.set_process(false)
	viewport = SubViewport.new()
	viewport.size = Vector2i(960, 540)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var background := CanvasLayer.new()
	background.layer = -1
	viewport.add_child(background)
	var fill := ColorRect.new()
	fill.color = Color(0.26, 0.28, 0.3)
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_child(fill)
	# Fine neutral lines make actual scene refraction visible and measurable.
	for x in range(12, 960, 24):
		var line := ColorRect.new()
		line.color = Color(0.65, 0.67, 0.7)
		line.position = Vector2(x, 0)
		line.size = Vector2(3, 540)
		background.add_child(line)
	for y in range(12, 540, 24):
		var line := ColorRect.new()
		line.color = Color(0.15, 0.17, 0.2)
		line.position = Vector2(0, y)
		line.size = Vector2(960, 2)
		background.add_child(line)
	overlay = (load("res://scenes/ui/BloodOverlay.tscn") as PackedScene).instantiate()
	viewport.add_child(overlay)
	drops = overlay.blood_splashes
	check(not drops.visible and not drops.is_processing(), "idle splashes have no draw or update cost")
	drops._random.seed = 42
	overlay.splash()
	check(drops.active_drops == 6 and drops.splashes_spawned == 1 and drops.visible, "one hit creates six visible independent droplets")
	check(drops._screen_copy.visible and drops._screen_copy.copy_mode == BackBufferCopy.COPY_MODE_VIEWPORT, "active droplets capture the scene before applying refraction")
	await get_tree().create_timer(0.1).timeout
	var age: float = drops._drops[0].w
	get_tree().paused = true
	await get_tree().create_timer(0.1, true).timeout
	check(is_equal_approx(drops._drops[0].w, age), "offline pause freezes falling and fading")
	get_tree().paused = false
	overlay.splash()
	check(drops.active_drops == 12 and is_equal_approx(drops._drops[0].w, age), "new hits preserve the age of older blood")
	for index in range(25):
		overlay.splash()
	check(drops.active_drops == 48, "rapid punches stay within the fixed 48 droplet budget")
	drops.set_process(false)
	drops._process(7.0)
	check(drops.active_drops == 0 and not drops.visible and not drops.is_processing(), "all droplets expire and fully hide the pass")
	check(not drops._screen_copy.visible, "empty droplets also disable the screen capture")
	overlay.splash()
	overlay.clear()
	check(drops.active_drops == 0 and not drops.visible, "reset immediately removes every splash")
	check(drops.mouse_filter == Control.MOUSE_FILTER_IGNORE, "splashes cannot consume ending input")
	if DisplayServer.get_name() != "headless":
		await _check_render()
	viewport.queue_free()
	await get_tree().process_frame
	print("BLOOD_ON_SCREEN_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _check_render() -> void:
	DirAccess.make_dir_recursive_absolute("res://test-user/blood-on-screen")
	var baseline := await _capture("clear")
	drops._random.seed = 42
	overlay.splash()
	drops.set_process(false)
	drops._process(0.15)
	var early := await _capture("impact")
	drops._material.set_shader_parameter("refraction_strength", 0.0)
	var flat := await _capture("no-refraction")
	drops._material.set_shader_parameter("refraction_strength", 0.85)
	check(_refraction_difference(early, flat) > 0.005, "rounded red drops visibly refract the real background")
	drops._process(2.0)
	var rolling := await _capture("rolling")
	drops._process(3.0)
	var fading := await _capture("fading")
	drops._process(2.0)
	var gone := await _capture("gone")
	var first := _stats(early)
	var later := _stats(rolling)
	var last := _stats(fading)
	check(first.x > 150.0 and first.x < 25000.0, "actual shader renders scattered blood while leaving most of the view clear")
	check(later.y > first.y + 12.0, "rendered droplets roll down the screen under gravity")
	check(last.z < later.z * 0.7, "rendered blood visibly fades independently over its lifetime")
	check(_stats(gone).x == 0.0 and baseline.get_data() == gone.get_data(), "finished splashes restore the exact original image")
	print("Blood screen image measurements: ", first, " -> ", later, " -> ", last)


func _capture(label: String) -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	picture.save_png("res://test-user/blood-on-screen/%s.png" % label)
	return picture


func _stats(picture: Image) -> Vector3:
	var count := 0.0
	var height_sum := 0.0
	var redness := 0.0
	for y in range(picture.get_height()):
		for x in range(picture.get_width()):
			var color := picture.get_pixel(x, y)
			var red := color.r - maxf(color.g, color.b)
			if red > 0.025:
				count += 1.0
				height_sum += y
				redness += red
	return Vector3(count, height_sum / maxf(count, 1.0), redness)


func _refraction_difference(refracted: Image, flat: Image) -> float:
	var difference := 0.0
	var samples := 0
	for y in range(refracted.get_height()):
		for x in range(refracted.get_width()):
			var color := refracted.get_pixel(x, y)
			if color.r - maxf(color.g, color.b) > 0.025:
				var other := flat.get_pixel(x, y)
				difference += absf(color.r - other.r) + absf(color.g - other.g) + absf(color.b - other.b)
				samples += 1
	return difference / maxf(samples, 1.0)
