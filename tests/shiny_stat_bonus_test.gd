extends "res://tests/combat_effect_audit_test.gd"

const CARD := preload("res://scenes/table/Card3D.tscn")


func _run() -> void:
	if not GameCurrency.save_path.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	GameCurrency.set_process(false)
	AudioServer.set_bus_mute(0, true)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 0, 4)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.3
	camera.make_current()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("181319")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.9
	get_world_3d().environment = environment
	table = _make_table(camera)
	mirror = _make_table(camera)
	await get_tree().process_frame
	for side: String in ["player", "enemy"]:
		_check_round_feedback(side)
	_check_snapshot_feedback()
	_check_mirrored_source_death()
	_check_source_survival()
	await _check_visibility_and_lifetime()
	await _capture_examples()
	await _capture_table_view()
	await _drain_death_animations()
	for finished: AuditTable in [table, mirror]:
		finished._clear_match()
		finished.queue_free()
	table = null
	mirror = null
	await get_tree().create_timer(0.2).timeout
	_finish.call_deferred()


func _finish() -> void:
	print("SHINY_STAT_BONUS_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _text(fx: Variant, row: int) -> String:
	var result := ""
	for glyph: Label3D in fx.glyph_rows[row]:
		result += glyph.text
	return result


func _complete_round() -> void:
	for turn in range(2):
		table._prepare_shiny_turn()
		table._advance_shiny_rounds()


func _check_round_feedback(side: String) -> void:
	_reset()
	var source := _spawn(side, 0, 2, 30, [{"type": "shiny"}])
	var ally := _spawn(side, 1, 4, 40)
	var enemy := _spawn(_opponent(side), 0, 0, 50)
	ally.take_damage(5)
	_complete_round()
	check(source._shiny_stat_bonus == null and source.shiny_boost_sequence == 0, side + " the source has no rainbow label from its own grant")
	var fx: Variant = ally._shiny_stat_bonus
	check(is_instance_valid(fx) and _text(fx, 0) == "+1" and _text(fx, 1) == "+1", side + " completed Shiny round displays +1 at both ally values")
	check(fx.anchors[0].get_parent() == ally.attack_label and fx.anchors[1].get_parent() == ally.defense_label, side + " bonuses follow the two printed stat labels")
	check(fx.glyph_rows[0][0].font_size < ally.attack_label.font_size, side + " bonus typography is smaller than the stat")
	check(enemy._shiny_stat_bonus == null and ally.current_hp == 36 and ally.attack_value == 5, side + " feedback accompanies real gains and excludes opponents")
	check(table._damage_numbers.is_empty() and table._poison_syringes.is_empty(), side + " Shiny uses stat feedback without an unrelated healing popup or syringe")
	check(ally.attack_label.text == "4" and ally.defense_label.text == "35", side + " first grant leaves both ordinary stat labels unchanged")
	_complete_round()
	check(ally.attack_label.text == "4" and ally.defense_label.text == "35", side + " later grants stay out of the ordinary stat labels")
	check(_text(ally._shiny_stat_bonus, 0) == "+2" and _text(ally._shiny_stat_bonus, 1) == "+2" and ally.shiny_boost_sequence == 2, side + " next round replaces both bonuses with the actual +2 grant")
	var second := _spawn(side, 2, 1, 20, [{"type": "shiny"}])
	_complete_round()
	check(_text(fx, 0) == "+4" and ally.shiny_last_boost == 4, side + " an ordinary ally receives both simultaneous grants")
	check(_text(source._shiny_stat_bonus, 0) == "+1" and source.attack_value == 3 and source.max_hp == 31, side + " the older Holo receives only the younger Holo grant")
	check(_text(second._shiny_stat_bonus, 1) == "+3" and second.attack_value == 4 and second.max_hp == 23, side + " the younger Holo receives only the older Holo grant")
	fx._process(60.0)
	check(fx._active and fx.anchors[0].visible and fx.anchors[1].visible and fx.glyph_rows[0][0].modulate.a == 1.0, side + " both bonuses remain fully visible after sixty seconds")
	var stats := [ally.attack_value, ally.max_hp, ally.current_hp]
	source.take_damage(999)
	table._award_event_for_death(source)
	check(_text(fx, 0) == "+1" and _text(fx, 1) == "+1" and fx._active, side + " source death removes only its contribution while the other Shiny stays active")
	check([ally.attack_value, ally.max_hp, ally.current_hp] == stats, side + " hiding a dead source's display preserves earned combat stats")
	second.take_damage(999)
	table._award_event_for_death(second)
	check(not fx._active and not fx.anchors[0].visible and not fx.anchors[1].visible and ally.shiny_display_bonus == 0, side + " last Shiny source death clears both permanent displays")


func _check_snapshot_feedback() -> void:
	_reset()
	var source := _spawn("player", 0, 4, 30)
	var remote := _spawn("enemy", 0, 4, 30)
	var base := source.card_data.duplicate(true)
	remote.setup(base)
	source.apply_shiny_boost(1)
	var state := source.get_network_state()
	remote.apply_network_state(state)
	var fx: Variant = remote._shiny_stat_bonus
	check(is_instance_valid(fx) and _text(fx, 0) == "+1" and _text(fx, 1) == "+1", "existing mirrored card animates the authoritative new grant")
	fx.set_process(false)
	fx._elapsed = 0.4
	fx._animate(0.4)
	remote.apply_network_state(state)
	remote.apply_network_state(state)
	check(remote._shiny_stat_bonus == fx and is_equal_approx(fx._elapsed, 0.4), "duplicate snapshots preserve the running bonus without restarting it")
	source.apply_shiny_boost(2)
	remote.apply_network_state(source.get_network_state())
	check(remote._shiny_stat_bonus == fx and fx._elapsed == 0.0 and _text(fx, 0) == "+2", "a newer grant restarts the reused display with its exact amount")
	var late := CARD.instantiate() as Card3D
	add_child(late)
	late.apply_network_state(source.get_network_state())
	check(is_instance_valid(late._shiny_stat_bonus) and late._shiny_stat_bonus._active and _text(late._shiny_stat_bonus, 0) == "+2" and late.attack_value == 7, "initial snapshots immediately show the persistent bonus beside the restored stats")
	remote.setup(source.export_event_deck_card())
	check(fx._active and remote.shiny_boost_sequence == 2 and remote.attack_value == 7, "restored battle instances retain the visible bonus without duplicating stats")
	remote.setup(base)
	check(not fx._active and remote.shiny_boost_sequence == 0 and remote.shiny_last_boost == 0, "fresh setup clears both the display and its receipt")
	late.queue_free()


func _check_mirrored_source_death() -> void:
	_reset()
	var source := _spawn("player", 0, 2, 30, [{"type": "shiny"}])
	var ally := _spawn("player", 1, 4, 40)
	_complete_round()
	mirror._clear_match()
	mirror._reconcile_online_slots("player", table._serialize_online_slots(table._player_slots), false)
	mirror._refresh_shiny_stat_bonuses()
	var mirrored := mirror._player_slots[1]
	check(mirrored.shiny_bonus_sources == ally.shiny_bonus_sources and mirrored._shiny_stat_bonus._active, "first reconciled board retains source ownership and shows the persistent label")
	source.take_damage(999)
	table._award_event_for_death(source)
	mirror._reconcile_online_slots("player", table._serialize_online_slots(table._player_slots), false)
	mirror._refresh_shiny_stat_bonuses()
	check(mirror._player_slots[1] == mirrored and not mirrored._shiny_stat_bonus._active and mirrored.attack_value == ally.attack_value, "source-death snapshot clears the existing recipient label without a new grant or stat rollback")


func _check_source_survival() -> void:
	_reset()
	var source := _spawn("player", 0, 2, 3, [{"type": "shiny"}, {"type": "grave_return"}])
	var ally := _spawn("player", 1, 4, 30)
	_complete_round()
	CombatResolver.apply_incoming_damage(source, 99)
	table._refresh_shiny_stat_bonuses()
	check(not source.is_dead() and ally._shiny_stat_bonus._active, "Grave Return saves the source without prematurely clearing its team's display")
	CombatResolver.apply_incoming_damage(source, 99)
	table._award_event_for_death(source)
	check(not ally._shiny_stat_bonus._active, "the source's actual death clears the display after its survival charge is spent")


func _check_visibility_and_lifetime() -> void:
	_reset()
	var card := _spawn("player", 0, 8, 40, [{"type": "swarm_power"}])
	SettingsManager.set_damage_numbers_enabled(false)
	card.apply_shiny_boost(2)
	var fx: Variant = card._shiny_stat_bonus
	fx.set_process(false)
	check(fx.anchors[0].visible and fx.anchors[1].visible, "stat grants remain visible when ordinary damage numbers are disabled")
	card.set_swarm_multiplier(3)
	fx._animate(0.2)
	check(fx.anchors[0].position.x > card.swarm_multiplier_label.position.x, "attack bonus leaves space for the Swarm multiplier")
	check(fx.anchors[1].position.x < 0, "HP bonus sits beside the HP value inside the card's right edge")
	var before := card.get_network_state()
	var glyph: Label3D = fx.glyph_rows[0][0]
	var color := glyph.modulate
	fx._animate(0.45)
	check(glyph.modulate != color and glyph.modulate != fx.glyph_rows[0][1].modulate, "rainbow colors move over time and vary across the glyphs")
	fx._animate(1.1)
	check(glyph.modulate.a == 1.0 and not glyph.no_depth_test, "persistent rainbow bonus uses depth testing so real objects can occlude it")
	check(card.get_network_state() == before, "bonus animation never changes gameplay state")
	card.set_stats_hidden(true)
	check(not fx.anchors[0].visible and not fx.anchors[1].visible, "hidden stats conceal both rainbow bonuses immediately")
	fx._process(2.0)
	card.set_stats_hidden(false)
	check(fx._active and fx.anchors[0].visible and fx.anchors[1].visible, "living-source feedback reappears when hidden stats return and never times out")
	card.apply_shiny_boost(123)
	check(_text(fx, 0) == "+123" and _text(fx, 1) == "+123", "larger grants keep their complete numeric amount")
	card.apply_shiny_boost(1)
	await get_tree().process_frame
	check(fx.anchors[0].get_child_count() == 2 and fx.anchors[1].get_child_count() == 2, "repeated grants reuse the display and retire surplus glyphs")
	card.begin_death_dissolve()
	check(not fx._active and not fx.anchors[0].visible and not fx.anchors[1].visible, "death presentation clears the stat feedback")
	SettingsManager.set_damage_numbers_enabled(true)


func _capture_examples() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cards: Array[Card3D] = []
	for index in range(3):
		var card := CARD.instantiate() as Card3D
		add_child(card)
		var data := CardDatabase.get_card("corpse").duplicate(true)
		data.merge({"name": "SHINY +%d" % [1, 2, 12][index], "attack": 8, "defense": 35, "animated": false, "effects": [], "active_effects": []}, true)
		card.setup(data)
		card.description_label.skip()
		card.position.x = (index - 1) * 1.1
		card.apply_shiny_boost([1, 2, 12][index])
		card._shiny_stat_bonus.set_process(false)
		card._shiny_stat_bonus._animate(0.18)
		cards.append(card)
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png("res://shiny-stat-bonuses.png") == OK, "saved rendered +1, +2 and +12 stat feedback")
	for card: Card3D in cards:
		card._shiny_stat_bonus._animate(0.58)
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png("res://shiny-stat-bonuses-rainbow.png") == OK, "saved the changing rainbow palette")
	for card: Card3D in cards:
		card.queue_free()


func _capture_table_view() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().process_frame
	_reset()
	table.show()
	table.get_node("MenuRoot").hide()
	var camera := table.table_camera
	# The audit subclass swaps scripts before entering the tree; rebind the
	# scene's exported NodePath for the real camera-pose check.
	table.match_camera_marker = table.get_node("MatchCameraMarker") as Marker3D
	if table._camera_tween != null:
		table._camera_tween.kill()
		table._camera_tween = null
	# The hidden mirror fixture shares this camera and has its own menu tween.
	if mirror._camera_tween != null:
		mirror._camera_tween.kill()
		mirror._camera_tween = null
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = table._camera_base_fov
	var battle_pose := table._get_match_camera_transform()
	camera.global_transform = battle_pose
	var source := _spawn("player", 0, 4, 25, [{"type": "shiny"}])
	for slot in range(1, 5):
		_spawn("player", slot, 4 + slot, 25 + slot, [{"type": "insurance"}] if slot == 1 else [])
	for slot in range(5):
		_spawn("enemy", slot, 4 + slot, 25 + slot)
	_complete_round()
	_complete_round()
	for hit in range(3):
		CombatResolver.apply_incoming_damage(table._player_slots[1], 1)
	table.set_process(true)
	# Real elapsed time exceeds the old popup lifetime, at the actual battle
	# camera pose and the real tabletop card orientations.
	await get_tree().create_timer(3.0).timeout
	check(camera.global_transform.is_equal_approx(battle_pose) and camera.global_basis.z.dot(Vector3.UP) > 0.8, "table capture retains the actual downward battle-camera pose")
	check(source._shiny_stat_bonus == null, "real table shows no bonus on the sole Holo source")
	for slot in range(1, 5):
		var card := table._player_slots[slot]
		check(card._shiny_stat_bonus._active and card._shiny_stat_bonus.anchors[0].is_visible_in_tree() and card._shiny_stat_bonus.anchors[1].is_visible_in_tree(), "real table keeps both +2 labels visible after three seconds")
		check(not camera.is_position_behind(card._shiny_stat_bonus.anchors[0].global_position) and get_viewport().get_visible_rect().has_point(camera.unproject_position(card._shiny_stat_bonus.anchors[0].global_position)), "real table places the stat bonus inside the visible camera frame")
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png("res://shiny-table-persistent.png") == OK, "saved persistent bonuses from the real battle camera")
	source.take_damage(999)
	table._remove_dead_card(source, false, Vector3.ZERO, false)
	for slot in range(1, 5):
		check(not table._player_slots[slot]._shiny_stat_bonus._active, "real table removes the dead Shiny source's label on ally %d" % slot)
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png("res://shiny-table-source-dead.png") == OK, "saved the table after its Shiny source died")
	table.set_process(false)
