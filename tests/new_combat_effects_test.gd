extends "res://tests/combat_effect_audit_test.gd"


func _run() -> void:
	if not GameCurrency.save_path.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	AudioServer.set_bus_mute(0, true)
	GameCurrency.set_process(false)
	CollectionManager.clear_profile_state()
	GameCurrency.reset_progression()
	var catalog := CardDatabase.get_all_cards().duplicate(true)
	var collection := CollectionManager.collection.duplicate(true)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 6, 5)
	camera.look_at(Vector3.ZERO)
	table = _make_table(camera)
	mirror = _make_table(camera)
	await get_tree().process_frame
	_check_metadata()
	for side: String in ["player", "enemy"]:
		await _check_new_effect_smoke(side)
		await _check_rage_edges(side)
		await _check_sauna_edges(side)
		await _check_insurance_edges(side)
	_check_insurance_roles_and_retry()
	_check_insurance_snapshots()
	check(CardDatabase.get_all_cards() == catalog and CollectionManager.collection == collection, "effects never modify catalog or permanent collection cards")
	await _drain_death_animations()
	for finished: AuditTable in [table, mirror]:
		finished._online_mode = false
		finished._clear_match()
		finished.queue_free()
	table = null
	mirror = null
	camera.queue_free()
	await get_tree().create_timer(1.0).timeout
	_finish.call_deferred()


func _finish() -> void:
	print("NEW_COMBAT_EFFECTS_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _check_metadata() -> void:
	for type: String in ["eternal_rage", "sauna", "insurance"]:
		var effect := EffectDatabase.get_effect(type)
		check(not effect.is_empty() and EffectDatabase.get_rollable_effects().any(func(entry: Dictionary) -> bool: return entry["type"] == type), type + " is catalogued and rollable")
		var image := "eternalRage" if type == "eternal_rage" else type
		check(EffectPresentation.get_icon_path(effect) == "res://assets/effects/%s.png" % image, type + " uses the supplied icon")
		for locale: String in ["en", "de", "es", "fr", "pl"]:
			Localization.set_locale(locale)
			var description := EffectPresentation.get_description(effect)
			check(not description.is_empty() and (locale == "en" or description != effect["description"]), type + " has a translated rule in " + locale)
	Localization.set_locale("de")


func _reserve(side: String, count: int) -> void:
	var deck: Array[Dictionary] = table._player_deck if side == "player" else table._enemy_deck
	deck.clear()
	for index in range(count):
		deck.append(CardDatabase.get_card("corpse").duplicate(true))


func _check_rage_edges(side: String) -> void:
	for protection: String in ["none", "shield_first_hit", "last_stand", "grave_return", "armor"]:
		_reset()
		var attacker := _spawn(side, 0, 12, 50, [{"type": "eternal_rage"}])
		var effects: Array = [] if protection == "none" else [{"type": protection, "value": 0.5}]
		var target := _spawn(_opponent(side), 0, 0, 5, effects)
		var neighbor := _spawn(_opponent(side), 1, 0, 30)
		await table._resolve_duel(attacker, target, side)
		var expected := 23 if protection == "none" else (29 if protection == "armor" else 30)
		check(neighbor.current_hp == expected, side + " overflow uses actual post-armor lethal damage and respects " + protection)
	_reset()
	var attacker := _spawn(side, 0, 12, 50, [{"type": "eternal_rage"}])
	var center := _spawn(_opponent(side), 2, 0, 5)
	var left := _spawn(_opponent(side), 1, 0, 20, [{"type": "armor", "value": 0.5}])
	var right := _spawn(_opponent(side), 3, 0, 20, [{"type": "shield_first_hit"}])
	var far := _spawn(_opponent(side), 0, 0, 20)
	await table._resolve_duel(attacker, center, side)
	check(left.current_hp == 18 and right.current_hp == 20 and far.current_hp == 20, side + " spill respects neighbor defenses and adjacency")
	_reset()
	attacker = _spawn(side, 0, 12, 50, [{"type": "eternal_rage"}])
	center = _spawn(_opponent(side), 2, 0, 5)
	_spawn(_opponent(side), 1, 0, 2)
	right = _spawn(_opponent(side), 3, 0, 20)
	far = _spawn(_opponent(side), 0, 0, 20)
	_reserve(_opponent(side), 2)
	await table._resolve_duel(attacker, center, side)
	check(far.current_hp == 18 and right.current_hp == 17, side + " further kills carry only their remaining excess outward")
	var slots: Array[Card3D] = table._enemy_slots if side == "player" else table._player_slots
	check(is_instance_valid(slots[2]) and slots[2].current_hp == slots[2].max_hp, side + " replacements never receive the original kill's overflow")
	_reset()
	attacker = _spawn(side, 2, 1, 3)
	left = _spawn(side, 1, 0, 20)
	right = _spawn(side, 3, 0, 20)
	var defender := _spawn(_opponent(side), 0, 10, 50, [{"type": "eternal_rage"}])
	await table._resolve_duel(attacker, defender, side)
	check(left.current_hp == 16 and right.current_hp == 17, side + " lethal counterattacks also transfer their seven excess damage")
	_reset()
	attacker = _spawn(side, 0, 12, 2, [{"type": "eternal_rage"}])
	center = _spawn(_opponent(side), 2, 3, 5)
	left = _spawn(_opponent(side), 1, 0, 20)
	right = _spawn(_opponent(side), 3, 0, 20)
	await table._resolve_duel(attacker, center, side)
	check(left.current_hp == 16 and right.current_hp == 17, side + " completed overkill still transfers after its source dies to the counter")
	_reset()
	attacker = _spawn(side, 0, 12, 50, [{"type": "eternal_rage"}, {"type": "cleave", "side_damage": 0.5}])
	center = _spawn(_opponent(side), 2, 0, 30)
	_spawn(_opponent(side), 1, 0, 2)
	right = _spawn(_opponent(side), 3, 0, 20)
	far = _spawn(_opponent(side), 0, 0, 20)
	await table._resolve_duel(attacker, center, side)
	check(far.current_hp == 18 and center.current_hp == 16 and right.current_hp == 14, side + " cleave kills conserve and transfer their own excess")


func _check_sauna_edges(side: String) -> void:
	_reset()
	var sauna := _spawn(side, 0, 0, 30, [{"type": "sauna"}])
	var ally := _spawn(side, 1, 0, 30)
	var enemy := _spawn(_opponent(side), 0, 0, 30)
	_reserve(_opponent(side), 20)
	for remaining: int in [0, 1, 2, 5, 8]:
		sauna.current_hp = 10
		ally.current_hp = 10
		enemy.current_hp = 10
		_reserve(side, remaining)
		await table._apply_start_turn_effects(side)
		var heal := floori(remaining / 2.0)
		check(sauna.current_hp == 10 + heal and ally.current_hp == 10 + heal and enemy.current_hp == 10, side + " sauna uses only its own current reserve of %d cards" % remaining)
	var second := _spawn(side, 2, 0, 30, [{"type": "sauna"}])
	second.current_hp = 10
	ally.current_hp = 29
	_reserve(side, 6)
	await table._apply_start_turn_effects(side)
	check(second.current_hp == 16 and ally.current_hp == 30, side + " multiple saunas add their healing without overhealing")
	ally.eternal_suffering_damage = 1
	ally.current_hp = 10
	await table._apply_start_turn_effects(side)
	check(ally.current_hp == 15 and ally.eternal_suffering_damage == 3, side + " sauna heals before periodic damage and does not cleanse Eternal Suffering")
	second.take_damage(999)
	await table._apply_start_turn_effects(side)
	check(second.is_dead(), side + " sauna never revives a dead ally")


func _check_insurance_edges(side: String) -> void:
	_reset()
	var insured := _spawn(side, 0, 0, 9, [{"type": "insurance"}, {"type": "shield_first_hit"}])
	_spawn(side, 4, 0, 50)
	var before := GameCurrency.coins
	table._apply_guarded_damage(insured, 4, null)
	check(insured.insurance_hits == 0, side + " insurance does not count a fully blocked hit")
	table._apply_guarded_damage(insured, 4, null)
	CombatResolver.apply_damage_with_survival(insured, 1)
	check(insured.insurance_hits == 1, side + " periodic damage does not add a hit")
	var state := insured.get_network_state()
	insured.apply_network_state(state)
	insured.apply_network_state(state)
	check(insured.insurance_hits == 1, side + " snapshots preserve the hit counter without incrementing it")
	var stolen := insured.export_event_deck_card()
	insured.setup(stolen)
	check(insured.insurance_hits == 1, side + " stolen cards retain their collected hits")
	table._apply_guarded_damage(insured, 99, null)
	table._award_event_for_death(insured)
	table._award_event_for_death(insured)
	check(insured.insurance_hits == 2 and is_equal_approx(GameCurrency.coins, before + (2.0 if side == "player" else 0.0)), side + " lethal overkill counts once and pays only its owner once")
	insured.setup(insured.card_data.duplicate(true))
	check(insured.insurance_hits == 0 and not insured.has_meta("insurance_death_awarded"), side + " a fresh battle resets the hit counter and death receipt")
	_reset()
	insured = _spawn(side, 0, 0, 5, [{"type": "insurance"}, {"type": "grave_return"}])
	_spawn(side, 4, 0, 50)
	before = GameCurrency.coins
	table._apply_guarded_damage(insured, 20, null)
	table._award_event_for_death(insured)
	check(insured.insurance_hits == 1 and not insured.is_dead() and GameCurrency.coins == before, side + " a survival save is not an insurance payout")
	table._apply_guarded_damage(insured, 20, null)
	table._award_event_for_death(insured)
	check(insured.insurance_hits == 2 and is_equal_approx(GameCurrency.coins, before + (2.0 if side == "player" else 0.0)), side + " hits accumulate across resurrection until actual death")
	_reset()
	insured = _spawn(side, 0, 0, 5, [{"type": "insurance"}])
	_spawn(side, 4, 0, 50)
	var attacker := _spawn(_opponent(side), 0, 2, 50, [{"type": "triple_strike", "hits": 3}])
	before = GameCurrency.coins
	await table._resolve_duel(attacker, insured, _opponent(side))
	check(is_equal_approx(GameCurrency.coins, before + (3.0 if side == "player" else 0.0)), side + " a real triple strike records and pays all three hits")
	_reset()
	insured = _spawn(side, 0, 0, 5, [{"type": "insurance"}])
	_spawn(side, 4, 0, 50)
	table._apply_guarded_damage(insured, 1, null)
	insured.apply_poison(99, 1)
	before = GameCurrency.coins
	await table._apply_start_turn_effects(side)
	check(is_equal_approx(GameCurrency.coins, before + (1.0 if side == "player" else 0.0)), side + " poison death pays prior hits without counting the poison tick")


func _check_insurance_roles_and_retry() -> void:
	_reset()
	var insured := _spawn("player", 0, 0, 2, [{"type": "insurance"}])
	table._apply_guarded_damage(insured, 2, null)
	var path := GameCurrency.save_path
	var before := GameCurrency.coins
	GameCurrency.save_path = "res://test-user/missing-insurance-directory/currency.cfg"
	table._award_event_for_death(insured)
	check(GameCurrency.coins == before and table._insurance_paid_total == 0, "failed insurance save rolls back coins and the local claim receipt")
	GameCurrency.save_path = path
	table._claim_insurance_rewards()
	table._claim_insurance_rewards()
	check(GameCurrency.coins == before + 1.0, "insurance retries an unpaid entitlement once without duplicating it")
	for role: String in ["host", "guest", "spectator", "training"]:
		_reset()
		table._online_mode = role != "training"
		table._online_is_host = role == "host"
		table._online_is_spectator = role == "spectator"
		table._local_mode = "training" if role == "training" else "story"
		table._insurance_reward_totals = {"player": 5, "enemy": 3}
		before = GameCurrency.coins
		table._claim_insurance_rewards()
		table._claim_insurance_rewards()
		var expected := 5 if role == "host" else (3 if role == "guest" else 0)
		check(GameCurrency.coins == before + expected, role + " claims only its own insurance entitlement once")
	table._online_mode = false
	table._online_is_spectator = false
	table._local_mode = "story"


func _check_insurance_snapshots() -> void:
	_reset()
	var insured := _spawn("enemy", 0, 0, 7, [{"type": "insurance"}])
	_spawn("enemy", 4, 0, 20)
	_spawn("player", 0, 0, 20)
	table._apply_guarded_damage(insured, 2, null)
	table._online_turn_sequence = 11
	NetworkManager.current_lobby_id = 99
	NetworkManager._match_in_progress = true
	NetworkManager._connected_peer_ids.assign([1, 2])
	NetworkManager._participants = {1: {"role": "player", "name": "Host"}, 2: {"role": "player", "name": "Guest"}}
	mirror._clear_match()
	mirror._reset_online_sync_tracking()
	mirror._online_mode = true
	mirror._online_is_host = false
	mirror._online_is_spectator = false
	mirror._online_turn_sequence = 11
	var before := GameCurrency.coins
	var older := table._build_online_snapshot()
	mirror._apply_online_state_now(older)
	check(mirror._player_slots[0].insurance_hits == 1 and GameCurrency.coins == before, "real fighter snapshot preserves hit count without an early payout")
	table._apply_guarded_damage(insured, 2, null)
	table._apply_guarded_damage(insured, 20, null)
	table._award_event_for_death(insured)
	check(GameCurrency.coins == before, "canonical guest death cannot pay the authority's local wallet")
	var snapshot := table._build_online_snapshot()
	mirror._apply_online_state_now(snapshot)
	mirror._apply_online_state_now(snapshot)
	check(GameCurrency.coins == before + 3.0 and mirror._insurance_paid_total == 3, "actual repeated fighter snapshots claim the three-hit reward exactly once")
	older["turn_sequence"] = 10
	mirror._apply_online_state_now(older)
	check(GameCurrency.coins == before + 3.0 and mirror._player_slots[0] == null, "stale snapshots cannot resurrect the insured card or duplicate its reward")
	var second := _spawn("enemy", 1, 0, 1, [{"type": "insurance"}])
	table._apply_guarded_damage(second, 1, null)
	table._award_event_for_death(second)
	mirror._online_is_spectator = true
	mirror._apply_online_state_now(table._build_online_snapshot())
	check(GameCurrency.coins == before + 3.0, "actual spectator snapshot never claims either fighter's money")
	mirror._online_mode = false
	mirror._online_is_spectator = false
	NetworkManager.current_lobby_id = 0
	NetworkManager._match_in_progress = false
	NetworkManager._connected_peer_ids.clear()
	NetworkManager._participants.clear()
