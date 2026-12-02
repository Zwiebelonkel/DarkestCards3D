extends Node

var view := SubViewport.new()
var failures := 0
var checks := 0


func _ready() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)


func _pointer(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	view.push_input(motion, true)


func _capture(stage: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("res://test-user/combat-log-%s.png" % stage)


func _run() -> void:
	if not CollectionManager.SAVE_PATH.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	GameCurrency.set_process(false)
	Localization.set_locale("de")
	view.size = Vector2i(1280, 720)
	view.own_world_3d = true
	view.physics_object_picking = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	view.notify_mouse_entered()
	var main := (load("res://scenes/main/Main.tscn") as PackedScene).instantiate()
	main.wakeup_blur_duration = 0.01
	view.add_child(main)
	var table := main.get_node("ScenePivot/GameTable") as GameTable
	var scroll := table._combat_scroll
	var visor := scroll.visor
	check(not scroll.visible, "The hub has no combat scroll")
	_pointer(Vector2(640, 450))
	table._local_mode = "training"
	table.enemy_turn_delay = 60.0
	for i in range(5):
		var ally := CardDatabase.get_card("corpse").duplicate(true)
		ally.merge({"attack": 3, "defense": 10, "effects": [], "active_effects": []}, true)
		table._training_player.append(ally)
		table._training_enemy.append(table.OFFLINE_RULES.training_card(1, 8))
	table._start_match()
	await get_tree().create_timer(0.7).timeout
	# Pointer events are injected into the SubViewport independently of OS focus.
	visor._notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	await get_tree().process_frame
	await get_tree().process_frame
	check(scroll.visible and scroll._unrolled == 0, "Combat starts with a rolled scroll")
	check(scroll.get_parent() == table.table_camera and scroll._paper is MeshInstance3D, "The scroll and its parchment are mounted in 3D on the combat camera")
	check(scroll._spindle.get_node("Roller").mesh is CylinderMesh and not scroll._paper.visible, "The rolled tab shows the physical spindle")
	check(scroll.get_global_rect().end.x < visor.get_panel_left_edge(), "The tab sits left of the clicker")
	check(table._combat_history.size() == 13, "Start, public event deal, ten visible cards and turn one recorded")
	await _capture("closed")
	var event := {"id": "strength_200", "uid": "test-strength", "name": "Stärke ×2", "target": "ally", "multiplier": 2.0}
	table._player_event_hand.append(event)
	check(not table._try_play_event("player", event.uid, 8), "Invalid target rejected")
	check(table._combat_history.size() == 13, "Rejected actions leave no event entry")
	check(table._try_play_event("player", event.uid, 0), "Strength resolves")
	await table._resolve_duel(table._player_slots[0], table._enemy_slots[0], "player")
	await get_tree().process_frame
	var history := table._combat_history
	var damages := history.filter(func(row): return row.source == "%s · %s verliert %d LP")
	check(damages.size() == 2 and damages[0].args[2] == 6 and damages[1].args[2] == 1, "The strike and counter record actual HP loss")
	check(damages.size() == 2 and scroll._entry_ink(damages[0]) == scroll.INK and scroll._entry_ink(damages[1]) == scroll.RED_INK, "An enemy counter is red even during the player's turn")
	check(scroll._entry_ink(history.back()) == scroll.RED_INK, "Enemy turn is red")
	check(history.back().source == "Zug %d · %s" and history.back().args[0] == 2, "Opponent turn follows the exchange")
	var previous_time := -1
	for row in history:
		check(int(row.seconds) >= previous_time, "Clock remains chronological")
		previous_time = int(row.seconds)
	var tab_center := scroll._tab_rect.get_center()
	_pointer(Vector2(tab_center.x, 3))
	await get_tree().create_timer(0.14).timeout
	check(scroll._unrolled > 0 and scroll._unrolled < 1 and scroll._spindle.position.y < -scroll.TAB_HEIGHT, "The lower spindle moves as the 3D scroll unrolls")
	await _capture("unrolling")
	await get_tree().create_timer(0.5).timeout
	check(scroll._unrolled == 1 and not visor.is_expanded(), "Hovering the log opens only the scroll")
	check(scroll._paper.visible and is_equal_approx(scroll._paper_mesh.size.y, scroll._page_height), "Unrolling extends the length of the parchment mesh")
	check(scroll._lines.get_parsed_text().contains("verliert 6 LP"), "Visible log contains the measured damage")
	_pointer(scroll.get_global_rect().get_center())
	await _capture("open")
	var bar := scroll._lines.get_v_scroll_bar()
	check(bar.max_value > bar.page, "Older entries are scrollable")
	for i in range(4):
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		wheel.position = scroll.get_global_rect().get_center()
		view.push_input(wheel, true)
	await get_tree().process_frame
	var reading_position := bar.value
	table._log_combat("Test")
	await get_tree().process_frame
	check(reading_position < bar.max_value - bar.page and is_equal_approx(reading_position, bar.value), "New entries preserve the reader's scroll position")
	var saved := table._build_online_snapshot()
	var tail := table._build_online_snapshot(0, 0, history.size() - 2)
	_check_remote_history(table, saved, tail)
	table._piss_hidden_turns.player = 2
	await get_tree().process_frame
	await get_tree().process_frame
	check(not scroll._lines.visible and scroll._notice.visible, "Hidden combat stats stay hidden in the log")
	table._piss_hidden_turns.player = 0
	Localization.set_locale("en")
	await get_tree().process_frame
	await get_tree().process_frame
	check(scroll._lines.get_parsed_text().contains("loses 6 HP"), "Language changes retranslate old results")
	_pointer(Vector2(640, 3))
	await get_tree().create_timer(0.5).timeout
	check(scroll._unrolled == 0 and visor.is_expanded(), "Moving to the clicker rolls the log up")
	view.size = Vector2i(800, 600)
	_pointer(Vector2(400, 400))
	await get_tree().create_timer(0.35).timeout
	check(scroll._tab_rect.end.x < visor.get_panel_left_edge(), "The tabs remain separate at 4:3")
	_pointer(Vector2(scroll._tab_rect.get_center().x, 3))
	await get_tree().create_timer(0.5).timeout
	check(scroll._unrolled == 1, "The scroll still unrolls at 4:3")
	await _capture("narrow")
	for index in range(table._enemy_slots.size()):
		table._enemy_slots[index].queue_free()
		table._enemy_slots[index] = null
	check(table._check_game_over() and history.back().source == "%s gewinnt.", "The match result is recorded")
	await get_tree().process_frame
	check(scroll.visible, "The log remains readable on the result screen")
	table._show_main_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	check(table._combat_history.is_empty(), "Leaving clears the complete match history")
	check(not scroll.visible, "Leaving immediately stows the scroll")
	main.queue_free()
	await get_tree().create_timer(0.2).timeout
	print("COMBAT_LOG_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _check_remote_history(table: GameTable, full: Dictionary, tail: Dictionary) -> void:
	var mirror := (load("res://scenes/table/GameTable.tscn") as PackedScene).instantiate() as GameTable
	var camera := Camera3D.new()
	add_child(camera)
	mirror.table_camera = camera
	add_child(mirror)
	mirror.set_process(false)
	mirror._online_mode = true
	NetworkManager.current_lobby_id = 99
	NetworkManager._match_in_progress = true
	NetworkManager._participants[1] = {"role": "player", "name": "Host"}
	for spectator in [false, true]:
		mirror._clear_match()
		mirror._online_is_spectator = spectator
		mirror._apply_online_state_now(tail)
		check(mirror._combat_history.is_empty(), "A late join waits for the full initial history")
		mirror._apply_online_state_now(full)
		mirror._apply_online_state_now(tail)
		check(mirror._combat_history == table._combat_history, "Fighter and spectator snapshots restore public history exactly once")
		mirror._process(0.0)
		var opposing_side := "enemy" if spectator else "player"
		check(mirror._combat_scroll._entry_ink({"side": opposing_side}) == mirror._combat_scroll.RED_INK, "Red identifies the remote fighter from the viewer's perspective")
	NetworkManager._participants.erase(1)
	NetworkManager._match_in_progress = false
	NetworkManager.current_lobby_id = 0
	mirror.queue_free()
	camera.queue_free()
