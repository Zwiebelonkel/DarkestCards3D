extends Node
## Keep the runner alive while Main is the actual current root scene.

var checks := 0
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
	print(("PASS: " if condition else "FAIL: ") + message)


func _run() -> void:
	if not CollectionManager.SAVE_PATH.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	get_tree().current_scene = null
	GameCurrency.set_process(false)
	PlaytimeManager.set_process(false)
	PlaytimeManager.encounter_completed = true
	CollectionManager.clear_profile_state()
	GameCurrency.clear_profile_state()
	GameCurrency._rescued_npcs = {"angel": true, "dealer": true, "prisoner": true}
	for id: String in CollectionManager.RITUAL_CARD_IDS:
		CollectionManager.add_card(id)
		CollectionManager.place_vault_ritual_card(id, CollectionManager.RITUAL_CARD_IDS.find(id))
	check(CollectionManager.claim_vault_ritual_shotgun(), "the fixture owns the ritual shotgun")
	GameCurrency.complete_opening_fall()
	GameCurrency.complete_greeting()
	for kind in ["kill", "mercy"]:
		var main := (load("res://scenes/main/Main.tscn") as PackedScene).instantiate() as MainScene
		main.greeting_enabled = false
		main.wakeup_blur_duration = 0.01
		get_tree().root.add_child(main)
		get_tree().current_scene = main
		await get_tree().process_frame
		var table := main.get_node("ScenePivot/GameTable") as GameTable
		var finisher: Node3D = main.shotgun_encounter
		finisher.ending_hold_duration = 0.4
		finisher.ending_fade_duration = 0.2
		# Endings retain this lock until Main leaves the SceneTree. Reparenting
		# Main first would reset it and hide teardown callbacks from this test.
		table._loss_exit_running = true
		table.loss_exit_started.emit(0.01)
		finisher._show_ending(kind)
		await get_tree().create_timer(0.1).timeout
		check(main._loss_cinematic_active and table._loss_exit_running, kind + ": the real cinematic remains locked before leaving")
		check(not finisher._ending_body.visible and not finisher._credits_button.visible, kind + ": no defeated sentence or extra button is shown")
		check(get_tree().current_scene == main, kind + ": the ending waits before fading automatically")
		var route := "res://scenes/ending/NightHighway.tscn" if kind == "mercy" else "res://scenes/ui/credits.tscn"
		var destination := await _wait_for_scene(route)
		check(destination != null, kind + ": the existing fade opens its destination")
		check(not get_tree().paused, kind + ": the new scene runs unpaused")
		check(not is_instance_valid(main), kind + ": Main and its cinematic are disposed")
		check(CollectionManager.collection.metadata.get("story_ending") == kind, kind + ": the ending stays saved")
		if destination != null and kind == "mercy":
			await _drive_to_credits(destination)
		var credits := get_tree().current_scene
		get_tree().current_scene = null
		if is_instance_valid(credits):
			credits.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	print("FINISHER_CREDITS_TRANSITION_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _wait_for_scene(path: String) -> Node:
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		var scene := get_tree().current_scene
		if scene != null and scene.scene_file_path == path:
			return scene
		await get_tree().process_frame
	return null

func _physics_frames(count: int) -> void:
	for frame in range(count):
		await get_tree().physics_frame

func _drive_to_credits(drive: Node) -> void:
	Engine.time_scale = 4.0
	await get_tree().physics_frame
	var route := preload("res://scripts/ending/HighwayRoute.gd")
	for offset: float in [route.LEFT_LIMIT, 5.55, route.RIGHT_LIMIT]:
		var start := route.frame(route.LOG_DISTANCE - 9.0).translated_local(Vector3.RIGHT * offset)
		var across := route.point(route.LOG_DISTANCE + 3.0, offset) - start.origin
		check(not drive.car.test_move(start, across * 0.15) and drive.car.test_move(start, across), "the log can be approached and blocks the route at offset %.2f" % offset)
	var start_speed: float = drive.speed
	var camera_start: Vector3 = drive.camera.position
	var engine_stream := drive.engine.stream as AudioStreamMP3
	check(drive.engine.playing and engine_stream != null and engine_stream.loop and engine_stream.resource_path == "res://assets/sounds/SFX/engine.mp3", "the car starts with the looping motor recording")
	var engine_start_pitch: float = drive.engine.pitch_scale
	var radio := drive.get_node("Car/Radio") as AudioStreamPlayer3D
	var radio_bus := AudioServer.get_bus_index(radio.bus)
	check(radio.playing and radio.stream.resource_path == "res://assets/sounds/ending.mp3", "the dashboard radio plays the ending song")
	check(radio_bus > 0 and AudioServer.get_bus_send(radio_bus) == &"Music" and AudioServer.get_bus_effect(radio_bus, 0) is AudioEffectHighPassFilter, "only the radio passes through the high-pass before the music volume control")
	Input.action_press("drive_accelerate")
	Input.action_press("right")
	await _physics_frames(40)
	check(drive.speed > start_speed and drive.lane_offset > 7.55, "W accelerates and D moves toward the shoulder")
	check(drive.cluster.kph == roundi(drive.speed * 3.6) and drive.wheel.rotation.z < 0.0, "the dashboard and wheel track the moving car")
	check(not is_equal_approx(drive.engine.pitch_scale, engine_start_pitch), "the motor pitch responds to acceleration and gear changes")
	check(not drive.camera.position.is_equal_approx(camera_start) and drive.camera.position.distance_to(drive._camera_rest) < 0.01, "driving adds a small camera vibration around the cockpit rest position")
	Input.action_release("right")
	Input.action_release("drive_accelerate")
	var s_key := InputEventKey.new()
	s_key.physical_keycode = KEY_S
	s_key.pressed = true
	Input.parse_input_event(s_key)
	var coast_start: float = drive.distance
	await _physics_frames(40)
	check(not InputMap.has_action("drive_brake") and drive.speed >= start_speed and drive.distance > coast_start, "holding S while coasting leaves the car moving")
	s_key = s_key.duplicate()
	s_key.pressed = false
	Input.parse_input_event(s_key)
	Input.action_press("left")
	Input.action_press("drive_accelerate")
	await _physics_frames(75)
	check(drive.lane_offset < 4.0 and drive.wheel.rotation.z > 0.0, "A reaches the inside lane and turns the wheel left")
	check(drive._return_scene != null, "the return cinematic has loaded while the driver is still on the highway")
	var last_distance := 0.0
	var deadline := Time.get_ticks_msec() + 18000
	while is_instance_valid(drive) and not drive.crashed and Time.get_ticks_msec() < deadline:
		last_distance = drive.distance
		await get_tree().physics_frame
	check(last_distance > 765.0, "the inside shoulder hits the physical fallen log after driving the full route")
	check(is_instance_valid(drive) and drive.impact.playing and drive.impact.stream.resource_path == "res://assets/sounds/SFX/carCrash.mp3", "the collision plays the car crash sound")
	check(is_instance_valid(drive) and not drive.engine.playing, "the motor loop stops at the impact")
	Input.action_release("left")
	Input.action_release("drive_accelerate")
	var returning := await _wait_for_scene("res://scenes/ending/MercyReturn.tscn")
	check(returning != null, "impact opens the return scene")
	if returning == null:
		Engine.time_scale = 1.0
		return
	var greeting = returning.get_node("SatanGreeting")
	greeting.camera_duration = 30.0
	greeting.finished.connect(func(): check(not greeting._camera_finished and returning.get_node("ReturnEnding").visible, "finishing the dialogue starts the ending immediately during the camera reveal"))
	check(is_instance_valid(greeting) and is_instance_valid(greeting._fall), "the shaft replays on a slot that already landed")
	var shaft: Node3D = greeting._fall
	check(shaft.get_node("Falling").playing and shaft.get_node("Falling").stream.resource_path == "res://assets/sounds/SFX/falling.mp3", "falling audio starts with the shaft descent")
	shaft.landed.connect(func():
		check(not shaft.get_node("Falling").playing and shaft.get_node("Landing").playing and shaft.get_node("Landing").stream.resource_path == "res://assets/sounds/SFX/landing.mp3", "the fall sound stops and the landing sound starts at touchdown")
	)
	var lines := PackedStringArray()
	deadline = Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline and is_instance_valid(greeting):
		if is_instance_valid(greeting._body):
			var sentence: String = greeting._body.text
			if not sentence.is_empty() and not lines.has(sentence):
				lines.append(sentence)
		await get_tree().process_frame
	check(lines == PackedStringArray(["Hallo, El Chipi. Du bist ja wieder hier.","Du weißt ja, wie es läuft.","Weiter geht’s."]), "Satan speaks all three return lines in order")
	check(is_instance_valid(returning) and returning.get_node("ReturnEnding").visible and not returning.has_node("ScenePivot/GameTable"), "the end card appears directly after the return dialogue, without entering the playable hub")
	var credits := await _wait_for_scene("res://scenes/ui/credits.tscn")
	check(credits != null and credits.get_node("EndingSong").playing, "the return end card opens the existing credits and their song")
	check(GameCurrency.greeting_completed and GameCurrency.opening_fall_landed and CollectionManager.collection.metadata.get("story_ending") == "mercy", "the opening flags and mercy ending survive the loop")
	Engine.time_scale = 1.0
