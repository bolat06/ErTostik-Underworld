extends SceneTree
## Presses every button of the Qara Qaqpa frontend and checks what it really does:
## main menu, exit dialog, map, info pages, settings (each slider, arrow, section and
## page), saving to disk and the real window size / mode.
## Needs a real window (not --headless, not embedded in the editor):
## godot --path . --script res://ui/tests/settings_full.gd

var app: Node
var game: Node
var checks := 0
var failed := 0

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print(("PASS " if ok else "FAIL ") + label)

func _wait(s: float) -> void:
	await create_timer(s).timeout

## The live, visible, enabled button whose caption (meta / text / tooltip) matches.
func _button(caption: String, index := 0) -> Button:
	var found: Array[Button] = []
	for node in app.menu.find_children("*", "Button", true, false):
		var b := node as Button
		if not b.is_visible_in_tree():
			continue
		if str(b.get_meta("caption", "")) == caption or b.text == caption or b.tooltip_text == caption:
			found.append(b)
	return found[index] if index < found.size() else null

func _press(caption: String, index := 0) -> bool:
	var b := _button(caption, index)
	if b == null or b.disabled:
		print("   (no enabled button: %s)" % caption)
		return false
	b.pressed.emit()
	return true

func _run() -> void:
	game = root.get_node("Game")
	game.save_path = "user://save_test_settings_full.json"
	game.data = game.defaults()
	game.data.sound = false
	game.data.chapter = 4
	game.data.freed = ["zhelayak", "koltausar"]
	game.data.items = ["auction"]
	game.data.gold = 77
	game.save()
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await _wait(.3)
	var store: Node = app.settings_store
	var cfg_path: String = store.path
	app.show_menu()
	app.menu_view.show_menu()
	await _wait(.2)

	# ---------------- main menu
	_check(_press("Баптаулар") and app.screen_id == "settings", "Menu · Баптаулар opens settings")
	app.show_menu()
	app.menu_view.show_menu()
	await _wait(.1)
	_check(_press("Прогресс") and app.screen_id == "map", "Menu · Прогресс opens the map")
	app.show_menu()
	app.menu_view.show_menu()
	await _wait(.1)
	_press("Шығу")
	await _wait(.1)
	_check(app.menu_view._screen == "exit", "Menu · Шығу asks for confirmation")
	_press("Жоқ")
	await _wait(.1)
	_check(app.menu_view._screen == "menu", "Exit · Жоқ returns to the menu")
	_press("Бастау")
	await _wait(.1)
	_check(is_instance_valid(app._modal), "Menu · Бастау with progress asks before a new journey")
	app._close_modal()
	_press("Жалғастыру")
	await _wait(.4)
	_check(is_instance_valid(app.stage) and app.selection == 4, "Menu · Жалғастыру opens the saved chapter")
	app.stage.exit(false)
	await _wait(.6)
	_check(app.screen_id == "menu" and not is_instance_valid(app.stage), "Leaving the chapter returns to the menu")

	# ---------------- map
	app._show_map()
	await _wait(.1)
	for entry in [["Квест", "quests"], ["Жетістіктер", "achievements"], ["Кейіпкерлер", "collection"]]:
		app._show_map()
		await _wait(.05)
		_check(_press(entry[0]) and app.screen_id == entry[1], "Map · %s opens %s" % [entry[0], entry[1]])
		_check(_press("Картаға оралу") and app.screen_id == "map", "%s · Картаға оралу returns to the map" % entry[1])
	app._show_map()
	await _wait(.05)
	_check(_press("Баптаулар") and app.screen_id == "settings", "Map · Баптаулар (left) opens settings")
	_press("Артқа")
	await _wait(.05)
	_check(app.screen_id == "map", "Settings opened from the map returns to the map")
	_check(_press("Баптаулар", 1) and app.screen_id == "settings", "Map · gear (top right) opens settings")
	_press("Артқа")
	await _wait(.05)
	_press("Алтын")
	await _wait(.05)
	_check(is_instance_valid(app._modal), "Map · gold shows the gold info")
	app._close_modal()
	_check(_press("Одақтастар · 2/4") and app.screen_id == "collection", "Map · allies counter opens the collection")
	app._show_map()
	await _wait(.05)
	_check(_press("Квест", 1) and app.screen_id == "quests", "Map · Квест (top) opens quests")
	_check(_press(game.T("auction_title")), "Quests · Байдың базары is available after chapter 4")
	await _wait(.4)
	_check(is_instance_valid(app.stage) and app.auction_active, "Quests · Байдың базары opens the auction")
	app.stage.exit(false)
	await _wait(.6)
	app._show_map()
	await _wait(.05)
	app.map_view._select_level(6)
	await _wait(.05)
	_check(is_instance_valid(app._toast) and not is_instance_valid(app.stage), "Map · locked chapter shows a hint and stays closed")
	app.map_view._select_level(2)
	await _wait(.05)
	_check(is_instance_valid(app._modal), "Map · finished chapter asks before replaying")
	_press("Ойнау")
	await _wait(.4)
	_check(is_instance_valid(app.stage) and app.selection == 2, "Map · replay opens that chapter")
	app.stage.exit(false)
	await _wait(.6)
	app._show_map()
	await _wait(.05)
	_check(_press("← Артқа") and app.screen_id == "menu", "Map · ← Артқа returns to the menu")

	# ---------------- settings: sections and pages
	app._show_settings("menu")
	await _wait(.1)
	var view: Control = app.settings_view
	for entry in [["Графика", "graphics"], ["Басқару", "controls"], ["Дыбыс", "sound"]]:
		_press(entry[0])
		await _wait(.05)
		_check(view.section == entry[1], "Settings · %s highlights its section" % entry[0])
	_check(_press("Пернелерді баптау") and app.screen_id == "controls", "Settings · Пернелерді баптау opens the key list")
	_check(_press("Артқа") and app.screen_id == "settings", "Keys · Артқа returns to settings")
	_check(_press("Жалпы") and app.screen_id == "general", "Settings · Жалпы opens general settings")
	var lang_before := int(game.data.lang)
	_press("Русский")
	await _wait(.05)
	_check(int(game.data.lang) == 1, "General · Русский switches the game language")
	_press("Қазақша")
	await _wait(.05)
	_check(int(game.data.lang) == 0, "General · Қазақша switches back")
	var shake: bool = bool(game.data.shake)
	_press("%s: %s" % [game.T("set_shake"), game.T("set_on" if shake else "set_off")])
	await _wait(.05)
	_check(bool(game.data.shake) != shake, "General · camera shake toggles")
	_press("%s: %s" % [game.T("set_shake"), game.T("set_on" if not shake else "set_off")])
	var sound: bool = bool(game.data.sound)
	_press(game.T("sound_on" if sound else "sound_off").replace(" [M]", ""))
	await _wait(.05)
	_check(bool(game.data.sound) != sound, "General · sound on/off toggles")
	_press(game.T("sound_on" if not sound else "sound_off").replace(" [M]", ""))
	game.data.lang = lang_before
	_check(_press("Артқа") and app.screen_id == "settings", "General · Артқа returns to settings")

	# ---------------- settings: preview, revert
	view = app.settings_view
	var saved: Dictionary = store.current()
	view.sliders["music"].value = 35
	view.sliders["sfx"].value = 45
	view.sliders["voice"].value = 55
	await _wait(.05)
	var master := AudioServer.get_bus_index("Master")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(master), linear_to_db(.55)), "Slider · Жалпы дыбыс changes the master volume at once")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), linear_to_db(.35)), "Slider · Музыка changes the music bus at once")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")), linear_to_db(.45)), "Slider · Дыбыс әсерлері changes the effects bus at once")
	_check(view._unsaved.visible, "Unsaved-changes marker appears")
	view.values.resolution = 0
	view._refresh()
	_press("Келесі", 1)
	await _wait(.5)
	_check(DisplayServer.window_get_size() == Vector2i(1366, 768), "Resolution · → resizes the real window to 1366×768 (%s)" % DisplayServer.window_get_size())
	_press("Келесі", 1)
	await _wait(.5)
	_check(DisplayServer.window_get_size() == Vector2i(1600, 900), "Resolution · → again: 1600×900 (%s)" % DisplayServer.window_get_size())
	_press("Алдыңғы", 1)
	await _wait(.5)
	_check(DisplayServer.window_get_size() == Vector2i(1366, 768), "Resolution · ← goes back to 1366×768")
	_press("Келесі", 2)
	await _wait(.1)
	_check(int(view.values.quality) == 0 and is_equal_approx(root.scaling_3d_scale, .6), "Quality · → wraps to Төмен and lowers the 3D scale")
	_press("Алдыңғы", 2)
	await _wait(.1)
	_check(int(view.values.quality) == 2 and is_equal_approx(root.scaling_3d_scale, 1.0), "Quality · ← back to Жоғары")
	_press("Келесі", 0)
	await _wait(.6)
	_check(DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN], "Screen mode · → goes fullscreen")
	_check(view.option_arrows["resolution"][0].disabled, "Resolution arrows are off in fullscreen")
	_press("Алдыңғы", 0)
	await _wait(.6)
	_check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_size() == Vector2i(1366, 768), "Screen mode · ← back to the chosen window")
	_press("Артқа")
	await _wait(.5)
	_check(store.current() == saved, "Артқа discards every unsaved change")
	_check(DisplayServer.window_get_size() == store.RESOLUTIONS[int(saved.resolution)], "Артқа restores the saved window size")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(master), linear_to_db(float(saved.voice) / 100.0)), "Артқа restores the saved master volume")

	# ---------------- settings: save and reload from disk
	app._show_settings("menu")
	await _wait(.1)
	view = app.settings_view
	view.sliders["music"].value = 40
	view.sliders["sfx"].value = 60
	view.sliders["voice"].value = 70
	view.values.resolution = 2
	view.values.quality = 1
	view._refresh()
	view.changed.emit(view.values.duplicate())
	_press("Сақтау")
	await _wait(.5)
	_check(app.screen_id == "menu" and is_instance_valid(app._toast), "Сақтау stores and confirms")
	_check(DisplayServer.window_get_size() == Vector2i(1600, 900), "Saved resolution stays applied (%s)" % DisplayServer.window_get_size())
	game.load_save()
	var reloaded: Node = (load("res://ui/integration/settings_store.gd") as GDScript).new()
	reloaded.path = cfg_path
	root.add_child(reloaded)
	await _wait(.1)
	var again: Dictionary = reloaded.current()
	_check(int(again.music) == 40 and int(again.sfx) == 60 and int(again.voice) == 70, "After restart: volumes come back from disk")
	_check(int(again.resolution) == 2 and int(again.quality) == 1 and int(again.mode) == 0, "After restart: screen and quality come back from disk")
	app._show_settings("menu")
	await _wait(.1)
	_check(int(app.settings_view.values.resolution) == 2 and int(app.settings_view.values.music) == 40, "Settings screen shows the saved values")
	reloaded.queue_free()
	# restore the defaults for the next run
	store.apply_values({"music": 80, "sfx": 80, "voice": 100, "mode": 0, "resolution": 0, "quality": 2})
	app._back_from_settings()
	await _wait(.3)

	# ---------------- title
	app.menu_view.show_title()
	await _wait(.1)
	_press("Тіл")
	await _wait(.3)
	_check(app.menu_view._languages_open, "Title · Тіл opens the languages")
	_press("English")
	await _wait(.5)
	_check(int(game.data.lang) == 2 and not app.menu_view._languages_open, "Title · English is chosen and the list folds back")
	_press("Тіл")
	await _wait(.3)
	_press("Қазақша")
	await _wait(.5)
	_check(int(game.data.lang) == 0, "Title · Қазақша is chosen")

	print("SETTINGS_FULL: %d checks, %d failures" % [checks, failed])
	quit(0 if failed == 0 else 1)
