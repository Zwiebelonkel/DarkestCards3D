extends Node3D

const CARD := preload("res://scenes/table/Card3D.tscn")
var checks := 0
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func check(condition: bool, description: String) -> void:
	checks += 1
	print(("PASS: " if condition else "FAIL: ") + description)
	if not condition:
		failures += 1


func _card(identity: String, x: float) -> Card3D:
	var card := CARD.instantiate() as Card3D
	add_child(card)
	card.position.x = x
	var data := CardDatabase.get_card("corpse").duplicate(true)
	data.merge({"instance_id": identity, "attack": 10, "defense": 30, "effects": [], "active_effects": [], "is_holo": true, "animated": false}, true)
	card.setup(data)
	card.description_label.skip()
	return card


func _run() -> void:
	if not CollectionManager.SAVE_PATH.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	GameCurrency.set_process(false)
	AudioServer.set_bus_mute(0, true)
	_setup_view()
	var table := (load("res://scenes/table/GameTable.tscn") as PackedScene).instantiate() as GameTable
	table.table_camera = get_viewport().get_camera_3d()
	add_child(table)
	table.hide()
	table.set_process(false)
	var card := _card("sweep", -0.55)
	var other := _card("control", 0.55)
	card.set_process(false)
	other.set_process(false)
	table._present_healing(card, 0, false)
	check(card._status_vfx == null, "zero healing creates no sweep resources")
	card.show_blood_hit(0.4)
	card.apply_poison(3, 3)
	var body := card.card_model.get_node("Cube") as MeshInstance3D
	var blood := body.material_overlay
	var holo := card._card_material.next_pass
	var body_material := body.get_active_material(1)
	card.take_damage(10)
	card.heal(3)
	table._present_healing(card, 3, false)
	var vfx := card._status_vfx
	var tween: Tween = vfx._heal_tween
	tween.pause()
	check(card.current_hp == 23 and vfx._heal_meshes.size() == 2 and vfx._heal_meshes[0].visible, "actual healing starts one sweep over body and artwork")
	check(other._status_vfx == null, "the adjacent card receives no healing overlay")
	check(body.material_overlay == blood and card._card_material.next_pass == holo and body.get_active_material(1) == body_material and vfx._poison_active, "healing coexists with blood, Holo and ongoing poison")
	var material := vfx._heal_materials[0] as ShaderMaterial
	var body_bounds: AABB = (card.global_transform.affine_inverse() * body.global_transform) * body.get_aabb()
	check(is_equal_approx(float(material.get_shader_parameter("card_y_min")), body_bounds.position.y) and is_equal_approx(float(material.get_shader_parameter("card_y_max")), body_bounds.end.y), "sweep range uses the full measured card height")
	check(material.get_shader_parameter("exclude_artwork") == true and (vfx._heal_materials[1] as ShaderMaterial).get_shader_parameter("exclude_artwork") == false, "the art rectangle is blended exactly once")
	check((vfx._heal_materials[1] as ShaderMaterial).get_shader_parameter("card_space_transform") == vfx._heal_meshes[1].transform, "art and body use the same projected pixel grid")
	card.apply_network_state(card.get_network_state())
	table._present_healing(card, 0, false)
	check(vfx._heal_tween == tween, "ordinary HP snapshots and zero healing do not replay the sweep")
	card.apply_poison(0, 0)
	await vfx._poison_tween.finished
	tween.custom_step(0.15)
	var low := float(material.get_shader_parameter("progress"))
	check(low > 0.0 and low < 0.25, "the sweep first enters at the bottom")
	await _capture("bottom")
	tween.custom_step(0.2)
	check(is_equal_approx(float(material.get_shader_parameter("progress")), 0.5), "the sine tween reaches the middle after 0.35 seconds")
	await _capture("middle")
	tween.custom_step(0.2)
	check(float(material.get_shader_parameter("progress")) > 0.8, "the bright front advances off the top")
	await _capture("top")
	tween.custom_step(0.16)
	check(not vfx._heal_meshes[0].visible and not vfx._heal_meshes[1].visible, "the complete 0.7-second sweep removes both render passes")
	await _capture("finished")
	card.show_strength_sweep()
	check(vfx._heal_materials.size() == 2 and vfx._heal_materials.all(func(item): return item.get_shader_parameter("use_strength_palette") == true), "Strength uses the red palette on both existing sweep meshes")
	vfx._heal_tween.pause()
	vfx._heal_tween.custom_step(0.35)
	check(is_equal_approx(float(material.get_shader_parameter("progress")), 0.5), "the red sweep uses the same timing and progress as healing")
	await _capture("strength")
	card.show_heal_sweep()
	check(material.get_shader_parameter("use_strength_palette") == false, "healing after Strength restores the green palette")
	var first_replay: Tween = vfx._heal_tween
	card.show_heal_sweep()
	check(vfx._heal_tween != first_replay and vfx._heal_meshes.size() == 2, "repeated healing replaces the current tween without duplicating meshes")
	other.show_heal_sweep()
	check(other._status_vfx._heal_materials[0] != material, "different cards own private shader parameters")
	card.setup(card.card_data)
	check(not vfx._heal_meshes[0].visible, "a fresh card setup clears the old sweep")
	card.show_heal_sweep()
	card.begin_death_dissolve()
	check(not vfx._heal_meshes[0].visible and not vfx._heal_meshes[1].visible, "death cancels the sweep before dissolve")
	var death_tween: Tween = vfx._heal_tween
	card.show_heal_sweep()
	check(vfx._heal_tween == death_tween and not vfx._heal_meshes[0].visible, "late healing events cannot cover a dissolving card")
	table.queue_free()
	card.queue_free()
	other.queue_free()
	await get_tree().process_frame
	print("CARD_HEAL_SWEEP_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _setup_view() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("181319")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.8
	get_world_3d().environment = environment
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 0, 3)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.65
	camera.make_current()


func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://test-user/heal-sweep-" + label + ".png")
