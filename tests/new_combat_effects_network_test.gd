extends "res://tests/event_cards_network_test.gd"


func _wait_until(predicate: Callable, timeout_msec: int = 4000) -> bool:
	# Headless hub startup can pause the tree before either ENet peer connects.
	var deadline := Time.get_ticks_msec() + timeout_msec
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		get_tree().paused = false
		if guest_api != null:
			guest_api.poll()
		get_tree().get_multiplayer().poll()
		await get_tree().process_frame
	return bool(predicate.call())


func _data(identity: String, attack: int, hp: int, effects: Array = []) -> Dictionary:
	var data := _combat_card(identity)
	data["attack"] = attack
	data["defense"] = hp
	data["effects"] = effects.duplicate(true)
	data["active_effects"] = effects.duplicate(true)
	return data


func _spawn(side: String, slot: int, data: Dictionary) -> Card3D:
	var deck: Array[Dictionary] = host._player_deck if side == "player" else host._enemy_deck
	deck.append(data)
	host._draw_to_slot(side, slot, false)
	var card := host._get_card_from_slot(side, slot)
	card.attack_out_duration = 0.02
	card.attack_hit_duration = 0.01
	card.attack_return_duration = 0.02
	return card


func _check_event_rpcs() -> void:
	if not GameCurrency.save_path.begins_with("res://test-user/"):
		failures += 1
		return
	GameCurrency.set_process(false)
	CollectionManager.clear_profile_state()
	guest_id = guest_api.get_unique_id()
	NetworkManager.current_lobby_id = 99
	NetworkManager._match_in_progress = true
	NetworkManager._connected_peer_ids.assign([1, guest_id])
	NetworkManager._participants = {1: {"role": "player", "name": "Host"}, guest_id: {"role": "player", "name": "Guest"}}
	for peer_table: GameTable in [host, guest]:
		peer_table._clear_match()
		peer_table._reset_online_sync_tracking()
		peer_table._online_mode = true
		peer_table._online_is_host = peer_table == host
		peer_table._online_is_spectator = false
		peer_table._table_state = GameTable.TableState.PLAYING
		peer_table._game_over = false
		peer_table._current_turn = "player"
		peer_table._online_turn_sequence = 11
		host._local_mode = "story"
	get_tree().paused = false
	var attacker := _spawn("player", 0, _data("rage-source", 12, 40, [{"type": "eternal_rage"}]))
	var defender := _spawn("enemy", 2, _data("rage-target", 0, 5))
	_spawn("enemy", 1, _data("rage-left", 0, 20))
	_spawn("enemy", 3, _data("rage-right", 0, 20))
	host._broadcast_online_snapshot()
	check(await _wait_until(func(): return is_instance_valid(guest._player_slots[2])), "ENet reconstructs the original rage target on the guest's near row")
	await host._resolve_duel(attacker, defender, "player")
	check(await _wait_until(func(): return is_instance_valid(guest._player_slots[1]) and guest._player_slots[1].current_hp == 16 and guest._player_slots[3].current_hp == 17), "ENet mirrors both split-overflow hits without applying the effect twice")
	var sauna_data := _data("sauna-source", 0, 30, [{"type": "sauna"}])
	attacker.setup(sauna_data)
	var ally := _spawn("player", 1, _data("sauna-ally", 0, 30))
	attacker.take_damage(10)
	ally.take_damage(10)
	for index in range(5):
		host._player_deck.append(_data("reserve-%d" % index, 0, 10))
	host._broadcast_online_snapshot()
	check(await _wait_until(func(): return is_instance_valid(guest._enemy_slots[1]) and guest._enemy_slots[1].current_hp == 20), "ENet mirrors the five-card reserve and damaged sauna team")
	await host._apply_start_turn_effects("player")
	await host._wait_for_pending_online_blood()
	host._broadcast_online_snapshot()
	check(await _wait_until(func(): return guest._enemy_slots[0].current_hp == 22 and guest._enemy_slots[1].current_hp == 22), "ENet mirrors deck-based sauna healing on both allied cards")
	var insured := _spawn("enemy", 0, _data("insured-guest", 0, 7, [{"type": "insurance"}]))
	host._apply_guarded_damage(insured, 2, attacker)
	host._broadcast_online_snapshot()
	check(await _wait_until(func(): return is_instance_valid(guest._player_slots[0]) and guest._player_slots[0].insurance_hits == 1), "ENet preserves the guest card's collected hit count")
	var before := GameCurrency.coins
	host._apply_guarded_damage(insured, 2, attacker)
	host._apply_guarded_damage(insured, 20, attacker)
	host._award_event_for_death(insured)
	host._award_event_for_death(insured)
	check(GameCurrency.coins == before, "a guest insurance death never pays the host wallet")
	host._remove_dead_card(insured, false, attacker.global_position, false)
	host._broadcast_online_snapshot()
	check(await _wait_until(func(): return GameCurrency.coins == before + 3.0), "ENet pays the three-hit entitlement to the guest wallet")
	host._broadcast_online_snapshot()
	host._broadcast_online_snapshot()
	await get_tree().create_timer(0.15).timeout
	check(GameCurrency.coins == before + 3.0 and guest._insurance_paid_total == 3, "duplicate reliable snapshots cannot pay insurance twice")
	check(host._insurance_paid_total == 0 and host._insurance_reward_totals["enemy"] == 3, "authority retains separate fighter entitlements")
	host._clear_match()
	guest._clear_match()
	print("NEW_COMBAT_EFFECTS_NETWORK_CHECKS: " + ("PASS" if failures == 0 else "FAIL"))
