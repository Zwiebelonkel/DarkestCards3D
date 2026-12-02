extends Node3D

const ROUTE := preload("res://scripts/ending/HighwayRoute.gd")
const TOP_SPEED := 43.0
const COAST_SPEED := 15.0
const RETURN_SCENE := "res://scenes/ending/MercyReturn.tscn"
const SHIFT_POINTS := [0.0, 32.0, 58.0, 89.0, 124.0]
const GEAR_RATIOS := [142.0, 87.0, 59.0, 44.0, 34.0]
const IMPACT_FADE_SECONDS := 1.5

@onready var car: CharacterBody3D = $Car
@onready var camera: Camera3D = $Car/Eyes
@onready var wheel: Node3D = $Car/Cockpit/WheelMount/Wheel
@onready var cluster := $Car/Cockpit/Instruments
@onready var engine: AudioStreamPlayer = $Engine
@onready var intake: AudioStreamPlayer = $Intake
@onready var road: AudioStreamPlayer = $RoadNoise
@onready var impact: AudioStreamPlayer = $Impact
@onready var radio: AudioStreamPlayer3D = $Car/Radio
@onready var veil: ColorRect = $Transition/Veil
@onready var hint: Label = $Overlay/Controls

var distance := 0.0
var lane_offset := 7.55
var speed := COAST_SPEED
var steering := 0.0
var crashed := false
var _camera_rest: Vector3
var _camera_rest_rotation: Vector3
var _camera_steer_roll := 0.0
var _gear := 2
var _rpm := 2400.0
var _hint_fading := false
var _engine_load := 0.0
var _shift_time := 0.0
var _return_scene: PackedScene
var _load_requested := false
var _leaving := false

func _ready() -> void:
	radio.bus = &"CarRadio"
	radio.play()
	_camera_rest = camera.position
	_camera_rest_rotation = camera.rotation
	car.transform = ROUTE.frame(distance).translated_local(Vector3.RIGHT*lane_offset)
	$FallenTree.transform = ROUTE.frame(ROUTE.LOG_DISTANCE).translated_local(Vector3(7.0,0.0,0.0)).rotated_local(Vector3.UP,0.13)
	hint.text = Localization.text("W  Gas    A / D  Lenken")
	_update_instruments(1.0, 0.0)
	_prepare_return.call_deferred()
	var reveal := create_tween()
	reveal.tween_property(veil,"color:a",0.0,1.05).set_trans(Tween.TRANS_SINE)

func _physics_process(delta: float) -> void:
	if crashed:
		return
	var throttle := Input.get_action_strength("drive_accelerate")
	var turn := Input.get_axis("left", "right")
	steering = move_toward(steering, turn, delta*3.4)
	var acceleration := 7.2 * throttle * (1.0 - 0.62*speed/TOP_SPEED) - 0.64
	speed = clampf(speed + acceleration*delta, COAST_SPEED, TOP_SPEED)
	var forward := speed * delta
	# Carry the car's heading into the bend. With a straight wheel it drifts
	# toward the outside, while the steering gradually self-centres.
	var track_yaw := ROUTE.frame(distance).basis.get_euler().y
	var slip := wrapf(track_yaw - car.rotation.y, -PI, PI)
	slip = clampf(slip*exp(-1.5*delta) + steering*minf(forward*0.074, 0.91*delta), -0.31, 0.31)
	var next_offset := clampf(lane_offset + sin(slip)*forward, ROUTE.LEFT_LIMIT, ROUTE.RIGHT_LIMIT)
	var road_scale := ROUTE.point(distance + 1.0, lane_offset).distance_to(ROUTE.point(distance,lane_offset))
	var next_distance := distance + cos(slip)*forward / maxf(road_scale,0.5)
	var next_frame := ROUTE.frame(next_distance)
	var target := next_frame * Vector3(next_offset,0,0)
	if forward > 0.00001:
		var drift := atan2(next_offset-lane_offset,cos(slip)*forward)
		car.basis = Basis(Vector3.UP, track_yaw - drift)
		var contact := car.move_and_collide(target - car.position)
		if contact != null and contact.get_collider() == $FallenTree:
			_crash()
			return
	distance = next_distance
	lane_offset = next_offset
	wheel.rotation.z = -steering * 0.94
	_update_driving_camera(delta)
	_update_instruments(delta,throttle)
	if distance > 50.0 and (throttle > 0.0 or absf(turn) > 0.0) and not _hint_fading:
		_hint_fading = true
		create_tween().tween_property(hint,"modulate:a",0.0,0.65)

func _update_driving_camera(delta: float) -> void:
	var steer_roll := steering * minf(speed / 25.0, 1.0) * 0.022
	_camera_steer_roll = lerpf(_camera_steer_roll, steer_roll, 1.0 - exp(-6.0 * delta))
	# Road vibration follows distance and stays anchored to the cockpit view.
	var vibration := speed / TOP_SPEED
	var bumps := sin(distance * 1.8) * 0.004 + sin(distance * 0.73) * 0.003
	camera.position = _camera_rest + Vector3(sin(distance * 1.13) * 0.004, bumps, 0.0) * vibration
	camera.rotation = _camera_rest_rotation + Vector3(
		sin(distance * 0.91) * 0.003 * vibration,
		0.0,
		_camera_steer_roll + sin(distance * 1.41) * 0.0035 * vibration
	)

func _update_instruments(delta: float, throttle: float) -> void:
	var kph := speed * 3.6
	var previous_gear := _gear
	while _gear < 5 and kph > float(SHIFT_POINTS[_gear]) + 2.0:
		_gear += 1
	while _gear > 1 and kph < float(SHIFT_POINTS[_gear - 1]) - 3.0:
		_gear -= 1
	if _gear != previous_gear:
		_shift_time = 0.19
	_shift_time = maxf(0.0, _shift_time - delta)
	var load_target := 0.05 if _shift_time > 0.0 else throttle
	_engine_load = lerpf(_engine_load, load_target, 1.0 - exp(-13.0 * delta))
	var target_rpm := clampf(kph * float(GEAR_RATIOS[_gear - 1]) + _engine_load * 270.0, 850.0, 6500.0)
	_rpm = lerpf(_rpm, target_rpm, 1.0 - exp(-5.0 * delta))
	cluster.set_readings(kph, _rpm)
	var speed_fraction := speed / TOP_SPEED
	var engine_pitch := clampf(inverse_lerp(2500.0, 5500.0, _rpm), 0.0, 1.0)
	engine.pitch_scale = lerpf(0.9, 1.3, engine_pitch)
	engine.volume_db = -8.5 + 3.5 * speed_fraction + 4.0 * _engine_load
	intake.pitch_scale = _rpm / 1800.0
	intake.volume_db = linear_to_db(maxf(0.0001, _engine_load * 0.55))
	road.pitch_scale = lerpf(0.75, 1.32, speed_fraction)
	road.volume_db = linear_to_db(maxf(0.0001, 0.46 * pow(speed_fraction, 0.78)))

func _crash() -> void:
	crashed = true
	radio.stop()
	engine.stop()
	intake.stop()
	road.stop()
	hint.hide()
	impact.play()
	if _return_scene != null:
		_enter_tunnel.call_deferred()

func _prepare_return() -> void:
	_load_requested = ResourceLoader.load_threaded_request(RETURN_SCENE, "PackedScene") == OK
	if not _load_requested:
		_store_return(load(RETURN_SCENE) as PackedScene)

func _process(_delta: float) -> void:
	if not _load_requested:
		return
	var status := ResourceLoader.load_threaded_get_status(RETURN_SCENE)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	_load_requested = false
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_store_return(ResourceLoader.load_threaded_get(RETURN_SCENE) as PackedScene)
	else:
		_store_return(load(RETURN_SCENE) as PackedScene)

func _store_return(scene: PackedScene) -> void:
	_return_scene = scene
	set_process(false)
	if scene == null:
		push_error("Could not load " + RETURN_SCENE)
	elif crashed:
		_enter_tunnel.call_deferred()

func _enter_tunnel() -> void:
	if _leaving:
		return
	_leaving = true
	var fade := create_tween()
	fade.tween_property(veil, "color:a", 1.0, IMPACT_FADE_SECONDS).set_trans(Tween.TRANS_SINE)
	await fade.finished
	if impact.playing:
		await impact.finished
	get_tree().change_scene_to_packed(_return_scene)
