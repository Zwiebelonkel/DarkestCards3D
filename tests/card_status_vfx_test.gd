extends Node3D

const CARD := preload("res://scenes/table/Card3D.tscn")
var checks := 0
var failures := 0
var cards: Array[Card3D] = []


func _ready() -> void:
	_run.call_deferred()


func check(condition: bool, description: String) -> void:
	checks += 1
	print(("PASS: " if condition else "FAIL: ") + description)
	if not condition:
		failures += 1


func _run() -> void:
	if not str(CollectionManager.SAVE_PATH).begins_with("res://test-user/"):
		push_error("Use an isolated match-feature fixture.")
		get_tree().quit(1)
		return
	AudioServer.set_bus_mute(0, true)
	GameCurrency.set_process(false)
	var target := _card("target", true)
	var untouched := _card("untouched")
	var body := target.card_model.get_node("Cube") as MeshInstance3D
	var holo_material := body.get_active_material(1)
	var holo_pass := target._card_material.next_pass
	target.show_blood_hit(0.7)
	var blood_material := body.material_overlay
	target.apply_poison(3, 2)
	var vfx := target._status_vfx
	check(vfx != null and vfx._poison_meshes.size() == 2, "poison covers the card body and separate artwork")
	check(untouched._status_vfx == null, "poison never allocates effects on another card")
	check(body.material_overlay == blood_material and body.get_active_material(1) == holo_material and target._card_material.next_pass == holo_pass, "poison preserves blood and both Holo materials")
	await vfx._poison_tween.finished
	check(is_equal_approx(vfx._poison_strength, 1.0), "poison fades in to full strength")
	var material := vfx._poison_materials[0] as ShaderMaterial
	check(material.shader == vfx.POISON_SHADER and material.get_shader_parameter("exclude_artwork") == true, "provided poison shader excludes the body under the artwork")
	check((vfx._poison_materials[1] as ShaderMaterial).get_shader_parameter("card_space_transform") == vfx._poison_meshes[1].transform, "both poison passes use shared card coordinates")
	target.tick_poison()
	check(vfx._poison_active, "poison remains visible while turns remain")
	target.tick_poison()
	check(not vfx._poison_active, "the final poison tick starts its exit")
	target.apply_poison(3, 3)
	await vfx._poison_tween.finished
	check(vfx._poison_active and vfx._poison_meshes[0].visible and is_equal_approx(vfx._poison_strength, 1.0), "reapplication cancels the old poison exit")
	target.apply_poison(0, 0)
	await vfx._poison_tween.finished
	check(not vfx._poison_meshes[0].visible and not vfx._poison_meshes[1].visible, "cleansing detaches all poison rendering")
	target.apply_curse(0)
	check(vfx._curse_mesh == null, "invalid curse values start no circle")
	target.apply_curse(2)
	check(vfx._curse_mesh.visible and vfx._curse_material.shader == vfx.CURSE_SHADER, "a real curse plays the provided circle shader")
	check(vfx._curse_mesh.position.z < target.card_image.position.z and vfx._curse_mesh.mesh.size.x > 1.2, "curse circle lies under and extends beyond the card")
	var tween := vfx._curse_tween as Tween
	var snapshot := target.get_network_state()
	target.apply_network_state(snapshot)
	target.apply_network_state(snapshot)
	check(vfx._curse_tween == tween, "duplicate local snapshots never replay the curse")
	var replica := _card("replica")
	replica.apply_network_state(snapshot)
	check(replica._status_vfx == null, "joining an already cursed card does not replay the cast")
	target.apply_curse(2)
	replica.apply_network_state(target.get_network_state())
	check(replica._status_vfx._curse_mesh.visible, "a new remote curse plays once")
	var remote_tween := replica._status_vfx._curse_tween as Tween
	replica.apply_network_state(target.get_network_state())
	check(replica._status_vfx._curse_tween == remote_tween, "repeated remote snapshots preserve the one-shot animation")
	target.attack_value = 0
	target.apply_curse(2)
	replica.apply_network_state(target.get_network_state())
	check(replica._status_vfx._curse_tween != remote_tween and replica.attack_value == 0, "a new curse at zero attack still animates remotely")
	await vfx._curse_tween.finished
	if replica._status_vfx._curse_tween.is_running():
		await replica._status_vfx._curse_tween.finished
	check(not vfx._curse_mesh.visible and not replica._status_vfx._curse_mesh.visible, "curse circles disappear automatically after one play")
	check(target._curse_penalty == 4, "finishing the circle preserves the permanent curse penalty")
	target.apply_poison(3, 3)
	var poisoned_state := target.get_network_state()
	var joining := _card("joining")
	joining.apply_network_state(poisoned_state)
	check(joining._status_vfx._poison_active and is_equal_approx(joining._status_vfx._poison_strength, 1.0), "a joining client immediately restores ongoing poison")
	var poison_tween: Tween = joining._status_vfx._poison_tween
	joining.apply_network_state(poisoned_state)
	check(joining._status_vfx._poison_tween == poison_tween and joining._status_vfx._curse_mesh == null, "joining snapshot duplicates restart neither shader")
	var stolen := _card("stolen")
	stolen.setup(target.export_event_deck_card())
	check(stolen._status_vfx._poison_active and stolen._status_vfx._curse_mesh == null, "redrawing a stolen card restores poison without replaying curse")
	target.apply_curse(1)
	target.begin_death_dissolve()
	check(not vfx._curse_mesh.visible and not vfx._poison_meshes[0].visible, "confirmed death immediately clears both shaders before dissolve")
	joining.setup(joining.card_data)
	check(not joining._status_vfx._poison_active and not joining._status_vfx._poison_meshes[0].visible, "fresh setup clears the old poison presentation")
	for card in cards:
		card.queue_free()
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await _capture_table()
	print("CARD_STATUS_VFX_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _card(identity: String, holo: bool = false) -> Card3D:
	var card := CARD.instantiate() as Card3D
	add_child(card)
	var data := CardDatabase.get_card("corpse").duplicate(true)
	data.merge({"instance_id": identity, "attack": 10, "defense": 30, "effects": [], "active_effects": [], "animated": false, "is_holo": holo}, true)
	card.setup(data)
	card.description_label.skip()
	cards.append(card)
	return card


func _capture_table() -> void:
	var main := (load("res://scenes/main/Main.tscn") as PackedScene).instantiate()
	main.greeting_enabled = false
	main.wakeup_blur_duration = 0.01
	get_tree().root.add_child(main)
	await get_tree().process_frame
	main.set_process(false)
	main.mouse_tilt_strength = 0.0
	main.pause_menu.set_cinematic_locked(true)
	get_tree().paused = false
	main._wakeup_blur_tween.kill()
	main._wakeup_blur_material.set_shader_parameter("blur_strength", main.WAKEUP_BLUR_END)
	var table := main.get_node("ScenePivot/GameTable") as GameTable
	table._clear_match()
	table._table_state = GameTable.TableState.PLAYING
	table.menu_root.hide()
	table.matchmaking_screen.hide()
	for side: String in ["player", "enemy"]:
		for i in range(5):
			var data := CardDatabase.get_card("corpse").duplicate(true)
			data.merge({"animated": false, "effects": [], "active_effects": []}, true)
			var deck: Array[Dictionary] = table._player_deck if side == "player" else table._enemy_deck
			deck.append(data)
			table._draw_to_slot(side, i, false)
	table.set_process(false)
	var camera := table.table_camera
	camera.global_transform = table._get_match_camera_transform()
	camera.fov = table._camera_base_fov
	var poison := table._player_slots[1]
	var cursed := table._player_slots[3]
	poison.apply_poison(3, 3)
	table._enemy_slots[2].apply_poison(3, 3)
	poison.show_blood_hit(0.5)
	cursed.apply_curse(2)
	cursed._status_vfx._curse_tween.pause()
	cursed._status_vfx._curse_tween.custom_step(0.4)
	await get_tree().create_timer(0.3).timeout
	await _capture("context")
	var focus := (poison.global_position + cursed.global_position) * 0.5
	camera.global_position = focus + Vector3(0, 2.0, 2.0)
	camera.look_at(focus)
	# A diagnostic without bloom makes ring placement and the underlying
	# card print easy to inspect even with the room's very strong glow.
	(main.get_node("WorldEnvironment") as WorldEnvironment).environment.glow_enabled = false
	main.dirty_lens.hide()
	await _capture("detail")
	poison.apply_poison(0, 0)
	cursed._status_vfx._curse_tween.custom_step(1.5)
	await get_tree().create_timer(0.3).timeout
	await _capture("cleared")
	main.queue_free()
	await get_tree().process_frame


func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://test-user/status-vfx-" + label + ".png")
