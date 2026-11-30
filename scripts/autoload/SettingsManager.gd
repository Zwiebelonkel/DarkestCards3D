extends Node

signal satan_voice_settings_changed
signal microphone_test_state_changed(is_active: bool)
signal presentation_settings_changed
signal cheat_rarities_changed
signal character_appearance_changed
signal graphics_settings_changed

const CONFIG_PATH := "user://settings.cfg"
const SECTION := "settings"
const GRAPHICS_QUALITY_SCRIPT := preload("res://scripts/graphics/GraphicsQuality.gd")
# These defaults preserve the existing project rendering and authored effects.
const GRAPHICS_DEFAULTS := {
	"texture_resolution": 0, "shadow_quality": 3, "anti_aliasing": 0,
	"ambient_occlusion": false, "glow": true, "volumetric_fog": true,
}
const GRAPHICS_PRESETS := [
	{"scale_3d": 0.65, "texture_resolution": 3, "shadow_quality": 0, "anti_aliasing": 1, "ambient_occlusion": false, "glow": false, "volumetric_fog": false},
	{"scale_3d": 0.85, "texture_resolution": 2, "shadow_quality": 2, "anti_aliasing": 2, "ambient_occlusion": false, "glow": true, "volumetric_fog": false},
	{"scale_3d": 1.0, "texture_resolution": 0, "shadow_quality": 3, "anti_aliasing": 0, "ambient_occlusion": false, "glow": true, "volumetric_fog": true},
]

const DEFAULT_FRAME_LIMIT := 60
const DEFAULT_LANGUAGE := "de"
const DEFAULT_FULLSCREEN := true
const DEFAULT_DAMAGE_NUMBERS_ENABLED := true
const DEFAULT_TURN_ARROWS_ENABLED := true
const DEFAULT_SCALE_3D := 1.0
const DEFAULT_MASTER_VOLUME := 0.3
const DEFAULT_MUSIC_VOLUME := 0.3
const DEFAULT_SFX_VOLUME := 0.3
const DEFAULT_SATAN_VOICE_ENABLED := false
const DEFAULT_SATAN_VOICE_PITCH := 0.62
const DEFAULT_SATAN_VOICE_VOLUME := 0.3
const MAX_SATAN_VOICE_VOLUME := 20.0
const DEFAULT_MICROPHONE_GAIN := 1.0
const MIN_MICROPHONE_GAIN := 0.0
const MAX_MICROPHONE_GAIN := 20.0
const SATAN_VOICE_CHAT_ENABLED_KEY := "satan_voice_chat_enabled"

var frame_limit := DEFAULT_FRAME_LIMIT
var language := DEFAULT_LANGUAGE
var fullscreen := DEFAULT_FULLSCREEN
var damage_numbers_enabled := DEFAULT_DAMAGE_NUMBERS_ENABLED
var turn_arrows_enabled := DEFAULT_TURN_ARROWS_ENABLED
var scale_3d := DEFAULT_SCALE_3D
var graphics_options: Dictionary = GRAPHICS_DEFAULTS.duplicate()
var vsync_enabled := true
var show_fps := false
var _graphics_quality: Node
var master_volume := DEFAULT_MASTER_VOLUME
var music_volume := DEFAULT_MUSIC_VOLUME
var sfx_volume := DEFAULT_SFX_VOLUME
var satan_voice_enabled := DEFAULT_SATAN_VOICE_ENABLED
var satan_voice_pitch := DEFAULT_SATAN_VOICE_PITCH
var satan_voice_volume := DEFAULT_SATAN_VOICE_VOLUME
var microphone_gain := DEFAULT_MICROPHONE_GAIN
var microphone_test_active := false
var _character_appearance: Dictionary = CharacterAppearance.DEFAULT.duplicate()
var character_creation_completed := false
var _cheat_enabled_rarities: Array[String] = CardDatabase.REWARD_RARITIES.duplicate()


func _ready() -> void:
	_graphics_quality = GRAPHICS_QUALITY_SCRIPT.new()
	_graphics_quality.name = "GraphicsQuality"
	add_child(_graphics_quality)
	load_settings()
	apply_settings()
	var fps_overlay := preload("res://scripts/ui/FpsOverlay.gd").new()
	fps_overlay.name = "FpsOverlay"
	add_child(fps_overlay)


func get_character_appearance() -> Dictionary:
	return _character_appearance.duplicate()


func set_character_appearance(value: Variant, confirm_creation: bool = false) -> void:
	var appearance := CharacterAppearance.sanitize(value)
	var changed := appearance != _character_appearance
	if not changed and (not confirm_creation or character_creation_completed):
		return
	_character_appearance = appearance
	if confirm_creation:
		character_creation_completed = true
	save_settings()
	if changed:
		character_appearance_changed.emit()


func set_frame_limit(value: int) -> void:
	frame_limit = maxi(value, 0)
	Engine.max_fps = frame_limit
	save_settings()


func set_language(value: String) -> void:
	language = _supported_language(value)
	Localization.set_locale(language)
	save_settings()


func _supported_language(value: String) -> String:
	var normalized := value.to_lower().replace("-", "_").get_slice("_", 0)
	return normalized if normalized in Localization.SUPPORTED_LOCALES else "en"


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	save_settings()


func set_scale_3d(value: float) -> void:
	scale_3d = clampf(value, 0.5, 2.0)
	get_tree().root.scaling_3d_scale = scale_3d
	save_settings()
	graphics_settings_changed.emit()


func set_graphics_option(option: String, value: Variant) -> void:
	if not GRAPHICS_DEFAULTS.has(option):
		return
	graphics_options[option] = _sanitize_graphics_option(option, value)
	_apply_graphics_options()
	save_settings()
	graphics_settings_changed.emit()


func set_vsync_enabled(enabled: bool) -> void:
	vsync_enabled = enabled
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if enabled else DisplayServer.VSYNC_DISABLED)
	save_settings()
	graphics_settings_changed.emit()


func set_show_fps(enabled: bool) -> void:
	show_fps = enabled
	save_settings()
	graphics_settings_changed.emit()


func set_graphics_preset(index: int) -> void:
	if index < 0 or index >= GRAPHICS_PRESETS.size():
		return
	var preset: Dictionary = GRAPHICS_PRESETS[index]
	scale_3d = float(preset["scale_3d"])
	get_tree().root.scaling_3d_scale = scale_3d
	for option: String in GRAPHICS_DEFAULTS:
		graphics_options[option] = preset[option]
	_apply_graphics_options()
	save_settings()
	graphics_settings_changed.emit()


func get_graphics_preset() -> int:
	for index in range(GRAPHICS_PRESETS.size()):
		var preset: Dictionary = GRAPHICS_PRESETS[index]
		var matches := is_equal_approx(scale_3d, float(preset["scale_3d"]))
		for option: String in GRAPHICS_DEFAULTS:
			matches = matches and graphics_options[option] == preset[option]
		if matches:
			return index
	return GRAPHICS_PRESETS.size()


func _sanitize_graphics_option(option: String, value: Variant) -> Variant:
	if GRAPHICS_DEFAULTS[option] is bool:
		return value if value is bool else GRAPHICS_DEFAULTS[option]
	if not (value is int or value is float) or not is_finite(float(value)):
		return GRAPHICS_DEFAULTS[option]
	return clampi(int(value), 0, {"texture_resolution": 3, "shadow_quality": 4, "anti_aliasing": 5}[option])


func _apply_graphics_options() -> void:
	if is_instance_valid(_graphics_quality):
		_graphics_quality.configure(graphics_options)


func set_damage_numbers_enabled(enabled: bool) -> void:
	if damage_numbers_enabled == enabled:
		return
	damage_numbers_enabled = enabled
	save_settings()
	presentation_settings_changed.emit()


func set_turn_arrows_enabled(enabled: bool) -> void:
	if turn_arrows_enabled == enabled:
		return
	turn_arrows_enabled = enabled
	save_settings()
	presentation_settings_changed.emit()


func is_cheat_rarity_enabled(rarity: String) -> bool:
	return _cheat_enabled_rarities.has(rarity.to_lower().strip_edges())


func set_cheat_rarity_enabled(rarity: String, enabled: bool) -> bool:
	var normalized := rarity.to_lower().strip_edges()
	if not CardDatabase.REWARD_RARITIES.has(normalized):
		return false
	if is_cheat_rarity_enabled(normalized) == enabled:
		return true
	if not enabled and _cheat_enabled_rarities.size() <= 1:
		return false
	if enabled:
		_cheat_enabled_rarities.append(normalized)
	else:
		_cheat_enabled_rarities.erase(normalized)
	_sync_cheat_rarities()
	save_settings()
	return true


func _load_cheat_rarities(value: Variant) -> void:
	_cheat_enabled_rarities.clear()
	if value is Array or value is PackedStringArray:
		for entry: Variant in value:
			if not entry is String:
				continue
			var rarity := str(entry).to_lower().strip_edges()
			if CardDatabase.REWARD_RARITIES.has(rarity) and not _cheat_enabled_rarities.has(rarity):
				_cheat_enabled_rarities.append(rarity)
	if _cheat_enabled_rarities.is_empty():
		_cheat_enabled_rarities.assign(CardDatabase.REWARD_RARITIES)
	_sync_cheat_rarities()


func _sync_cheat_rarities() -> void:
	CardDatabase.set_cheat_reward_rarities(_cheat_enabled_rarities)
	cheat_rarities_changed.emit()


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_set_bus_volume("Master", master_volume)
	save_settings()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_set_bus_volume("Music", music_volume)
	save_settings()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_set_bus_volume("SFX", sfx_volume)
	save_settings()


func set_satan_voice_enabled(enabled: bool) -> void:
	satan_voice_enabled = enabled
	save_settings()
	satan_voice_settings_changed.emit()


func set_satan_voice_pitch(value: float) -> void:
	satan_voice_pitch = clampf(value, 0.35, 0.9)
	save_settings()
	satan_voice_settings_changed.emit()


func set_satan_voice_volume(value: float) -> void:
	satan_voice_volume = clampf(value, 0.0, MAX_SATAN_VOICE_VOLUME)
	_set_bus_volume("SatanVoice", satan_voice_volume, MAX_SATAN_VOICE_VOLUME)
	save_settings()
	satan_voice_settings_changed.emit()


func set_microphone_gain(value: float) -> void:
	microphone_gain = clampf(value, MIN_MICROPHONE_GAIN, MAX_MICROPHONE_GAIN)
	save_settings()
	satan_voice_settings_changed.emit()


func set_microphone_test_active(is_active: bool) -> void:
	if microphone_test_active == is_active:
		return
	microphone_test_active = is_active
	microphone_test_state_changed.emit(microphone_test_active)


func apply_settings() -> void:
	_sync_cheat_rarities()
	Localization.set_locale(language)
	Engine.max_fps = frame_limit
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	get_tree().root.scaling_3d_scale = scale_3d
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED)
	_apply_graphics_options()
	_set_bus_volume("Master", master_volume)
	_set_bus_volume("Music", music_volume)
	_set_bus_volume("SFX", sfx_volume)
	_set_bus_volume("SatanVoice", satan_voice_volume, MAX_SATAN_VOICE_VOLUME)
	satan_voice_settings_changed.emit()
	presentation_settings_changed.emit()
	graphics_settings_changed.emit()


func load_settings() -> void:
	_character_appearance = CharacterAppearance.DEFAULT.duplicate()
	character_creation_completed = false
	# These options did not exist in older profiles. Missing keys (or a new
	# profile) always restore the original visible presentation.
	damage_numbers_enabled = DEFAULT_DAMAGE_NUMBERS_ENABLED
	turn_arrows_enabled = DEFAULT_TURN_ARROWS_ENABLED
	graphics_options = GRAPHICS_DEFAULTS.duplicate()
	vsync_enabled = true
	show_fps = false
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		_load_cheat_rarities(CardDatabase.REWARD_RARITIES)
		return
	_load_cheat_rarities(config.get_value(SECTION, "cheat_enabled_rarities", CardDatabase.REWARD_RARITIES))
	_character_appearance = CharacterAppearance.sanitize(config.get_value(SECTION, "character_appearance", {}))
	var confirmed: Variant = config.get_value(SECTION, "character_creation_completed", false)
	character_creation_completed = confirmed is bool and confirmed
	frame_limit = int(config.get_value(SECTION, "frame_limit", frame_limit))
	language = _supported_language(str(config.get_value(SECTION, "language", DEFAULT_LANGUAGE)))
	fullscreen = bool(config.get_value(SECTION, "fullscreen", fullscreen))
	damage_numbers_enabled = bool(config.get_value(SECTION, "damage_numbers_enabled", DEFAULT_DAMAGE_NUMBERS_ENABLED))
	turn_arrows_enabled = bool(config.get_value(SECTION, "turn_arrows_enabled", DEFAULT_TURN_ARROWS_ENABLED))
	scale_3d = clampf(float(config.get_value(SECTION, "scale_3d", DEFAULT_SCALE_3D)), 0.5, 2.0)
	vsync_enabled = bool(config.get_value(SECTION, "vsync_enabled", true))
	show_fps = bool(config.get_value(SECTION, "show_fps", false))
	for option: String in GRAPHICS_DEFAULTS:
		graphics_options[option] = _sanitize_graphics_option(option, config.get_value(SECTION, option, GRAPHICS_DEFAULTS[option]))
	master_volume = float(config.get_value(SECTION, "master_volume", master_volume))
	music_volume = float(config.get_value(SECTION, "music_volume", music_volume))
	sfx_volume = float(config.get_value(SECTION, "sfx_volume", sfx_volume))
	satan_voice_enabled = bool(config.get_value(
		# Deliberately do not migrate the former `satan_voice_enabled` value:
		# that opt-in covered local snippets, not live microphone transmission.
		SECTION, SATAN_VOICE_CHAT_ENABLED_KEY, DEFAULT_SATAN_VOICE_ENABLED
	))
	satan_voice_pitch = clampf(float(config.get_value(
		SECTION, "satan_voice_pitch", satan_voice_pitch
	)), 0.35, 0.9)
	satan_voice_volume = clampf(float(config.get_value(
		SECTION, "satan_voice_volume", satan_voice_volume
	)), 0.0, MAX_SATAN_VOICE_VOLUME)
	microphone_gain = clampf(float(config.get_value(
		SECTION, "microphone_gain", microphone_gain
	)), MIN_MICROPHONE_GAIN, MAX_MICROPHONE_GAIN)


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value(SECTION, "frame_limit", frame_limit)
	config.set_value(SECTION, "language", language)
	config.set_value(SECTION, "fullscreen", fullscreen)
	config.set_value(SECTION, "damage_numbers_enabled", damage_numbers_enabled)
	config.set_value(SECTION, "turn_arrows_enabled", turn_arrows_enabled)
	config.set_value(SECTION, "cheat_enabled_rarities", _cheat_enabled_rarities)
	config.set_value(SECTION, "scale_3d", scale_3d)
	config.set_value(SECTION, "vsync_enabled", vsync_enabled)
	config.set_value(SECTION, "show_fps", show_fps)
	for option: String in GRAPHICS_DEFAULTS:
		config.set_value(SECTION, option, graphics_options[option])
	config.set_value(SECTION, "master_volume", master_volume)
	config.set_value(SECTION, "music_volume", music_volume)
	config.set_value(SECTION, "sfx_volume", sfx_volume)
	config.set_value(SECTION, SATAN_VOICE_CHAT_ENABLED_KEY, satan_voice_enabled)
	config.set_value(SECTION, "satan_voice_pitch", satan_voice_pitch)
	config.set_value(SECTION, "satan_voice_volume", satan_voice_volume)
	config.set_value(SECTION, "microphone_gain", microphone_gain)
	config.set_value(SECTION, "character_appearance", _character_appearance)
	config.set_value(SECTION, "character_creation_completed", character_creation_completed)
	config.save(CONFIG_PATH)


func reset_to_defaults(save_after_reset := true) -> void:
	_cheat_enabled_rarities.assign(CardDatabase.REWARD_RARITIES)
	frame_limit = DEFAULT_FRAME_LIMIT
	language = DEFAULT_LANGUAGE
	fullscreen = DEFAULT_FULLSCREEN
	damage_numbers_enabled = DEFAULT_DAMAGE_NUMBERS_ENABLED
	turn_arrows_enabled = DEFAULT_TURN_ARROWS_ENABLED
	scale_3d = DEFAULT_SCALE_3D
	graphics_options = GRAPHICS_DEFAULTS.duplicate()
	vsync_enabled = true
	show_fps = false
	master_volume = DEFAULT_MASTER_VOLUME
	music_volume = DEFAULT_MUSIC_VOLUME
	sfx_volume = DEFAULT_SFX_VOLUME
	satan_voice_enabled = DEFAULT_SATAN_VOICE_ENABLED
	satan_voice_pitch = DEFAULT_SATAN_VOICE_PITCH
	satan_voice_volume = DEFAULT_SATAN_VOICE_VOLUME
	microphone_gain = DEFAULT_MICROPHONE_GAIN
	apply_settings()
	if save_after_reset:
		save_settings()


func _set_bus_volume(bus_name: StringName, value: float, max_volume := 1.0) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(clampf(value, 0.0001, max_volume)))
	AudioServer.set_bus_mute(index, value <= 0.0)
