extends Node3D
## Cosmetic exploration gestures. The rig stays in the original camera frame,
## so tracking the thrown eye never moves its trajectory along with the camera.
signal finished

const EYE := preload("res://scenes/props/story_items/JesterEye.tscn")
const PAPER := preload("res://scenes/props/story_items/ToiletPaper.tscn")
const USED_PAPER := preload("res://scenes/effects/UsedToiletPaper.tscn")
const EYE_DURATION := 2.8
const PAPER_DURATION := 3.25

var camera: Camera3D
var item_id := ""
var elapsed := 0.0
var active := false
var _camera_pose := Transform3D.IDENTITY
var _camera_fov := 58.0
var _rig: Node3D
var _item: Node3D
var _sheet: MeshInstance3D
var _paper_material: StandardMaterial3D
var _light: OmniLight3D
var _paper_edge_a := Vector3.ZERO
var _paper_edge_b := Vector3.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	add_to_group("ps1_jitter_exempt")


func play(id: String, view: Camera3D) -> bool:
	if active or id not in ["jester_eye", "toilet_paper"] or not is_instance_valid(view) or not view.is_current():
		return false
	camera = view
	_camera_pose = camera.global_transform
	_camera_fov = camera.fov
	item_id = id
	elapsed = 0.0
	active = true
	_rig = Node3D.new()
	_rig.name = "GestureRig"
	add_child(_rig)
	_rig.global_transform = _camera_pose
	_item = (EYE if id == "jester_eye" else PAPER).instantiate() as Node3D
	_item.name = "HeldItem"
	_rig.add_child(_item)
	_item.scale = Vector3.ONE * (0.28 if id == "jester_eye" else 0.32)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.3, -0.2)
	_light.omni_range = 1.8
	_rig.add_child(_light)
	if id == "toilet_paper":
		_find_paper_edge()
		_sheet = MeshInstance3D.new()
		_sheet.name = "TornSheet"
		_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_paper_material = StandardMaterial3D.new()
		_paper_material.albedo_color = Color(0.88, 0.85, 0.76)
		_paper_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paper_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_sheet.material_override = _paper_material
		_rig.add_child(_sheet)
	_apply_pose(0.0)
	set_process(true)
	return true


func _find_paper_edge() -> void:
	# The supplied roll has a hanging strand whose free edge is its lowest
	# pair of vertices. Read that actual edge in model space, including the
	# imported GLB's axis conversion, instead of guessing a front-face anchor.
	var lowest := INF
	var tips: Array[Vector3] = []
	for node in _item.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		var relative := _item.global_transform.affine_inverse() * mesh.global_transform
		for surface in range(mesh.mesh.get_surface_count()):
			var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex in vertices:
				var point := relative * vertex
				if point.y < lowest - 0.0001:
					lowest = point.y
					tips.clear()
				if absf(point.y - lowest) < 0.0001:
					tips.append(point)
	var widest := 0.0
	for a in tips:
		for b in tips:
			if a.distance_squared_to(b) > widest:
				widest = a.distance_squared_to(b)
				_paper_edge_a = a
				_paper_edge_b = b


func _process(delta: float) -> void:
	if not active:
		return
	if not is_instance_valid(camera) or not camera.is_current() or get_tree().paused:
		cancel()
		return
	elapsed += delta
	_apply_pose(elapsed)
	if elapsed >= (EYE_DURATION if item_id == "jester_eye" else PAPER_DURATION):
		if item_id == "toilet_paper":
			var paper := USED_PAPER.instantiate() as RigidBody3D
			# A sibling outlives the held-item rig and is removed with this room.
			get_parent().add_child(paper)
			paper.launch(_camera_pose)
		cancel()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		cancel()


func _exit_tree() -> void:
	_restore_camera()


func cancel() -> void:
	if not active:
		return
	active = false
	set_process(false)
	_restore_camera()
	if is_instance_valid(_rig):
		_rig.hide()
		_rig.queue_free()
	_rig = null
	_item = null
	_sheet = null
	finished.emit()


func _restore_camera() -> void:
	if active or is_instance_valid(_rig):
		if is_instance_valid(camera) and camera.is_inside_tree():
			camera.global_transform = _camera_pose
			camera.fov = _camera_fov


func _apply_pose(time: float) -> void:
	if item_id == "jester_eye":
		_apply_eye_pose(time)
	else:
		_apply_paper_pose(time)


func _apply_eye_pose(time: float) -> void:
	var lift := smoothstep(0.0, 0.48, time)
	var flight := clampf((time - 0.65) / 1.1, 0.0, 1.0)
	var stow := smoothstep(2.0, 2.6, time)
	var arc := sin(flight * PI)
	_light.light_energy = 0.4 * lift * (1.0 - stow)
	_item.position = Vector3(lerpf(-0.3, 0.3, flight), -0.24 + arc * 0.95 - (1.0 - lift) * 0.65 - stow * 0.85, -0.9 - arc * 0.18)
	_item.rotation = Vector3(flight * TAU, 0.25 + flight * PI, flight * 0.45)
	var catch_dip := sin(clampf((time - 1.75) / 0.25, 0.0, 1.0) * PI) * 0.06
	_item.position.y -= catch_dip
	var tracking := smoothstep(0.45, 0.7, time) * (1.0 - smoothstep(1.95, EYE_DURATION, time))
	var direction := _rig.to_global(_item.position) - _camera_pose.origin
	var target := Basis.looking_at(direction, _camera_pose.basis.y).get_rotation_quaternion()
	var pose := _camera_pose
	pose.basis = Basis(_camera_pose.basis.get_rotation_quaternion().slerp(target, tracking * 0.92))
	camera.global_transform = pose


func _apply_paper_pose(time: float) -> void:
	var lift := smoothstep(0.0, 0.45, time)
	var pull := smoothstep(0.55, 1.2, time)
	var tear := smoothstep(1.2, 1.36, time)
	var stow := smoothstep(1.55, 2.0, time)
	var drop := smoothstep(1.36, 1.85, time)
	var down := smoothstep(1.35, 1.95, time) * (1.0 - smoothstep(2.6, PAPER_DURATION, time))
	var shaking := smoothstep(1.85, 2.05, time) * (1.0 - smoothstep(2.45, 2.8, time))
	var pitch := -0.65 * down + sin(time * 25.0) * 0.012 * shaking
	var roll := sin(time * 33.0) * 0.014 * shaking
	var pose := _camera_pose
	pose.basis = _camera_pose.basis * Basis.from_euler(Vector3(pitch, 0, roll))
	pose.origin += _camera_pose.basis.y * (sin(time * 29.0) * 0.008 * shaking)
	camera.global_transform = pose
	_light.light_energy = 0.4 * lift * (1.0 - stow)
	_item.position = Vector3(-0.22 - tear * 0.025, 0.08 - (1.0 - lift) * 0.7, -0.85)
	# Lower along the live view's down axis: the camera also looks down here,
	# so moving only in the original rig could leave the roll on screen.
	# Keep rendering it until the rig is retired, safely below the frame.
	_item.global_position -= camera.global_basis.y * stow * 1.65
	# The three-quarter view exposes the existing strand's width and still
	# shows the roll's opening. Both sheet corners meet its real free edge.
	_item.rotation = Vector3(0.0, -0.65, pull * 0.03 - tear * 0.06)
	var edge_a := _item.transform * _paper_edge_a
	var edge_b := _item.transform * _paper_edge_b
	var start := (edge_a + edge_b) * 0.5
	var end := start + (_item.basis * Vector3.DOWN).normalized() * (0.012 + pull * 0.25)
	var separation := Vector3(tear * 0.02, -tear * 0.07 - drop * 1.7, tear * 0.025)
	start += separation
	end += separation
	_sheet.visible = lift > 0.01 and time < 1.95
	_update_sheet(start, end, edge_b - edge_a, pull, tear)


func _update_sheet(start: Vector3, end: Vector3, width: Vector3, pull: float, tear: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A curved strip with a ragged tear edge, rather than a rigid white card.
	for row in range(8):
		var a := float(row) / 8.0
		var b := float(row + 1) / 8.0
		for corner: Vector2 in [Vector2(0, a), Vector2(0, b), Vector2(1, b), Vector2(0, a), Vector2(1, b), Vector2(1, a)]:
			var point := start.lerp(end, corner.y)
			point += width * (corner.x - 0.5)
			point.z += sin(corner.y * PI) * 0.025 * pull
			if corner.y == 0.0:
				point.y += (0.006 if corner.x > 0.5 else -0.004) * tear
			surface.set_uv(corner)
			surface.add_vertex(point)
	surface.generate_normals()
	_sheet.mesh = surface.commit()
