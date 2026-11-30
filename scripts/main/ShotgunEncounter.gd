extends Node3D
## Optional story victory finisher. Ownership is a saved unlock, never equipment.

const GUN_SCENE := preload("res://scenes/props/StoryShotgun.tscn")
const FONT := preload("res://fonts/VCR_OSD_MONO_1.001.ttf")
const HIT_SOUND := preload("res://assets/sounds/SFX/cardDamage.mp3")
const SCREAM_SOUND := preload("res://assets/sounds/SFX/screamSatan.mp3")
const FINAL_HIT_SOUND := preload("res://assets/sounds/SFX/goreSplash.mp3")
const BLOOD_POOL := preload("res://scenes/effects/FinisherBloodPool.tscn")
const BLOOD_BURST := preload("res://scenes/BloodBurst3D.tscn")
const STORY_DIALOGUE := preload("res://scripts/main/FinisherDialogue.gd")
const GREETING := preload("res://scripts/main/SatanGreeting.gd")
const NEW_PLAYER := preload("res://scenes/characters/NewPlayer.tscn")
const CREDITS := preload("res://scenes/ui/credits.tscn")
const PUNCHES_PER_PANIC := 10
const PANIC_TREMBLE_AMPLITUDES := [0.002, 0.005, 0.010]
const PANIC_TREMBLE_FREQUENCIES := [14.0, 19.0, 25.0]
const GUN_HAND_POSE := Transform3D(Basis(Vector3(-0.85, 0, 0), Vector3(0, 0.85, 0), Vector3(0, 0, -0.85)), Vector3(0.16, -0.29, -0.85))
const GUN_FLIGHT_DURATION := 0.42

enum Stage { INACTIVE, CHOICE, RAISING, FALLING, CIRCLING, FISTS, PLEA, MERCY, KILL, ROLE_REVERSAL, NEW_PLAYER, INTRO, ENDING }
@export_range(1, 100, 1) var punches_required := 30
@export var camera_run_duration := 1.15
@export var fall_duration := 0.48
@export var punch_hold_duration := 0.18
@export var fists_bob_amplitude := 8.0
@export var fists_bob_period := 3.0
@export var blood_growth_per_second := 0.07
@export var blood_growth_per_punch := 0.09
@export var punch_camera_distance := 0.12
@export var punch_camera_duration := 0.16
@export_range(0.0, 0.5, 0.01) var punch_blur_amount := 0.12
@export_range(0.05, 0.3, 0.01) var punch_blur_duration := 0.14
@export var new_player_pause_duration := 1.0
@export var ending_hold_duration := 2.0
@export var ending_fade_duration := 0.8
@export_range(0.0, 0.02, 0.001) var gun_idle_amplitude := 0.006
@export_range(0.0, 1.5, 0.05) var gun_mouse_rotation_degrees := 0.65

var main: MainScene
var table: GameTable
var gun: Node3D
var _muzzle_flash: Sprite3D
var stage := Stage.INACTIVE
var punches := 0
var shots_fired := 0
var last_punch_frame := 0
var _choice := -1
var _generation := 0
var _animation: Tween
var _gun_tween: Tween
var _gun_pose := GUN_HAND_POSE
var _gun_idle_time := 0.0
var _gun_motion_weight := 0.0
var _gun_mouse := Vector2.ZERO
var _gun_mouse_target := Vector2.ZERO
var _space_down := false
var _punch_left := 0.0
var _floor_pose := Transform3D.IDENTITY
var _camera_pose := Transform3D.IDENTITY
var _saved_satan_pose := Transform3D.IDENTITY
var _saved_billboard := 0
var _saved_material_billboard := 0
var _saved_top_level := false
var _satan_detached := false
var _saved_satan_sprite_pose := Transform3D.IDENTITY
var panic_phase := 0
var _panic_tremble_time := 0.0
var _fists_mount: Control
var fists: Sprite2D
var _fists_base_scale := Vector2.ONE
var _fists_offset := 420.0
var _choice_panel: Control
var _ending_panel: ColorRect
var _ending_content: VBoxContainer
var _ending_title: Label
var _ending_body: Label
var _pistol_button: Button
var _shotgun_button: Button
var _credits_button: Button
var _punch_hint: Label
var _impact_sound: AudioStreamPlayer
var _scream_sound: AudioStreamPlayer
var _final_hit_sound: AudioStreamPlayer
var _fists_bob_time := 0.0
var _blood_root: Node3D
var _blood_pool: MeshInstance3D
var _blood_size := 0.0
var _blood_target_size := 0.0
var _blood_bursts: Array[Node3D] = []
var _blood_bursts_spawned := 0
var _camera_punch_left := 0.0
var _mercy_offered := false
var _ending_kind := "kill"
var _blood_border_owned := false
var _punch_blur_tween: Tween
var _punch_blur_material: ShaderMaterial
var _punch_blur_base := 0.0
var story_dialogue
var new_player: Sprite3D


func configure(owner_main: MainScene, owner_table: GameTable) -> void:
	main = owner_main
	table = owner_table
	table.shotgun_finisher = self
	main.level_progress.shotgun_rack.hide()
	gun = GUN_SCENE.instantiate() as Node3D
	gun.name = "FinisherShotgun"
	main.main_camera.add_child(gun)
	gun.hide()
	_muzzle_flash = gun.get_node("Model/Sprite3D") as Sprite3D
	# Only the brief muzzle flash overlays the depth-tested weapon.
	_muzzle_flash.no_depth_test = true
	_muzzle_flash.render_priority = 110
	_muzzle_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun.get_node("Muzzle").global_position = _muzzle_flash.global_position
	for mesh: MeshInstance3D in gun.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		var material := mesh.get_active_material(0).duplicate() as StandardMaterial3D
		# Keep self-occlusion: disabling depth reveals the far side of the gun.
		material.no_depth_test = false
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.disable_fog = true
		material.render_priority = 105
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fists_mount = table.get_node("FinisherCanvas/PlayerFistsMount") as Control
	fists = _fists_mount.get_node("fists") as Sprite2D
	_fists_base_scale = _fists_mount.scale
	_impact_sound = AudioStreamPlayer.new()
	_impact_sound.stream = HIT_SOUND
	_impact_sound.bus = &"SFX"
	_impact_sound.volume_db = -5.0
	add_child(_impact_sound)
	_scream_sound = AudioStreamPlayer.new()
	_scream_sound.stream = SCREAM_SOUND
	_scream_sound.bus = &"SFX"
	add_child(_scream_sound)
	_final_hit_sound = AudioStreamPlayer.new()
	_final_hit_sound.stream = FINAL_HIT_SOUND
	_final_hit_sound.bus = &"SFX"
	add_child(_final_hit_sound)
	_blood_root = Node3D.new()
	_blood_root.name = "FinisherBlood"
	add_child(_blood_root)
	_build_controls()
	reset()


func can_offer() -> bool:
	return (is_instance_valid(table) and not table._online_mode and table._local_mode == "story"
		and table._last_match_outcome == GameTable.MatchOutcome.WIN
		and not GameCurrency.is_training_session()
		and CollectionManager.get_vault_ritual_state().shotgun_collected)


func is_busy() -> bool:
	return stage != Stage.INACTIVE


func blocks_satan_interactions() -> bool:
	return is_busy()


func is_ending() -> bool:
	return stage == Stage.ENDING


func choose_weapon() -> bool:
	_choice = -1
	stage = Stage.CHOICE
	var generation := _generation
	table.get_node("FinisherCanvas").show()
	_choice_panel.show()
	_shotgun_button.grab_focus()
	while _choice < 0 and generation == _generation and is_inside_tree():
		await get_tree().process_frame
	if generation != _generation:
		return false
	_choice_panel.hide()
	stage = Stage.INACTIVE
	return _choice == 1


func choose(use_shotgun: bool) -> void:
	if stage == Stage.CHOICE:
		_choice = 1 if use_shotgun else 0


func handle_input(event: InputEvent) -> bool:
	if stage == Stage.RAISING and event is InputEventMouseMotion:
		_set_gun_mouse_target(event.position)
	if stage in [Stage.PLEA, Stage.INTRO]:
		return false # The scripted NPC panel owns its text and GUI choices.
	if stage in [Stage.CHOICE, Stage.ENDING]:
		return event is InputEventKey and (event.keycode == KEY_SPACE or event.physical_keycode == KEY_SPACE)
	if stage == Stage.INACTIVE:
		return false
	if event is InputEventKey and (event.keycode == KEY_SPACE or event.physical_keycode == KEY_SPACE):
		if not event.pressed:
			_space_down = false
		elif stage == Stage.FISTS and not event.echo and not _space_down and not get_tree().paused:
			_space_down = true
			_punch()
	# Finisher presses never skip the cinematic, click the clicker or open menus.
	return event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_space_down = false
		_gun_mouse_target = Vector2.ZERO


func _process(delta: float) -> void:
	_update_gun_presentation(delta)
	_update_panic_tremble(delta)
	if not is_instance_valid(_fists_mount):
		return
	var ratio := get_viewport().get_visible_rect().size.y / 720.0
	var bob := 0.0
	if stage in [Stage.FISTS, Stage.PLEA, Stage.KILL]:
		_fists_bob_time += delta
		bob = sin(_fists_bob_time * TAU / maxf(fists_bob_period, 0.1)) * fists_bob_amplitude
	_fists_mount.scale = _fists_base_scale * ratio
	_fists_mount.offset_top = (_fists_offset + bob) * ratio
	_fists_mount.offset_bottom = (_fists_offset + bob) * ratio
	if is_instance_valid(_blood_pool) and stage in [Stage.CIRCLING, Stage.FISTS, Stage.PLEA, Stage.KILL]:
		_blood_target_size = minf(_blood_target_size + blood_growth_per_second * delta, 3.0)
		_blood_size = move_toward(_blood_size, _blood_target_size, 0.5 * delta)
		_blood_pool.scale = Vector3.ONE * _blood_size
	if stage not in [Stage.FISTS, Stage.PLEA, Stage.KILL]:
		return
	_camera_punch_left = maxf(_camera_punch_left - delta, 0.0)
	_apply_punch_camera()
	_punch_left = maxf(_punch_left - delta, 0.0)
	if _punch_left <= 0.0:
		fists.frame = 0
		if stage in [Stage.FISTS, Stage.PLEA]:
			table.satan_motion_root.global_transform = _floor_pose
	elif stage in [Stage.FISTS, Stage.PLEA]:
		var pulse := sin((_punch_left / punch_hold_duration) * PI)
		var pose := _floor_pose
		pose.origin += Vector3(0.035 if last_punch_frame == 1 else -0.035, 0, -0.04) * pulse
		table.satan_motion_root.global_transform = pose


func play() -> void:
	var generation := _generation
	punches = 0
	shots_fired = 0
	last_punch_frame = 0
	_space_down = false
	_fists_bob_time = 0.0
	stage = Stage.RAISING
	_gun_idle_time = 0.0
	_gun_motion_weight = 0.0
	_gun_mouse = Vector2.ZERO
	_set_gun_mouse_target(get_viewport().get_mouse_position())
	_gun_pose = GUN_HAND_POSE
	_gun_pose.origin += Vector3(0.07, -0.72, 0.10)
	_gun_pose.basis = Basis.from_euler(Vector3(-0.12, 0.06, -0.14)) * GUN_HAND_POSE.basis
	_update_gun_presentation(0.0)
	gun.show()
	var settle_pose := GUN_HAND_POSE
	settle_pose.origin += Vector3(-0.006, 0.018, -0.012)
	settle_pose.basis = Basis(Vector3.RIGHT, deg_to_rad(1.5)) * GUN_HAND_POSE.basis
	_animation = create_tween().set_parallel(true)
	_animation.tween_property(self, "_gun_pose", settle_pose, table.win_gun_raise_duration * 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_animation.tween_property(self, "_gun_motion_weight", 1.0, table.win_gun_raise_duration * 0.78).set_trans(Tween.TRANS_SINE)
	_animation.chain().tween_property(self, "_gun_pose", GUN_HAND_POSE, table.win_gun_raise_duration * 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _wait_animation(generation)
	if not _live(generation): return
	await _delay(table.pistol_aim_pause, generation)
	if not _live(generation): return
	shots_fired = 1
	table._hide_match_cards_for_win_shot()
	table._start_win_shot_effects(false, 1.5)
	_set_panic_phase(1)
	_fire_gun_presentation()
	table.loss_shot_fired.emit()
	table.win_shot_fired.emit()
	_detach_satan()
	stage = Stage.FALLING
	var start := table.satan_motion_root.global_transform
	var world_scale := start.basis.get_scale()
	# Sample the authored room mesh; the hospital floor is below table-local zero.
	var landing := table.to_global(Vector3(0, 0, -5.2))
	landing.y = _floor_height(landing) + 0.008
	_floor_pose = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0).scaled(world_scale), landing)
	_animation = create_tween().set_parallel(true)
	_animation.tween_property(table.satan_motion_root, "global_transform", _floor_pose, fall_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _delay(maxf(fall_duration, GUN_FLIGHT_DURATION), generation)
	if not _live(generation): return
	gun.hide()
	var camera := table.table_camera
	var focus := _floor_pose.origin + Vector3(0, 0.02, -0.55)
	# Raise the gaze while the table still hides the portrait's cut-off body.
	# During the jump, looking at the floor would expose its flat lower edge.
	_animation = create_tween()
	_animation.tween_property(camera, "global_basis", _approach_camera_pose(camera.global_position, focus).basis, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _wait_animation(generation)
	if not _live(generation): return
	stage = Stage.CIRCLING
	_start_blood_pool()
	# Vault directly over the tabletop: forward travel with a continuous jump arc.
	var takeoff := camera.global_position
	var touchdown := focus + Vector3(0, 1.85, 1.1)
	_animation = create_tween()
	_animation.tween_method(func(progress: float) -> void:
		var point := takeoff.lerp(touchdown, progress)
		point.y += 4.0 * progress * (1.0 - progress) * 1.6
		camera.global_transform = _approach_camera_pose(point, focus)
	, 0.0, 1.0, camera_run_duration)
	# Only tilt down once standing over him: the cropped torso is then behind
	# the camera / below the frame throughout the reveal, including without fists.
	var close_up := Transform3D(Basis.IDENTITY, touchdown).looking_at(focus, Vector3.UP)
	_animation.tween_property(camera, "global_transform", close_up, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _wait_animation(generation)
	if not _live(generation): return
	_camera_pose = camera.global_transform
	_fists_mount.show()
	_fists_offset = 420.0
	fists.frame = 0
	_animation = create_tween()
	_animation.tween_property(self, "_fists_offset", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _wait_animation(generation)
	if not _live(generation): return
	stage = Stage.FISTS
	_punch_hint.show()
	while _live(generation):
		while stage == Stage.FISTS and _live(generation):
			await get_tree().process_frame
		if not _live(generation): return
		if stage != Stage.PLEA:
			break
		await _offer_mercy(generation)
		if not _live(generation) or stage == Stage.ENDING: return
	if not _live(generation): return
	_punch_hint.hide()
	await _delay(punch_hold_duration, generation)
	if not _live(generation): return
	fists.frame = 0
	table.satan_motion_root.global_transform = _floor_pose
	table.play_satan_story_reaction(2)
	while table.dealer_satan.is_processing() and _live(generation):
		await get_tree().process_frame
	if not _live(generation): return
	await _delay(0.45, generation)
	if not _live(generation): return
	_fists_mount.hide()
	await _role_reversal(generation)
	if not _live(generation): return
	_show_ending("kill")


func _set_gun_mouse_target(pointer: Vector2) -> void:
	var rect := get_viewport().get_visible_rect()
	var offset := (pointer - rect.get_center()) / (rect.size * 0.5).max(Vector2.ONE)
	_gun_mouse_target = offset.clamp(Vector2(-1, -1), Vector2.ONE)


func _update_gun_presentation(delta: float) -> void:
	if not is_instance_valid(gun) or stage not in [Stage.RAISING, Stage.FALLING]:
		return
	var pose := _gun_pose
	if stage == Stage.RAISING:
		_gun_idle_time += delta
		_gun_mouse = _gun_mouse.lerp(_gun_mouse_target, 1.0 - exp(-9.0 * delta))
		var phase := _gun_idle_time * TAU / 2.6
		# Millimetres of breathing, built from the base pose so it never drifts.
		pose.origin += Vector3(sin(phase * 0.71) * 0.65, sin(phase), sin(phase * 0.53) * 0.3) * gun_idle_amplitude * _gun_motion_weight
		var angles := Vector3(-_gun_mouse.y * 0.65, -_gun_mouse.x, _gun_mouse.x * 0.18) * deg_to_rad(gun_mouse_rotation_degrees)
		angles += Vector3(sin(phase * 0.83) * 0.16, sin(phase * 0.61) * 0.12, sin(phase * 0.73) * 0.22) * PI / 180.0
		pose.basis = Basis.from_euler(angles * _gun_motion_weight) * pose.basis
	gun.transform = pose


func _fire_gun_presentation() -> void:
	# Freeze the displayed aim, including sway; no snap when recoil takes over.
	_gun_pose = gun.transform
	_gun_motion_weight = 0.0
	var shot_pose := _gun_pose
	var kick := shot_pose
	kick.origin += Vector3(0.012, 0.04, 0.13)
	kick.basis = Basis.from_euler(Vector3(0.32, -0.018, -0.045)) * shot_pose.basis
	var lift := shot_pose
	lift.origin += Vector3(0.04, 0.42, 0.26)
	lift.basis = Basis.from_euler(Vector3(0.98, -0.035, -0.14)) * shot_pose.basis
	var thrown := shot_pose
	thrown.origin += Vector3(0.12, 1.65, 1.25)
	thrown.basis = Basis.from_euler(Vector3(2.05, -0.08, -0.34)) * shot_pose.basis
	var sound := gun.get_node("ShotSound") as AudioStreamPlayer
	sound.pitch_scale = 0.88
	sound.volume_db = 2.0
	sound.play()
	_muzzle_flash.modulate = Color.WHITE
	_muzzle_flash.show()
	var light := gun.get_node("Muzzle/Light") as OmniLight3D
	light.light_energy = 4.0
	light.show()
	_gun_tween = create_tween().set_parallel(true)
	_gun_tween.tween_property(self, "_gun_pose", kick, 0.055).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_gun_tween.tween_property(_muzzle_flash, "modulate:a", 0.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_gun_tween.tween_property(light, "light_energy", 0.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_gun_tween.tween_callback(_muzzle_flash.hide).set_delay(0.07)
	_gun_tween.tween_callback(light.hide).set_delay(0.07)
	_gun_tween.chain().tween_property(self, "_gun_pose", lift, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_gun_tween.chain().tween_property(self, "_gun_pose", thrown, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_gun_tween.chain().tween_callback(gun.hide)


func _approach_camera_pose(point: Vector3, focus: Vector3) -> Transform3D:
	var forward := Vector3(focus.x - point.x, 0.0, focus.z - point.z).normalized()
	return Transform3D(Basis.IDENTITY, point).looking_at(point + forward + Vector3.UP * tan(deg_to_rad(10.0)), Vector3.UP)


func _punch() -> void:
	punches += 1
	last_punch_frame = 1 if punches % 2 == 1 else 2
	fists.frame = last_punch_frame
	_punch_left = punch_hold_duration
	_impact_sound.pitch_scale = 0.92 if last_punch_frame == 1 else 1.05
	if punches >= punches_required:
		_final_hit_sound.play()
	else:
		_impact_sound.play()
	_camera_punch_left = punch_camera_duration
	_apply_punch_camera()
	_blood_target_size = minf(_blood_target_size + blood_growth_per_punch, 3.0)
	_spawn_punch_blood()
	main.blood_overlay.splash()
	_pulse_punch_blur()
	_blood_border_owned = true
	main.blood_overlay.set_strength(float(punches) / float(punches_required))
	if punches >= punches_required:
		stage = Stage.KILL
		_update_panic_tremble(0.0)
	else:
		_set_panic_phase(1 + mini(punches / PUNCHES_PER_PANIC, 2))
		if not _mercy_offered and punches >= maxi(1, punches_required - 2):
			_mercy_offered = true
			stage = Stage.PLEA


func _set_panic_phase(value: int) -> void:
	if panic_phase == value:
		return
	panic_phase = clampi(value, 1, 3)
	table.play_satan_story_reaction(1, panic_phase)
	_scream_sound.play()


func _update_panic_tremble(delta: float) -> void:
	if not _satan_detached or not is_instance_valid(table) or not is_instance_valid(table.dealer_satan):
		return
	var pose := _saved_satan_sprite_pose
	if panic_phase > 0 and stage in [Stage.FALLING, Stage.CIRCLING, Stage.FISTS, Stage.PLEA]:
		_panic_tremble_time += delta
		var amplitude: float = PANIC_TREMBLE_AMPLITUDES[panic_phase - 1]
		var phase: float = _panic_tremble_time * TAU * PANIC_TREMBLE_FREQUENCIES[panic_phase - 1]
		# Move in the sprite's plane so his floor contact and the camera stay stable.
		var offset := Vector3(
			sin(phase) * 0.65 + sin(phase * 1.71 + 0.7) * 0.35,
			sin(phase * 1.19 + 1.3) * 0.65 + sin(phase * 2.13) * 0.35, 0.0)
		pose.origin += pose.basis * offset * amplitude
	# Always rebuild from the saved pose; trembling and rapid hits cannot drift.
	table.dealer_satan.transform = pose


func _offer_mercy(generation: int) -> void:
	_punch_hint.hide()
	await _delay(punch_hold_duration, generation)
	if not _live(generation): return
	_fists_mount.hide()
	_camera_punch_left = 0.0
	_apply_punch_camera()
	table.satan_motion_root.global_transform = _floor_pose
	var dialogue = _open_story_dialogue(table.dealer_satan, "Satan", [
		"Du hast gewonnen.", "Lass mich leben und ich lasse dich gehen."
	], ["Weitermachen", "Gnade zeigen"])
	while _live(generation) and is_instance_valid(dialogue) and dialogue.is_dialog_open():
		await get_tree().process_frame
	if not _live(generation): return
	var mercy: bool = dialogue.selected_choice == 1
	_clear_dialogue()
	_space_down = false
	if mercy:
		stage = Stage.MERCY
		_ending_panel.modulate.a = 0.0
		_ending_panel.color = Color.WHITE
		_ending_content.hide()
		_ending_panel.show()
		_animation = create_tween()
		_animation.tween_property(_ending_panel, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE)
		await _wait_animation(generation)
		if _live(generation):
			_show_ending("mercy")
	else:
		stage = Stage.FISTS
		_fists_mount.show()
		_punch_hint.show()


func _role_reversal(generation: int) -> void:
	stage = Stage.ROLE_REVERSAL
	# The former opponent's side now belongs to the player. Look back across
	# the same table at the seat from which this run originally started.
	var player_seat := table.to_global(Vector3(0, 1.05, 2.85))
	var camera_seat := table.to_global(Vector3(0, 2.3, -4.5))
	var pose := Transform3D(Basis.IDENTITY, camera_seat).looking_at(player_seat, Vector3.UP)
	_animation = create_tween()
	_animation.tween_property(table.table_camera, "global_transform", pose, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _wait_animation(generation)
	if not _live(generation): return
	await _delay(new_player_pause_duration, generation)
	if not _live(generation): return
	stage = Stage.NEW_PLAYER
	new_player = NEW_PLAYER.instantiate() as Sprite3D
	add_child(new_player)
	new_player.global_basis = Basis.IDENTITY.scaled(_floor_pose.basis.get_scale())
	new_player.global_position = player_seat - Vector3.UP * 3.0
	_animation = create_tween()
	_animation.tween_property(new_player, "global_position", player_seat, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _wait_animation(generation)
	if not _live(generation): return
	await _delay(0.3, generation)
	if not _live(generation): return
	stage = Stage.INTRO
	var persona := NetworkManager.get_local_persona_name().strip_edges()
	var speaker := persona if not persona.is_empty() else Localization.text("Du")
	var dialogue = _open_story_dialogue(new_player, speaker, GREETING.localized_sentences())
	# These are the player's words now, spoken from this side of the table.
	dialogue.voice_origin = table.table_camera
	while _live(generation) and is_instance_valid(dialogue) and dialogue.is_dialog_open():
		await get_tree().process_frame
	if _live(generation):
		_clear_dialogue()


func _open_story_dialogue(actor: Sprite3D, speaker: String, lines: Array[String], choices: Array[String] = []):
	_clear_dialogue()
	var dialogue = STORY_DIALOGUE.new()
	dialogue.name = "FinisherDialogue"
	dialogue.actor = actor
	dialogue.camera = table.table_camera
	dialogue.speaker_name = speaker
	dialogue.lines = lines
	dialogue.choice_labels = choices
	add_child(dialogue)
	story_dialogue = dialogue
	dialogue.set_interaction_enabled(true)
	dialogue.open_dialog()
	return dialogue


func _clear_dialogue() -> void:
	if is_instance_valid(story_dialogue):
		story_dialogue.cancel()
		story_dialogue.queue_free()
	story_dialogue = null


func _show_ending(kind: String) -> void:
	_ending_kind = kind
	CollectionManager.mark_story_finisher_completed(kind)
	stage = Stage.ENDING
	_ending_panel.color = Color.WHITE if kind == "mercy" else Color.BLACK
	_ending_panel.modulate.a = 1.0 if kind == "mercy" else 0.0
	_ending_body.hide()
	_credits_button.hide()
	_credits_button.disabled = false
	_ending_content.modulate.a = 1.0
	var ink := Color(0.08, 0.07, 0.06) if kind == "mercy" else Color(0.92, 0.82, 0.60)
	_ending_title.add_theme_color_override("font_color", ink)
	_ending_content.visible = kind != "mercy"
	_ending_panel.show()
	_finish_ending.call_deferred(_generation)


func _finish_ending(generation: int) -> void:
	if not _live(generation): return
	if _ending_kind == "mercy":
		await _delay(minf(0.35, ending_hold_duration), generation)
		if _live(generation):
			_continue_ending()
		return
	if _ending_kind == "kill":
		_animation = create_tween()
		_animation.tween_property(_ending_panel, "modulate:a", 1.0, ending_fade_duration).set_trans(Tween.TRANS_SINE)
		await _wait_animation(generation)
		if not _live(generation): return
	await _delay(ending_hold_duration, generation)
	if not _live(generation): return
	_animation = create_tween().set_parallel(true)
	_animation.tween_property(_ending_content, "modulate:a", 0.0, ending_fade_duration).set_trans(Tween.TRANS_SINE)
	_animation.tween_property(_ending_panel, "color", Color.BLACK, ending_fade_duration).set_trans(Tween.TRANS_SINE)
	await _wait_animation(generation)
	if _live(generation):
		_continue_ending()


func _detach_satan() -> void:
	_saved_satan_sprite_pose = table.dealer_satan.transform
	_saved_satan_pose = table.satan_motion_root.transform
	_saved_top_level = table.satan_motion_root.top_level
	_saved_billboard = table.dealer_satan.billboard
	var material := table.dealer_satan.material_override as BaseMaterial3D
	if material != null:
		_saved_material_billboard = material.billboard_mode
		material.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	var pose := table.satan_motion_root.global_transform
	table.satan_motion_root.top_level = true
	table.satan_motion_root.global_transform = pose
	table.dealer_satan.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_satan_detached = true


func reset() -> void:
	for sound in [_impact_sound, _scream_sound, _final_hit_sound]:
		if is_instance_valid(sound):
			sound.stop()
	_clear_punch_blur()
	_generation += 1
	if _animation != null and _animation.is_valid():
		_animation.kill()
	_animation = null
	if _gun_tween != null and _gun_tween.is_valid():
		_gun_tween.kill()
	_gun_tween = null
	_gun_pose = GUN_HAND_POSE
	_gun_motion_weight = 0.0
	_gun_idle_time = 0.0
	_gun_mouse = Vector2.ZERO
	_gun_mouse_target = Vector2.ZERO
	stage = Stage.INACTIVE
	_space_down = false
	_punch_left = 0.0
	_choice = -1
	_fists_bob_time = 0.0
	_camera_punch_left = 0.0
	panic_phase = 0
	_panic_tremble_time = 0.0
	_mercy_offered = false
	_ending_kind = "kill"
	if _blood_border_owned and is_instance_valid(main) and is_instance_valid(main.blood_overlay):
		main.blood_overlay.clear()
	_blood_border_owned = false
	_clear_dialogue()
	if is_instance_valid(new_player):
		new_player.hide()
		new_player.queue_free()
	new_player = null
	_clear_blood()
	if is_instance_valid(gun):
		gun.hide()
		_muzzle_flash.hide()
		gun.get_node("Muzzle/Light").hide()
		gun.get_node("ShotSound").stop()
	if _satan_detached and is_instance_valid(table) and is_instance_valid(table.satan_motion_root):
		table.dealer_satan.transform = _saved_satan_sprite_pose
		table.satan_motion_root.top_level = _saved_top_level
		table.satan_motion_root.transform = _saved_satan_pose
		table.dealer_satan.billboard = _saved_billboard
		var material := table.dealer_satan.material_override as BaseMaterial3D
		if material != null:
			material.billboard_mode = _saved_material_billboard
	_satan_detached = false
	if is_instance_valid(_fists_mount) and _fists_mount.is_inside_tree():
		_fists_mount.hide()
		fists.frame = 0
	if is_instance_valid(_choice_panel) and _choice_panel.is_inside_tree():
		_choice_panel.hide()
		_ending_panel.hide()
		_punch_hint.hide()
	if is_instance_valid(main):
		main.level_progress.shotgun_rack.hide()


func _pulse_punch_blur() -> void:
	if _punch_blur_tween != null and _punch_blur_tween.is_valid():
		_punch_blur_tween.kill()
	else:
		_punch_blur_material = main.dirty_lens.material as ShaderMaterial
		_punch_blur_base = float(_punch_blur_material.get_shader_parameter("blur_strength"))
	# Always peak relative to the original value, including rapid inputs.
	_punch_blur_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
	_punch_blur_tween.tween_property(_punch_blur_material, "shader_parameter/blur_strength", _punch_blur_base + punch_blur_amount, 0.025)
	_punch_blur_tween.tween_property(_punch_blur_material, "shader_parameter/blur_strength", _punch_blur_base, maxf(punch_blur_duration - 0.025, 0.01)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_punch_blur_tween.tween_callback(func() -> void: _punch_blur_tween = null)


func _clear_punch_blur() -> void:
	if _punch_blur_tween != null and _punch_blur_tween.is_valid():
		_punch_blur_tween.kill()
	if _punch_blur_material != null and _punch_blur_tween != null:
		_punch_blur_material.set_shader_parameter("blur_strength", _punch_blur_base)
	_punch_blur_tween = null


func _apply_punch_camera() -> void:
	# Every hit starts from the same rest pose, so rapid punches cannot drift.
	var amount := clampf(_camera_punch_left / maxf(punch_camera_duration, 0.001), 0.0, 1.0)
	var pose := _camera_pose
	pose.origin -= pose.basis.z.normalized() * punch_camera_distance * amount * amount
	table.table_camera.global_transform = pose


func _start_blood_pool() -> void:
	_clear_blood()
	_blood_pool = BLOOD_POOL.instantiate() as MeshInstance3D
	_blood_root.add_child(_blood_pool)
	# Floor, pool, then Satan: keep the growing stain below his flat sprite.
	_blood_pool.global_position = _floor_pose.origin - Vector3.UP * 0.005
	_blood_size = 0.7
	_blood_target_size = _blood_size
	_blood_pool.scale = Vector3.ONE * _blood_size


func _spawn_punch_blood() -> void:
	var burst := BLOOD_BURST.instantiate() as BloodBurst3D
	burst.auto_free_time = 1.25
	burst.set_intensity(0.25)
	var particles := burst.get_node("Particles") as GPUParticles3D
	particles.lifetime = 0.85
	particles.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	var material := particles.process_material.duplicate() as ParticleProcessMaterial
	material.color = Color(0.8, 0.04, 0.015)
	material.initial_velocity_min = 0.65
	material.initial_velocity_max = 1.8
	# Only this finisher instance emits across the face lying in the XZ plane.
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = Vector3(0.23, 0.015, 0.28)
	material.emission_shape_scale = Vector3.ONE
	particles.process_material = material
	_blood_root.add_child(burst)
	# The emitter points up in world space, out of his face on the floor.
	burst.global_transform = Transform3D(Basis.IDENTITY, table.satan_motion_root.global_position + Vector3(0, 0.12, -0.55))
	_blood_bursts = _blood_bursts.filter(func(item): return is_instance_valid(item))
	_blood_bursts.append(burst)
	_blood_bursts_spawned += 1


func _clear_blood() -> void:
	if is_instance_valid(_blood_pool):
		_blood_pool.hide()
		_blood_pool.queue_free()
	_blood_pool = null
	for burst in _blood_bursts:
		if is_instance_valid(burst):
			burst.hide()
			burst.queue_free()
	_blood_bursts.clear()
	_blood_size = 0.0
	_blood_target_size = 0.0
	_blood_bursts_spawned = 0


func _live(generation: int) -> bool:
	return generation == _generation and is_inside_tree() and is_instance_valid(table) and table._loss_exit_running


func _floor_height(point: Vector3) -> float:
	var shell := main.get_node("hospitalRoom") as Node3D
	var ray_origin := Vector3(point.x, table.global_position.y + 0.1, point.z)
	var highest := -INF
	for mesh: MeshInstance3D in shell.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		var faces := mesh.mesh.get_faces()
		for index in range(0, faces.size(), 3):
			var a := mesh.global_transform * faces[index]
			var b := mesh.global_transform * faces[index + 1]
			var c := mesh.global_transform * faces[index + 2]
			if absf((b - a).cross(c - a).normalized().y) < 0.9:
				continue
			var hit: Variant = Geometry3D.ray_intersects_triangle(ray_origin, Vector3.DOWN, a, b, c)
			if hit != null:
				highest = maxf(highest, (hit as Vector3).y)
	return highest if is_finite(highest) else shell.global_position.y


func _wait_animation(generation: int) -> void:
	while _live(generation) and _animation != null and _animation.is_valid() and _animation.is_running():
		await get_tree().process_frame


func _delay(seconds: float, generation: int) -> void:
	var elapsed := 0.0
	while elapsed < seconds and _live(generation):
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _build_controls() -> void:
	var canvas := table.get_node("FinisherCanvas") as CanvasLayer
	_choice_panel = _panel(canvas, "WeaponChoice", Color(0.015, 0.012, 0.009, 0.94))
	var choices := _center_box(_choice_panel)
	_label(choices, "Schrotflinte verwenden?", 30)
	_shotgun_button = _button(choices, "Schrotflinte", func(): choose(true))
	_pistol_button = _button(choices, "Pistole", func(): choose(false))
	var ending_canvas := CanvasLayer.new()
	ending_canvas.name = "EndingCanvas"
	ending_canvas.layer = 130 # Above the lens and blood passes: a true white fade.
	add_child(ending_canvas)
	_ending_panel = _panel(ending_canvas, "StoryEnding", Color.BLACK)
	_ending_content = _center_box(_ending_panel)
	_ending_title = _label(_ending_content, "ENDE", 58)
	_ending_body = _label(_ending_content, "", 24)
	_credits_button = _button(_ending_content, "Zum Abspann", _continue_ending)
	_punch_hint = Label.new()
	_punch_hint.text = Localization.text("Leertaste: zuschlagen")
	_punch_hint.add_theme_font_override("font", FONT)
	_punch_hint.add_theme_font_size_override("font_size", 20)
	_punch_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	canvas.add_child(_punch_hint)
	_punch_hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_punch_hint.offset_top = 32
	_punch_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _panel(canvas: CanvasLayer, node_name: String, color: Color) -> ColorRect:
	var panel := ColorRect.new()
	panel.name = node_name
	panel.color = color
	canvas.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return panel


func _center_box(parent: Control) -> VBoxContainer:
	var center := CenterContainer.new()
	parent.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	box.custom_minimum_size.x = 400
	center.add_child(box)
	return box


func _label(parent: Control, source: String, size: int) -> Label:
	var label := Label.new()
	label.text = Localization.text(source)
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(0.92, 0.82, 0.60))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _button(parent: Control, source: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = Localization.text(source)
	button.custom_minimum_size.y = 52
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 24)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _continue_ending() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or _credits_button.disabled:
		return
	if not CollectionManager.mark_story_finisher_completed(_ending_kind):
		_ending_panel.color = Color.BLACK
		_ending_content.show()
		_ending_body.text = Localization.text("Speichern fehlgeschlagen. Bitte erneut versuchen.")
		_credits_button.text = Localization.text("WEITER" if _ending_kind == "mercy" else "Zum Abspann")
		_ending_body.show()
		_ending_content.modulate.a = 1.0
		_ending_title.add_theme_color_override("font_color", Color(0.92, 0.82, 0.60))
		_credits_button.show()
		return
	_credits_button.disabled = true
	_change_ending_scene.call_deferred()


func _change_ending_scene() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var error := get_tree().change_scene_to_file("res://scenes/ending/NightHighway.tscn") if _ending_kind == "mercy" else get_tree().change_scene_to_packed(CREDITS)
	if error != OK:
		_credits_button.disabled = false
		push_error("Could not open ending scene: " + error_string(error))


func _exit_tree() -> void:
	_clear_punch_blur()
	_generation += 1
	if _animation != null and _animation.is_valid():
		_animation.kill()
	if _gun_tween != null and _gun_tween.is_valid():
		_gun_tween.kill()
