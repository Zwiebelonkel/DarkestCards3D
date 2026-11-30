extends Node3D

const BUILDER := preload("res://scripts/deckbuilder/AutoDeckBuilder.gd")
const HINTS := preload("res://scripts/ui/FirstGameHints.gd")

class FailingCollection extends "res://scripts/autoload/CollectionManager.gd":
	func _ready() -> void:
		pass
	func _save_collection_snapshot(_snapshot: Dictionary, _suffix: String = ".tmp") -> bool:
		return false

class FailingDeck extends "res://scripts/autoload/DeckManager.gd":
	func _ready() -> void:
		pass
	func save_deck() -> bool:
		return false

var checks := 0
var failures := 0
var viewport: SubViewport
var main: MainScene


func _ready() -> void:
	_run.call_deferred()


func check(condition: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if condition else "FAIL: ") + message)
	if not condition:
		failures += 1


func settle(seconds: float = 0.15) -> void:
	await get_tree().create_timer(seconds).timeout
	await get_tree().physics_frame
	await get_tree().process_frame


func capture(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_png("res://test-user/ux-" + name + ".png")


func _run() -> void:
	if not DeckManager.SAVE_PATH.begins_with("res://test-user/"):
		push_error("Use tools/ux/prepare_validation.ps1 for isolated saves.")
		get_tree().quit(1)
		return
	GameCurrency.set_process(false)
	# Off-desktop shader compilation can exceed the development encounter
	# timer; that unrelated cinematic must not pause this UI fixture.
	PlaytimeManager.encounter_completed = true
	PlaytimeManager.set_process(false)
	SaveSlots.reset_slot(1)
	Localization.set_locale("de")
	_test_recursive_optimum()
	_test_autodeck()
	_test_terminal_reward()
	await _test_ui()
	print("DECK_PROGRESS_HINTS_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _test_recursive_optimum() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4301
	for sample in range(12):
		var pool: Array[Dictionary] = []
		for i in range(9):
			pool.append({"attack": rng.randi_range(0, 40), "defense": rng.randi_range(0, 40), "instance_id": str(i)})
		var exhaustive := -1
		for a in range(9):
			for b in range(a + 1, 9):
				for c in range(b + 1, 9):
					exhaustive = maxi(exhaustive, _score(pool[a]) + _score(pool[b]) + _score(pool[c]))
		var selected := BUILDER.best_cards(pool, 3)
		check(selected.size() == 3 and _score(selected[0]) + _score(selected[1]) + _score(selected[2]) == exhaustive, "Recursive selection equals exhaustive optimum, sample %d" % sample)
	check(BUILDER.best_cards([], 20).is_empty(), "Empty collection yields an empty best deck")


func _score(card: Dictionary) -> int:
	return int(card.get("attack", 0)) + int(card.get("defense", 0))


func _test_autodeck() -> void:
	CollectionManager.collection = {"cards": {}, "instances": []}
	DeckManager.clear_profile_state()
	var ids: Array[String] = ["rat", "repair_bot"]
	for card: Dictionary in CardDatabase.get_all_cards():
		if CardData.is_combat_card(card) and not ids.has(str(card["id"])) and ids.size() < 24:
			ids.append(str(card["id"]))
	for id in ids:
		CollectionManager.add_card_instance(CardData.create_instance(id))
	var holo := CardData.create_instance("rat", 1, [], true)
	CollectionManager.add_card_instance(holo)
	CollectionManager.add_card("starting_hand_1")
	CardUpgradeManager.upgrades["rat"] = {"attack_bonus": 100, "health_bonus": 20}
	DeckManager.add_card("rat")
	DeckManager.assign_starting_card(0, 0)
	var starting_instance := DeckManager.deck_instance_ids[0]
	var all_scores: Array[int] = []
	for instance: Dictionary in CollectionManager.get_card_instances():
		var base := CardDatabase.get_card(str(instance["card_id"]))
		if CardData.is_combat_card(base):
			all_scores.append(_score(CardUpgradeManager.apply_upgrades(str(instance["card_id"]), base)))
	all_scores.sort()
	all_scores.reverse()
	var expected_sum := 0
	for i in range(20):
		expected_sum += all_scores[i]
	check(DeckManager.build_auto_deck(), "Autodeck saves successfully")
	var sum := 0
	var exact_copies := {}
	for card: Dictionary in DeckManager.get_deck_card_data():
		sum += _score(card)
		exact_copies[card["instance_id"]] = true
	check(sum == expected_sum and exact_copies.size() == 20, "Autodeck maximizes upgraded attack + defense using twenty distinct owned copies")
	check(DeckManager.get_card_count("starting_hand_1") == 0 and DeckManager.get_card_count("rat") == 2, "Special cards are excluded and strong duplicates remain eligible")
	check(DeckManager.deck_instance_ids[DeckManager.starting_deck_indices[0]] == starting_instance, "Surviving opening copy keeps its chosen starting slot")
	var persisted := DeckManager.deck_instance_ids.duplicate()
	DeckManager.reload_profile()
	check(DeckManager.deck_instance_ids == persisted, "Exact copies survive a deck reload")
	var failing := FailingDeck.new()
	add_child(failing)
	failing._set_deck_from_raw(["rat"], [0], [starting_instance])
	check(not failing.build_auto_deck() and failing.battle_deck == ["rat"] and failing.deck_instance_ids == [starting_instance], "Failed autodeck save restores the existing deck")
	failing.free()


func _test_terminal_reward() -> void:
	var key := CardDatabase.get_card("basement_key")
	check(not CardDatabase._is_random_reward(key) and not CardDatabase._get_eligible_rewards().has(key), "Basement key is absent from all random rewards")
	var angel := preload("res://scripts/rooms/AngelDialogue.gd").new()
	check(angel._get_sentences() == AngelDialogueContent.REPAIR_BOT_HINTS, "Owning Repair Bot enables subtle angel clues")
	for invalid in ["basement", "basementadminpleasechange", "basementAdminPleaseChange!", ""]:
		check(CollectionManager.redeem_wall_secret(invalid).is_empty(), "Incomplete or incorrectly cased terminal code is rejected")
	var failing := FailingCollection.new()
	add_child(failing)
	check(failing.redeem_wall_secret(CollectionManager.BASEMENT_TERMINAL_CODE).is_empty() and failing.get_amount("basement_key") == 0, "Failed reward save grants no key")
	failing.free()
	var granted := CollectionManager.redeem_wall_secret(" basementAdminPleaseChange ")
	check(not granted.is_empty() and CollectionManager.get_amount("basement_key") == 1, "Exact code grants one persistent basement key")
	CollectionManager.reload_profile()
	check(CollectionManager.redeem_wall_secret(CollectionManager.BASEMENT_TERMINAL_CODE).is_empty(), "Reloading cannot redeem the code again")
	check(angel._get_sentences() == AngelDialogueContent.SENTENCES, "Angel returns to regular dialogue after the discovery")
	check(CollectionManager.use_access_key("basement_key") and CollectionManager.has_area_access("basement"), "Terminal key opens the basement through the existing tray/door flow")
	angel.free()


func _test_ui() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.own_world_3d = true
	viewport.physics_object_picking = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	viewport.notify_mouse_entered()
	main = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate()
	main.mouse_tilt_strength = 0
	main.wakeup_blur_duration = 0.01
	main.rotation_duration = 0.01
	main.settle_duration = 0.01
	viewport.add_child(main)
	await settle(0.3)
	main._begin_turn(1)
	await settle()
	main._begin_turn(1)
	await settle()
	var screen := main.get_node("ScenePivot/Collection") as CollectionScreen
	screen.deck_fan_duration = 0.03
	screen.deck_fan_stagger = 0
	await screen._open_deck_fan()
	await settle()
	check(screen._deck_count_label.visible and screen._deck_count_label.text.contains("20 / 20"), "Deck detail shows a readable on-screen count including opening cards")
	check(screen.random_deck_button.label_text == "AUTODECK", "Visible random button is replaced with AUTODECK")
	await capture("deck")
	var card := screen._deck_fan_cards[10]
	var mouse := InputEventMouseMotion.new()
	mouse.position = screen.camera.unproject_position(card.global_position)
	viewport.push_input(mouse, true)
	await settle(0.4)
	var hovered := screen._deck_hovered_card
	check(is_instance_valid(hovered), "Actual pointer selects a card in the overlapping deck fan")
	if is_instance_valid(hovered):
		var rest: Dictionary = screen._deck_fan_base_transforms[hovered]
		check((hovered.global_position - (rest["position"] as Vector3)).dot(screen.camera.global_basis.z) > 0.6, "Hovered card moves in front of every neighboring card")
		check(hovered.attack_label.visible and hovered.defense_label.visible, "Raised card displays its real attack and defense")
		var inside := true
		for corner in [Vector3(-0.43, -0.62, 0), Vector3(0.43, -0.62, 0), Vector3(-0.43, 0.62, 0), Vector3(0.43, 0.62, 0)]:
			inside = inside and Rect2(Vector2.ZERO, Vector2(viewport.size)).has_point(screen.camera.unproject_position(hovered.to_global(corner)))
		check(inside, "Raised card, name and values remain fully inside the viewport")
		await settle(0.4)
		check(screen._deck_hovered_card == hovered, "Stationary pointer retains hover without animation oscillation")
	await capture("hover")
	mouse.position = Vector2(5, 400)
	viewport.push_input(mouse, true)
	await settle(0.3)
	check(screen._deck_hovered_card == null, "Leaving the fan restores the resting cards")
	var repair := screen.CARD_SCENE.instantiate() as Card3D
	viewport.add_child(repair)
	repair.setup(CardDatabase.get_card("repair_bot"))
	var back := repair.get_node("RepairBotBackCode") as Label3D
	check(back.text == CollectionManager.BASEMENT_TERMINAL_CODE and not back.double_sided and back.rotation_degrees.y == 180, "Repair Bot has the exact readable code only on its back")
	check(Localization.text(str(repair.card_data["description"])).ends_with("trägt geheimnisse hinter sich s.R"), "Repair Bot description includes the requested German sentence")
	repair.global_transform = Transform3D(screen.camera.global_basis.rotated(screen.camera.global_basis.y, PI), screen.camera.global_transform * Vector3(0, 0, -1.6))
	await capture("repair-back")
	repair.free()
	await screen._on_auto_deck_pressed()
	check(screen._deck_fan_cards.size() == 20 and screen._deck_count_label.text.contains("20 / 20"), "Real AUTODECK button rebuilds the complete fan and count")
	var popup := main.level_progress.get_node("LevelUpPopup")
	GameCurrency.add_xp(500)
	await settle(0.25)
	check(popup.panel.visible and popup._level == GameCurrency.get_level() and popup._coins > 0, "Actual XP level-ups show one compact popup with aggregated coin bonuses")
	check(popup.panel.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Level-up popup leaves gameplay input available")
	await capture("level-up")
	await screen._close_deck_fan()
	GameCurrency.greeting_completed = false
	GameCurrency.controls_tutorial_step = 0
	var hints := HINTS.new()
	viewport.add_child(hints)
	await settle()
	check(not hints.panel.visible, "Tutorial waits until the initial greeting finishes")
	GameCurrency.complete_greeting()
	await settle()
	check(hints.panel.visible and hints._shown_step == 0, "Fresh game shows its first controls hint after the greeting")
	for step in range(4):
		await settle(0.02)
		if step == 3:
			check(hints.top_hint.visible and hints.bottom_hint.visible, "Final hint points to both screen-edge panels")
			await capture("tutorial")
		hints.next_button.pressed.emit()
	await settle()
	check(GameCurrency.controls_tutorial_step == 4 and not hints.panel.visible, "All four hints dismiss without interrupting play")
	GameCurrency.reload_profile()
	check(GameCurrency.controls_tutorial_step == 4, "Completed hints stay completed after reloading the profile")
	var cfg := ConfigFile.new()
	cfg.load(GameCurrency.save_path)
	cfg.erase_section_key("intro", "controls_tutorial_step")
	cfg.save(GameCurrency.save_path)
	GameCurrency.reload_profile()
	check(GameCurrency.controls_tutorial_step == 4, "Existing played saves are migrated without replaying the tutorial")
	hints.free()
	await screen._open_deck_fan()
	await screen._on_clear_deck_pressed()
	await settle()
	check(screen._deck_count_label.visible and screen._deck_count_label.text.contains("0 / 20"), "Empty deck retains a visible zero-card count")
	main.queue_free()
	await settle()
