extends SceneTree
## Checks that window mode, resolution and quality really change the running game.
## Needs a display: godot --script res://ui/tests/display_settings.gd

var checks := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game: Node = root.get_node("Game")
	var original_path: String = game.save_path
	var original_data: Dictionary = game.data.duplicate(true)
	game.save_path = "user://save_display_test.json"
	game.data = game.defaults()
	game.data.sound = false
	var campaign: Node = (load("res://ui/integration/campaign_ui.tscn") as PackedScene).instantiate()
	root.add_child(campaign)
	await _wait(0.3)
	var store: Node = campaign.settings_store
	var saved: Dictionary = store.values.duplicate()
	campaign._show_settings("menu")
	await _wait(0.2)
	var view: Control = campaign.settings_view
	view.values.resolution = 0
	view._cycle("resolution", 1)
	await _wait(0.5)
	_check(DisplayServer.window_get_size() == Vector2i(1366, 768), "Resolution arrow resizes the window at once: %s" % DisplayServer.window_get_size())
	view._cycle("quality", -view.values.quality)
	await _wait(0.1)
	_check(is_equal_approx(root.scaling_3d_scale, 0.6) and root.msaa_3d == Viewport.MSAA_DISABLED, "Low quality lowers render scale and AA")
	view.values.quality = 1
	view._cycle("quality", 1)
	await _wait(0.1)
	_check(is_equal_approx(root.scaling_3d_scale, 1.0) and root.msaa_3d == Viewport.MSAA_2X, "High quality equals the project defaults (full scale, MSAA 2x)")
	view._cycle("mode", 1)
	await _wait(0.6)
	_check(DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN], "Screen mode arrow switches to fullscreen")
	view._cycle("mode", 1)
	await _wait(0.6)
	_check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED, "Screen mode arrow returns to a window")
	campaign._back_from_settings()
	await _wait(0.5)
	_check(DisplayServer.window_get_size() == store.RESOLUTIONS[int(saved.resolution)], "Back restores the saved window size")
	_check(store.values == saved, "Back does not store previewed choices")
	campaign._show_settings("menu")
	await _wait(0.2)
	campaign.settings_view.values.resolution = 2
	campaign.settings_view._cycle("resolution", 0)
	campaign._save_settings(campaign.settings_view.values.duplicate())
	await _wait(0.5)
	_check(int(store.values.resolution) == 2 and DisplayServer.window_get_size().x >= 1600, "Save keeps the chosen resolution: %s" % DisplayServer.window_get_size())
	store.apply_values(saved)
	campaign.queue_free()
	await _wait(0.1)
	game.save_path = original_path
	game.data = original_data
	print("DISPLAY_SETTINGS: %d checks, %d failures" % [checks, failed])
	quit(0 if failed == 0 else 1)

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
	print(("PASS " if condition else "FAIL ") + label)
