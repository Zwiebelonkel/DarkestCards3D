extends "res://tests/combat_effect_audit_test.gd"

# Keep the production turn boundary while suppressing automatic bot attacks.
class RoundTable extends "res://scenes/table/GameTable.gd":
	func _play_enemy_turn(_flow_generation: int = -1) -> void:
		pass


func _run() -> void:
	if not GameCurrency.save_path.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	GameCurrency.set_process(false)
	CollectionManager.clear_profile_state()
	AudioServer.set_bus_mute(0, true)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 6, 5)
	camera.look_at(Vector3.ZERO)
	table = _make_table(camera)
	mirror = _make_table(camera)
	await get_tree().process_frame
	check(EffectDatabase.get_effect("shiny").is_empty(), "Shiny is not a rolled effect")
	check(not EffectDatabase.get_rollable_effects().any(func(effect: Dictionary) -> bool: return effect["type"] == "shiny"), "Shiny cannot occupy a random effect slot")
	for side: String in ["player", "enemy"]:
		_check_shiny(side)
	_check_loss_rewards()
	await _check_real_turns(camera)
	for finished_table: AuditTable in [table, mirror]:
		finished_table._clear_match()
		finished_table.queue_free()
	table = null
	mirror = null
	camera.queue_free()
	camera = null
	await get_tree().create_timer(0.1).timeout
	await get_tree().process_frame
	await get_tree().process_frame
	_finish.call_deferred()


func _finish() -> void:
	print("SHINY_BALANCING_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _check_loss_rewards() -> void:
	GameCurrency.reset_progression()
	var path := GameCurrency.save_path
	var catalog := CardDatabase.get_all_cards().duplicate(true)
	var collection := CollectionManager.collection.duplicate(true)
	var before := GameCurrency.coins
	for index in range(3):
		var reward := GameCurrency.award_story_loss(1)
		check(not reward.is_empty() and int(reward.get("xp_awarded", -1)) == 0, "loss grants coins without win XP")
		GameCurrency.reload_profile()
	check(is_equal_approx(GameCurrency.coins, before + 5.0), "three one-third payouts retain fractional cents across reloads")
	check(GameCurrency.story_completed_level == 0 and GameCurrency.get_imprisoned_npc_ids().has("angel") and not GameCurrency.weed_package_pending, "loss cannot unlock a level, rescue an NPC or queue a package")
	check(GameCurrency.award_story_loss(2).is_empty(), "locked story level cannot award loss coins")
	var wallet := [GameCurrency.coins, GameCurrency.xp, GameCurrency.level, GameCurrency._coin_reward_remainder]
	GameCurrency.save_path = "res://test-user/missing-shiny-directory/currency.cfg"
	check(GameCurrency.award_story_loss(1).is_empty(), "failed loss save reports failure")
	check(wallet == [GameCurrency.coins, GameCurrency.xp, GameCurrency.level, GameCurrency._coin_reward_remainder], "failed loss save rolls back coins and fractional remainder")
	GameCurrency.save_path = path
	table._local_mode = "story"
	table._story_level = 1
	table._last_match_outcome = GameTable.MatchOutcome.LOSS
	table._match_reward_granted = false
	before = GameCurrency.coins
	table._grant_match_rewards()
	var paid := GameCurrency.coins
	table._grant_match_rewards()
	check(paid > before and GameCurrency.coins == paid and table._match_status_message.contains("1,66"), "real loss result displays and pays the partial reward exactly once")
	GameCurrency.set_training_session(table, true)
	before = GameCurrency.coins
	check(GameCurrency.award_story_loss(1).is_empty() and GameCurrency.coins == before, "training cannot award story-loss money")
	GameCurrency.set_training_session(table, false)
	check(CardDatabase.get_all_cards() == catalog and CollectionManager.collection == collection, "combat and loss rewards leave catalog and owned cards unchanged")


func _check_real_turns(camera: Camera3D) -> void:
	var node := (load("res://scenes/table/GameTable.tscn") as PackedScene).instantiate()
	var properties := {}
	for property: Dictionary in node.get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(property.usage) & PROPERTY_USAGE_STORAGE:
			properties[str(property.name)] = node.get(str(property.name))
	node.set_script(RoundTable)
	for key: String in properties:
		node.set(key, properties[key])
	var real_table := node as RoundTable
	real_table.table_camera = camera
	real_table.enemy_turn_delay = 0
	add_child(real_table)
	real_table.set_process(false)
	real_table._table_state = GameTable.TableState.PLAYING
	var card_data := CardDatabase.get_card("corpse").duplicate(true)
	card_data["is_holo"] = true
	card_data["effects"] = []
	card_data["active_effects"] = []
	check(CardData.is_shiny_source(card_data) and not CardData.has_effect(card_data, "shiny"), "Holo variant alone supplies Shiny without occupying an effect slot")
	for side: String in ["player", "enemy"]:
		var deck: Array[Dictionary] = real_table._player_deck if side == "player" else real_table._enemy_deck
		deck.append(card_data.duplicate(true))
		real_table._draw_to_slot(side, 0, false)
		var ally_data := card_data.duplicate(true)
		ally_data["is_holo"] = false
		deck.append(ally_data)
		real_table._draw_to_slot(side, 1, false)
	var source := real_table._player_slots[0]
	var attack := source.attack_value
	real_table._prepare_chick_turn()
	real_table._prepare_shiny_turn()
	await real_table._end_turn_to("enemy")
	check(source.shiny_survived_rounds == 0 and source.shiny_survived_turns == 1, "real player-to-enemy transition completes only half a round")
	await real_table._end_turn_to("player")
	for slots: Array[Card3D] in [real_table._player_slots, real_table._enemy_slots]:
		check(slots[0].shiny_survived_rounds == 1 and slots[0].attack_value == attack and slots[1].attack_value == attack + 1, "real two-turn boundary grants +1 to the ally of each Holo")
	real_table._clear_match()
	check(real_table._shiny_turn_eligible.is_empty(), "match cleanup clears Shiny eligibility")
	real_table.queue_free()
	await get_tree().process_frame
