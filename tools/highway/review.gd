extends Node
## Run through the isolated validation project with the render job.
const ROUTE := preload("res://scripts/ending/HighwayRoute.gd")
const HIGHWAY := preload("res://scenes/ending/NightHighway.tscn")

func _ready() -> void:
	if not CollectionManager.SAVE_PATH.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	var drive := HIGHWAY.instantiate()
	add_child(drive)
	await get_tree().create_timer(1.5).timeout
	drive.set_physics_process(false)
	await _capture("cockpit")
	var landscape_ms := await _sample_frame_times()
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	drive.get_node("Landscape").hide()
	var baseline_ms := await _sample_frame_times()
	drive.get_node("Landscape").show()
	drive.hint.hide()
	drive.car.transform = ROUTE.frame(ROUTE.LOG_DISTANCE-19.0).translated_local(Vector3.RIGHT*drive.lane_offset)
	drive.cluster.set_readings(93.0,4250.0)
	await _capture("approach")
	drive.camera.position = Vector3(-0.38,1.24,0.12)
	drive.camera.rotation.x = -0.25
	await _capture("instruments")
	drive.camera.global_position = ROUTE.point(ROUTE.LOG_DISTANCE-4.0,11.0,2.8)
	drive.camera.look_at(ROUTE.point(ROUTE.LOG_DISTANCE,4.0,0.45))
	await _capture("log")
	print("HIGHWAY_COST ", JSON.stringify({"frame_ms":landscape_ms, "without_landscape_ms":baseline_ms, "draw_calls":draw_calls, "resolution":str(get_viewport().get_visible_rect().size)}))
	drive.queue_free()
	await get_tree().create_timer(0.25).timeout
	print("HIGHWAY_VISUAL_REVIEW")
	get_tree().quit()

func _sample_frame_times() -> Dictionary:
	for frame in range(24):
		await RenderingServer.frame_post_draw
	var samples: Array[float] = []
	var start := Time.get_ticks_usec()
	for frame in range(60):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append(float(now-start)/1000.0)
		start = now
	samples.sort()
	return {"p50":samples[30],"p95":samples[56]}

func _capture(label: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png("res://test-user/highway-%s.png" % label)
	assert(err == OK)
