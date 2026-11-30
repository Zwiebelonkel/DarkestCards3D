extends Node
## Fixed-camera rendering comparison, isolated saves required.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	if not SettingsManager.CONFIG_PATH.begins_with("res://test-user/"):
		push_error("Benchmark requires an isolated validation copy.")
		get_tree().quit(1)
		return
	SettingsManager.set_fullscreen(false)
	SettingsManager.set_frame_limit(0)
	SettingsManager.set_vsync_enabled(false)
	OS.low_processor_usage_mode = false
	get_tree().root.size = Vector2i(1920, 1080)
	var main := load("res://scenes/main/Main.tscn").instantiate() as MainScene
	main.greeting_enabled = false
	main.wakeup_blur_duration = 0.01
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	if main._wakeup_blur_tween != null:
		main._wakeup_blur_tween.kill()
	main.dirty_lens.material.set_shader_parameter("blur_strength", main.WAKEUP_BLUR_END)
	get_tree().paused = true
	var result := {"gpu": RenderingServer.get_video_adapter_name(), "resolution": str(get_viewport().get_visible_rect().size), "max_fps": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(), "scene": "Main, fixed camera, gameplay paused", "samples": []}
	for round_index in range(3):
		# Rotate order to reduce warmup and thermal bias.
		var order: Array = [[2, 1, 0], [0, 2, 1], [1, 0, 2]][round_index]
		for preset: int in order:
			SettingsManager.set_graphics_preset(preset)
			await get_tree().create_timer(2.0, true).timeout
			var frames: Array[float] = []
			var start := Time.get_ticks_usec()
			var previous := start
			while Time.get_ticks_usec() - start < 3000000:
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				frames.append(float(now - previous) / 1000.0)
				previous = now
			var elapsed := float(previous - start) / 1000000.0
			frames.sort()
			var sample := {"round": round_index + 1, "preset": ["Performance", "Balanced", "Standard"][preset], "frames": frames.size(), "seconds": elapsed, "fps": frames.size() / elapsed, "median_frame_ms": frames[frames.size() / 2], "p95_frame_ms": frames[mini(frames.size() - 1, int(frames.size() * 0.95))]}
			result["samples"].append(sample)
			print("BENCH_SAMPLE: " + JSON.stringify(sample))
	var file := FileAccess.open("res://test-user/graphics-benchmark.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	print("BENCH_RESULT: " + JSON.stringify(result))
	get_tree().paused = false
	main.queue_free()
	await get_tree().process_frame
	print("GRAPHICS_BENCHMARK: PASS")
	get_tree().quit()
