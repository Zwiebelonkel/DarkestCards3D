extends Node3D

const PAPER := preload("res://scenes/effects/UsedToiletPaper.tscn")
var checks := 0
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func check(condition: bool, description: String) -> void:
	checks += 1
	print(("PASS: " if condition else "FAIL: ") + description)
	if not condition:
		failures += 1


func _run() -> void:
	if not CollectionManager.SAVE_PATH.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	GameCurrency.set_process(false)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("171319")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.8
	get_world_3d().environment = environment
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 1.6, 3)
	camera.make_current()
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(12, 0.2, 12)
	collision.shape = shape
	floor_body.add_child(collision)
	add_child(floor_body)
	floor_body.position.y = -0.1
	var paper := PAPER.instantiate() as RigidBody3D
	add_child(paper)
	paper.launch(camera.global_transform)
	var origin := paper.global_position
	check(not paper.freeze and paper.mass > 0.0 and paper.continuous_cd and paper.get_node("CollisionShape3D").shape != null, "the used sheet is a simulated rigid body with a thin collision shape")
	check(paper.linear_velocity.dot(-camera.global_basis.z) > 3.0 and paper.linear_velocity.y > 0.0, "the throw sends the sheet forward with a small upward arc")
	check(not paper.input_ray_pickable and paper.collision_layer == 0 and (paper.collision_mask & 1) != 0, "cosmetic paper collides with the world without intercepting clicks")
	var material := paper._material as ShaderMaterial
	check(material.shader.resource_path == "res://assets/shader/dissolve.gdshader", "the sheet uses the existing dissolve shader")
	var image := (material.get_shader_parameter("albedo_texture_nearest") as Texture2D).get_image()
	var stain := image.get_pixel(32, 34)
	var clean := image.get_pixel(8, 8)
	check(stain.r < 0.4 and stain.g < 0.2 and clean.r > 0.7, "off-white paper has a visible brown stain")
	await get_tree().create_timer(0.3).timeout
	check((paper.global_position - origin).dot(Vector3.FORWARD) > 0.3, "physics moves the thrown sheet away from the player")
	await get_tree().create_timer(1.5).timeout
	check(paper.global_position.y >= -0.02 and paper.global_position.y < 0.4, "the tumbling sheet collides with and settles on the floor")
	check(float(material.get_shader_parameter("dissolve_progress")) == 0.0, "the paper remains intact during its three-second hold")
	paper.freeze = true
	paper.set_process(false)
	# Close diagnostic view after the real collision check.
	paper.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 0.5))
	camera.position = Vector3(0, 1.02, 1.2)
	camera.look_at(paper.global_position)
	await _capture("intact")
	paper._process(paper.HOLD_DURATION - paper._elapsed + paper.DISSOLVE_DURATION * 0.5)
	check(is_equal_approx(float(material.get_shader_parameter("dissolve_progress")), 0.5), "after three seconds the original shader dissolves the stained paper")
	await _capture("dissolving")
	paper._process(paper.DISSOLVE_DURATION * 0.51)
	check(paper.is_queued_for_deletion(), "the body removes itself after the dissolve completes")
	await get_tree().process_frame
	check(get_tree().get_nodes_in_group("used_toilet_paper").is_empty(), "no physics object remains after the effect")
	print("USED_TOILET_PAPER_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://test-user/used-paper-" + label + ".png")
