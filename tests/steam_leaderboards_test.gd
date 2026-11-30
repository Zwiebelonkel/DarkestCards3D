extends Node3D

# Exercise the shipped callback signatures without uploading fixture scores.
class FakeSteam:
	extends RefCounted
	var calls: Array = []
	var names := {11: "Mara", 22: "Alva"}

	func findLeaderboard(key): calls.append(["find", key])
	func getLeaderboardName(handle): return SteamLeaderboards.BOARDS[handle - 101]
	func uploadLeaderboardScore(score, keep_best, details, handle): calls.append(["upload", score, keep_best, details.size(), handle])
	func downloadLeaderboardEntries(first, last, mode, handle): calls.append(["read", first, last, mode, handle])
	func requestUserInformation(_id, _name_only): return true
	func getFriendPersonaName(id): return names.get(id, "[unknown]")

var failures := 0
var fake := FakeSteam.new()
var service := SteamLeaderboards


func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	if not SaveSlots.SAVE_ROOT.begins_with("res://test-user/") or NetworkManager.steam_ready:
		push_error("Run in the isolated match-feature test runner.")
		get_tree().quit(1)
		return
	service.set_process(false)
	service._steam = fake
	var previous_level := GameCurrency.level
	var previous_xp := GameCurrency.xp
	GameCurrency.level = 3
	GameCurrency.xp = 17
	check(GameCurrency.get_total_xp_earned() == 267, "earned XP includes completed levels in existing saves")
	GameCurrency.level = previous_level
	GameCurrency.xp = previous_xp
	service.request_board("power_total")
	check(service.status_for("power_total") == "LB_OFFLINE", "offline state is explicit")
	service._account = 1
	for index in range(service.BOARDS.size()):
		var key: String = service.BOARDS[index]
		var handle := 101 + index
		service.request_board(key)
		service._step(key, Time.get_ticks_msec())
		check(fake.calls.back() == ["find", key], "lookup uses the exact published API name")
		service._on_found(handle, 1)
		service._step(key, Time.get_ticks_msec())
		check(fake.calls.back() == ["upload", service.local_score(key), false, 0, handle], "active-slot score and board handle match")
		service._on_uploaded(true, handle, {"score": service.local_score(key)})
		service._step(key, Time.get_ticks_msec())
		check(fake.calls.back() == ["read", 1, 10, 0, handle], "download asks for global ranks 1 to 10")
		service._on_downloaded("success", handle + 1, [])
		check(service._operation == "download", "unrelated callback cannot replace this board")
		service._on_downloaded("success", handle, [
			{"steam_id":22,"score":600,"global_rank":2}, {"steam_id":11,"score":810,"global_rank":1}
		])
		check(service.status_for(key).is_empty() and int(service.rows_for(key)[0].steam_id) == 11, "correct board shows sorted Steam rankings")
	check(not service._step("power_total", Time.get_ticks_msec()), "an unchanged acknowledged score is not submitted again")
	service.request_board("power_total")
	service._step("power_total", Time.get_ticks_msec())
	service.request_board("xp_earned")
	service._on_downloaded("success", 101, service.rows_for("power_total"))
	check(service._read == "xp_earned", "a previous category finishing cannot swallow the new category request")
	service._desired["soulcoins_total"] = 0
	service._reported["soulcoins_total"] = 3
	service._step("soulcoins_total", Time.get_ticks_msec())
	check(fake.calls.back() == ["upload", 0, false, 0, 102], "spending coins can lower the recorded balance")
	service._on_uploaded(false, 102, {})
	service.request_board("soulcoins_total")
	service._step("soulcoins_total", Time.get_ticks_msec())
	check(fake.calls.back() == ["read", 1, 10, 0, 102], "upload failure still permits reading the board")
	service._on_downloaded("success", 102, [])
	check(service.status_for("soulcoins_total") == "LB_EMPTY", "successful empty board has its own status")
	service._handles.erase("xp_earned")
	service.request_board("xp_earned")
	service._step("xp_earned", Time.get_ticks_msec())
	service._on_found(0, 0)
	check(service.status_for("xp_earned") == "LB_UNAVAILABLE", "unpublished board has an independent unavailable state")

	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-60, -15, 0)
	add_child(light)
	var book := Journal3D.new()
	add_child(book)
	book.open_duration = 0.02
	book.open_journal(camera)
	await book.opened
	book.set_chapter(book.chapters.size() - 1)
	await get_tree().create_timer(0.55).timeout
	check(book.is_open() and book._buttons.has("ranking:power_total"), "leaderboard chapter is reachable in the physical journal")
	service._step("power_total", Time.get_ticks_msec())
	service._on_downloaded("success", 101, service.rows_for("power_total"))
	await get_tree().process_frame
	await get_tree().process_frame
	var printed := book._paper_contents.get_children().filter(func(n): return n is Label3D and n.visible and n.text == "Mara")
	check(printed.size() == 1, "actual Steam persona names print on journal rows")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://leaderboards-test.png")
	var action := "ranking:xp_earned"
	var mouse := InputEventMouseButton.new()
	mouse.position = camera.unproject_position(book._buttons[action].node.global_position)
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	get_viewport().push_input(mouse, true)
	check(book._leaderboard == "xp_earned", "physical category button switches boards")
	book.close_journal(true)
	print("STEAM_LEADERBOARD_TESTS: ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
