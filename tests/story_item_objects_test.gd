extends Node3D

const ITEM := preload("res://scripts/props/StoryItem3D.gd")
const PRESENTATION := preload("res://scripts/ui/CollectionPresentation.gd")
const REVEAL := preload("res://scripts/ui/SecretCardReveal.gd")
const ROTATION := preload("res://scripts/card/CardDetailRotation.gd")
const IDS := ["silver_bullet", "holy_water", "crucifix", "jester_eye", "toilet_paper"]
var failures := 0
var checks := 0
var viewport: SubViewport
var camera: Camera3D
var captures: Array[String] = []
var audit: Dictionary = {}


func _ready() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
	print(("PASS " if value else "FAIL ") + message)


func settle(seconds: float = 0.08) -> void:
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().create_timer(seconds).timeout


func _run() -> void:
	if not CollectionManager.SAVE_PATH.begins_with("res://test-user/"):
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute("res://test-user/story-items")
	GameCurrency.set_process(false)
	PlaytimeManager.set_process(false)
	CollectionManager.clear_profile_state()
	Localization.set_locale("de")
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("191924")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("cbc4b8")
	environment.environment.ambient_light_energy = 0.8
	viewport.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -30, 0)
	light.light_energy = 1.8
	viewport.add_child(light)
	camera = Camera3D.new()
	camera.position = Vector3(0, 0, 4)
	camera.fov = 48
	viewport.add_child(camera)
	camera.make_current()
	var models: Array[Node3D] = []
	for index in range(IDS.size()):
		var id: String = IDS[index]
		var visual := PRESENTATION.create(CardDatabase.get_card(id), viewport)
		visual.position.x = (index - (IDS.size() - 1) * 0.5) * 1.08
		models.append(visual)
		check(visual is ITEM and not visual is Card3D, id + " uses the supplied physical model")
		check(visual.model.get_meta("source_model", "").ends_with(".glb"), id + " retains the original GLB")
		check(visual.bounds.size.x > 0 and visual.bounds.size.y <= 1.081 and visual.bounds.size.z <= 0.751, id + " fits the shared display footprint")
		check(ROTATION.new().contains_pointer(visual, camera, camera.unproject_position(visual.global_position)), id + " can be selected for rotation")
		var collision: Area3D = visual.get_node("Area3D")
		check(not collision.input_ray_pickable and collision.collision_layer == 0, id + " never intercepts world physics input")
		var triangles := 0
		var surfaces := 0
		var materials := {}
		for mesh: MeshInstance3D in visual.model.find_children("*", "MeshInstance3D", true, false):
			triangles += mesh.mesh.get_faces().size() / 3
			surfaces += mesh.mesh.get_surface_count()
			for surface in range(mesh.mesh.get_surface_count()):
				materials[mesh.get_active_material(surface)] = true
		audit[id] = {"triangles": triangles, "surfaces": surfaces, "materials": materials.size(), "bounds": str(visual.bounds)}
		check(triangles < 12000 and surfaces <= 12 and materials.size() <= 4, id + " stays within the prop budget")
	for angle in [0, 90, 180, 270]:
		for visual in models:
			visual.rotation_degrees.y = angle
		await capture("models-%03d" % angle)
	for visual in models:
		visual.queue_free()
	await settle()
	for id: String in IDS:
		CollectionManager.add_card(id)
		var reveal := REVEAL.play(self, {"card_id": id}, camera, Vector3(0, -0.5, -2))
		check(reveal is ITEM and reveal.get_parent() == camera, id + " acquisition follows the camera as an object")
		await settle(1.0)
		var first_angle: float = reveal.get_node("Turntable").rotation.y
		await capture("reward-" + id)
		await settle(0.35)
		check(reveal.get_node("Turntable").rotation.y > first_angle + 0.3, id + " acquisition rotates continuously")
		reveal.queue_free()
		await settle()
	await _shrine()
	await _tray()
	await _wall()
	await _journal()
	viewport.queue_free()
	await settle()
	var report := {"checks": checks, "failures": failures, "audit": audit, "captures": captures, "audio_driver": AudioServer.get_driver_name(), "captured_at": Time.get_datetime_string_from_system(true)}
	var file := FileAccess.open("res://test-user/story-items/review_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	print("STORY_ITEM_OBJECTS_TESTS: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	get_tree().quit(0 if failures == 0 else 1)


func _shrine() -> void:
	var shrine := (load("res://scenes/props/RitualShrine.tscn") as PackedScene).instantiate() as Node3D
	viewport.add_child(shrine)
	for index in range(3):
		var id: String = IDS[index]
		var item: Node3D = shrine.available_cards.get(id)
		check(item is ITEM, id + " ritual uses an object for dragging")
		if item == null:
			continue
		var target: Transform3D = shrine._item_socket_transform(item, index)
		var geometry: AABB = item.bounds_in_basis(target.basis)
		var recess := shrine.sockets.get_child(index).get_node("Recess") as MeshInstance3D
		var recess_bounds := recess.global_transform * recess.get_aabb()
		check(absf(target.origin.y + geometry.position.y - recess_bounds.end.y - 0.008) < 0.001, id + " placement touches the socket without floating or clipping")
	shrine.queue_free()
	await settle()


func _wall() -> void:
	var wall := (load("res://scenes/props/UpgradeWallCollection.tscn") as PackedScene).instantiate() as UpgradeWallCollection
	wall.transform = Transform3D.IDENTITY
	wall.camera = camera
	viewport.add_child(wall)
	camera.position = Vector3(0, 0, 4.8)
	camera.look_at(Vector3.ZERO)
	wall.set_interaction_enabled(true)
	await settle()
	for id: String in IDS:
		wall._set_scroll_row(int(wall._card_rows[id]))
		check(wall._cards.get(id) is ITEM, id + " appears as an object in the upgrade collection")
		var visual: Node3D = wall._cards[id]
		check(wall._card_at(camera.unproject_position(visual.global_position)) == id, id + " wall object accepts selection")
	await capture("upgrade-wall")
	wall.open_detail("crucifix")
	await settle(0.5)
	check(wall._detail_card is ITEM and wall.is_detail_open(), "object detail opens with the same physical cross")
	await capture("upgrade-detail")
	CollectionManager.collection_changed.emit(Array([], TYPE_STRING, &"", null))
	await settle()
	check(wall._detail_card is ITEM and wall.is_detail_open(), "refresh preserves an inspected object")
	wall.close_detail(true)
	check(wall._cards["crucifix"].global_transform.is_equal_approx(wall._wall_card_transform("crucifix")), "closing detail restores the cross to its wall position")
	wall.queue_free()
	await settle()


func _tray() -> void:
	var tray := (load("res://scenes/ui/AccessKeyTray.tscn") as PackedScene).instantiate() as AccessKeyTray
	camera.add_child(tray)
	tray.set_process(false)
	tray.set_expanded(true)
	await settle(0.5)
	for id: String in ["jester_eye", "toilet_paper"]:
		var preview: Sprite3D = tray._key_art.get(id)
		check(preview != null and preview.model_scene.resource_path == ITEM.MODEL_SCENES[id], id + " selection tray uses the same physical model")
		if preview != null:
			preview.follow_pointer(Vector2(640, 650), camera, 0.5)
			check(preview.eye.find_children("*", "Card3D", true, false).is_empty(), id + " selection preview has no card")
	await capture("selection-tray")
	tray.queue_free()
	await settle()


func _journal() -> void:
	var book := Journal3D.new()
	viewport.add_child(book)
	book.open_duration = 0.05
	book.close_duration = 0.05
	camera.position = Vector3(0, 1.6, 4)
	camera.rotation = Vector3.ZERO
	book.open_journal(camera)
	await settle(0.12)
	for chapter in range(book.chapters.size()):
		if book.chapters[chapter].id != "special_cards":
			continue
		book.chapter_index = chapter
		var entries: Array = book.chapters[chapter].entries
		for id: String in IDS:
			for index in range(entries.size()):
				if str(entries[index].get("card_data", {}).get("id", "")) != id:
					continue
				book.entry_index = index
				book._build_spread()
				await settle()
				check(book._paper_contents.get_children().any(func(node: Node): return node is ITEM and node.card_data.get("id") == id), id + " journal article displays the object")
				check(not book._paper_contents.get_children().any(func(node: Node): return node is Card3D), id + " journal article has no card backing")
				await capture("journal-" + id)
	for chapter in range(book.chapters.size()):
		if book.chapters[chapter].id != "collection":
			continue
		book.chapter_index = chapter
		var entries: Array = book.chapters[chapter].entries
		for id: String in IDS:
			for index in range(entries.size()):
				if str(entries[index].get("card_data", {}).get("id", "")) != id:
					continue
				book.index_page = index / Journal3D.COLLECTION_PAGE_SIZE
				book._build_spread()
				var slot := index % Journal3D.COLLECTION_PAGE_SIZE
				var object := book._collection_cards[slot]
				check(object is ITEM, id + " journal gallery displays the physical model")
				var rest: Transform3D = book._collection_rest_transforms[slot]
				check(rest.origin.z - PRESENTATION.clearance(object) * Journal3D.COLLECTION_CARD_SCALE >= 0.149, id + " stays above the journal paper")
				check(book._hit_target(camera.unproject_position(object.global_position)) == "collection_card:%d" % slot, id + " gallery model responds to hover")
				await capture("journal-gallery-" + id)
	book.close_journal(true)
	book.queue_free()
	await settle()


func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await settle(0.05)
	await RenderingServer.frame_post_draw
	var path := "res://test-user/story-items/%s.png" % label
	viewport.get_texture().get_image().save_png(path)
	captures.append(path)
