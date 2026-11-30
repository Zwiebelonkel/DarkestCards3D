extends "res://tests/card_combat_indicators_test.gd"


func _badge(card: Card3D, type: String) -> Node3D:
	return card.get_node_or_null("CombatIndicators/" + type.to_pascal_case()) as Node3D


func _run() -> void:
	if not GameCurrency.save_path.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	AudioServer.set_bus_mute(0, true)
	GameCurrency.set_process(false)
	_setup_view()
	var insured := _card("INSURANCE", [{"type": "insurance"}, {"type": "shield_first_hit"}], -0.55)
	var plain := _card("PLAIN", [], 0.55)
	var base := insured.card_data.duplicate(true)
	check(insured.get_node_or_null("CombatIndicators/Insurance") == null, "collection-style card previews have no insurance counter seal")
	insured.set_combat_context(true)
	var badge := _badge(insured, "insurance")
	var count := badge.get_node("Count") as Label3D
	check(badge.visible and count.visible and count.text == "0", "Insurance has a visible seal and zero hit counter immediately on setup")
	check(plain.get_node_or_null("CombatIndicators/Insurance") == null, "ordinary cards never acquire the insurance badge")
	var icon := badge.get_node("Icon") as MeshInstance3D
	check((icon.material_override as ShaderMaterial).get_shader_parameter("icon_texture").resource_path == "res://assets/effects/insurance.png", "badge uses the supplied Insurance artwork")
	CombatResolver.apply_incoming_damage(insured, 0)
	CombatResolver.apply_incoming_damage(insured, 5)
	check(count.text == "0" and insured.insurance_hits == 0, "zero damage and a shielded attack leave the displayed hit counter at zero")
	CombatResolver.apply_incoming_damage(insured, 5)
	check(count.text == "1" and insured.insurance_hits == 1, "first actual hit immediately updates the seal to one")
	CombatResolver.apply_damage_with_survival(insured, 1)
	check(count.text == "1", "periodic damage does not increase the hit seal")
	CombatResolver.apply_incoming_damage(insured, 1)
	CombatResolver.apply_incoming_damage(insured, 1)
	check(count.text == "3", "each further damaging strike increments the live counter")
	insured.set_combat_context(false)
	check(not badge.visible and insured.insurance_hits == 3, "leaving combat hides the seal without changing the hit count")
	insured.set_combat_context(true)
	check(badge.visible and count.text == "3", "combat context restores the existing counter")
	var snapshot := insured.get_network_state()
	insured.apply_network_state(snapshot)
	insured.apply_network_state(snapshot)
	check(_badge(insured, "insurance") == badge and count.text == "3", "duplicate network states retain the same seal and exact counter")
	insured.set_stats_hidden(true)
	check(not badge.is_visible_in_tree(), "hidden card values also conceal the Insurance counter")
	insured.set_stats_hidden(false)
	check(badge.is_visible_in_tree() and count.text == "3", "revealing the card restores its existing counter")
	plain.set_combat_context(true)
	plain.setup(insured.export_event_deck_card())
	check(_badge(plain, "insurance").get_node("Count").text == "3", "stolen battle instances retain the three-hit seal")
	plain.setup(base)
	check(_badge(plain, "insurance").get_node("Count").text == "0", "fresh setup resets the seal to zero")
	insured.apply_poison(1, 3)
	insured.stun_next_attack()
	insured.apply_curse(2)
	insured.apply_eternal_suffering()
	var positions := {}
	for type: String in ["poison", "stun", "curse", "eternal_suffering", "insurance"]:
		var status := _badge(insured, type)
		positions[status.position] = true
		check(status.visible and absf(status.position.x) < 0.33, "five simultaneous seals stay inside the card: " + type)
	check(positions.size() == 5, "Insurance gets its own position without covering another status seal")
	# Render both the familiar status row and a larger, independently counted value.
	plain.max_hp = 100
	plain.current_hp = 100
	plain.consume_first_hit_shield()
	for index in range(12):
		CombatResolver.apply_incoming_damage(plain, 1)
	check(_badge(plain, "insurance").get_node("Count").text == "12", "multi-digit counts show the complete number of hits")
	await get_tree().create_timer(0.3).timeout
	await _capture("insurance-hit-counter")
	insured.begin_death_dissolve()
	check(not badge.is_visible_in_tree(), "confirmed death retires the Insurance seal with the other statuses")
	for card: Card3D in cards:
		card.queue_free()
	cards.clear()
	await get_tree().create_timer(0.3).timeout
	print("INSURANCE_BADGE_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)
