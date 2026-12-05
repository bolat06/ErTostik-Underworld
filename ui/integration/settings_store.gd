extends Node
## Settings behind the Qara Qaqpa settings screen.
## Music and effects use the game's own fields (Game.data.music_vol / sfx_vol, applied by
## Sfx.apply_volumes), so the in-game pause sliders and this screen always agree.
## Master volume, window mode, resolution and graphics quality live in a separate file.
## Keys are not rebindable: the game reads fixed physical keys.

const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const DISPLAY_DEFAULTS := {"voice": 100, "mode": 0, "resolution": 0, "quality": 2}

var values: Dictionary = {}
var path := "user://qara_qaqpa_ui.cfg"
var last_error := OK

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Game.test_role.is_empty():
		path = "user://qara_qaqpa_ui_test_%s.cfg" % Game.test_role
	load_settings()

func load_settings() -> void:
	values = DISPLAY_DEFAULTS.duplicate()
	var config := ConfigFile.new()
	if config.load(path) == OK:
		for key in DISPLAY_DEFAULTS:
			values[key] = config.get_value("display_audio", key, DISPLAY_DEFAULTS[key])
	_read_game_volumes()
	values = _sanitize(values, values)
	_apply(values)

## Current values, with music/effects read from the game save.
func current() -> Dictionary:
	_read_game_volumes()
	return values.duplicate()

func apply_values(new_values: Dictionary, persist := true) -> Error:
	values = _sanitize(new_values, values)
	Game.data.music_vol = float(values.music) / 100.0
	Game.data.sfx_vol = float(values.sfx) / 100.0
	_apply(values)
	if not persist:
		return OK
	Game.save()
	return save_settings()

## Shows unsaved choices immediately (sound, window, quality) without storing them.
func preview(new_values: Dictionary) -> void:
	_apply(_sanitize(new_values, values))

## Restores the last saved settings after an unsaved preview.
func revert() -> void:
	_apply(values)

## True when the game runs inside the editor's Game tab, where the window
## cannot change its size or mode.
func window_locked() -> bool:
	return Engine.has_method("is_embedded_in_editor") and bool(Engine.call("is_embedded_in_editor"))

## Largest window size the current monitor can show (usable area, without the taskbar).
func max_window() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i(100000, 100000)
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	return usable.size if usable.size.x > 0 else Vector2i(100000, 100000)

func save_settings() -> Error:
	var config := ConfigFile.new()
	for key in DISPLAY_DEFAULTS:
		config.set_value("display_audio", key, values[key])
	last_error = config.save(path)
	return last_error

func _read_game_volumes() -> void:
	values.music = roundi(clampf(float(Game.data.get("music_vol", .8)), 0.0, 1.0) * 100.0)
	values.sfx = roundi(clampf(float(Game.data.get("sfx_vol", .8)), 0.0, 1.0) * 100.0)

func _sanitize(new_values: Dictionary, base: Dictionary) -> Dictionary:
	var result := base.duplicate()
	for key in ["music", "sfx", "voice", "mode", "resolution", "quality"]:
		if new_values.has(key):
			var maximum := 100 if key in ["music", "sfx", "voice"] else (1 if key == "mode" else (RESOLUTIONS.size() - 1 if key == "resolution" else 2))
			result[key] = clampi(int(new_values[key]), 0, maximum)
	return result

func _apply(v: Dictionary) -> void:
	# Music / effects through the game's own buses, exactly like its pause sliders.
	var saved_music: float = float(Game.data.get("music_vol", .8))
	var saved_sfx: float = float(Game.data.get("sfx_vol", .8))
	Game.data.music_vol = float(v.music) / 100.0
	Game.data.sfx_vol = float(v.sfx) / 100.0
	Sfx.apply_volumes()
	if v != values:
		# A preview must not leak into the save until "Сақтау".
		Game.data.music_vol = saved_music
		Game.data.sfx_vol = saved_sfx
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(master, linear_to_db(maxf(float(v.voice) / 100.0, .0001)))
	AudioServer.set_bus_mute(master, int(v.voice) == 0)
	_apply_quality(int(v.quality))
	if DisplayServer.get_name() == "headless" or window_locked():
		return
	if int(v.mode) == 1:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var desired: Vector2i = RESOLUTIONS[int(v.resolution)]
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	if usable.size.x > 0:
		desired = Vector2i(mini(desired.x, usable.size.x), mini(desired.y, usable.size.y))
	if DisplayServer.window_get_size() != desired:
		DisplayServer.window_set_size(desired)
		if usable.size.x > 0:
			DisplayServer.window_set_position(usable.position + (usable.size - desired) / 2)

## Low / Medium / High: 3D render scale, anti-aliasing, texture filtering and shadow maps.
## High equals the project's own defaults (MSAA 2x, full scale, 4x anisotropy, default
## shadow maps), so by default the game looks exactly as before.
func _apply_quality(level: int) -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X][level]
	viewport.scaling_3d_scale = [0.6, 0.8, 1.0][level]
	viewport.anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X][level]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][level], true)
	viewport.positional_shadow_atlas_size = [1024, 2048, 2048][level]
