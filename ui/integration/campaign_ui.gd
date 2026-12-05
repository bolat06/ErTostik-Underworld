extends "res://scripts/campaign.gd"
const UiTr = preload("res://ui/integration/ui_tr.gd")
## Qara Qaqpa design layer for the Er Tostik campaign.
## Only the screens around the game change: launch sequence, main menu, map, settings and
## information pages. Starting, continuing, restarting and finishing chapters, the auction,
## saving and the in-chapter pause are the unchanged base campaign (scripts/campaign.gd).

const UiStyle = preload("res://ui/integration/palette.gd")
const SettingsStore = preload("res://ui/integration/settings_store.gd")
const GameplaySkin = preload("res://ui/integration/gameplay_skin.gd")
const MenuScene = preload("res://ui/menu/main_menu.tscn")
const MapScene = preload("res://ui/world_map/world_map.tscn")
const SettingsScene = preload("res://ui/settings/settings.tscn")
const DESIGN_SIZE := Vector2(1920, 1080)
const MAP_IDS := ["E", "D", "C", "B", "A", "S", "S+"]
const ALLY_NAMES := {"zhelayak": "Желаяқ", "koltausar": "Көлтаусар", "sakkulak": "Саққұлақ", "tolagay": "Толағай"}
const ALLY_ASSETS := {"zhelayak": "zhelayak", "koltausar": "koltausar", "sakkulak": "sakkulak", "tolagay": "tolagai"}
const MUSIC_CREDIT := "Music: \"Exotic Battle\", \"Drums of the Deep\" Kevin MacLeod (incompetech.com), CC BY 4.0 · Paul Wortmann, cynicmusic (CC0) · vjgalaxy, Basker_Score (Pixabay)"

var settings_store: Node
var gameplay_skin: Node
var screen_id := "menu"
var menu_view: Control
var map_view: Control
var settings_view: Control
var last_backup_path := ""
var _ui_layer: CanvasLayer
var _canvas: Control
var _backdrop: ColorRect
var _modal: Control
var _toast: Label
var _first_open := true
var _settings_origin := "menu"
var _pending_settings: Dictionary = {}
var _focus_before_modal: Control
var _toast_serial := 0
var _window_hint_shown := false

func _ready() -> void:
	_apply_ui_font()
	settings_store = SettingsStore.new()
	settings_store.name = "SettingsStore"
	add_child(settings_store)
	gameplay_skin = GameplaySkin.new()
	gameplay_skin.name = "GameplaySkin"
	add_child(gameplay_skin)
	get_tree().node_added.connect(func(n: Node) -> void: if n is Label or n is Button: UiTr.translate_node.call_deferred(n))
	show_menu()

## Labels across the game read Game.font: give them PT Sans (full Kazakh alphabet).
func _apply_ui_font() -> void:
	Game.font = UiStyle.SANS

func _ensure_ui() -> void:
	if is_instance_valid(_ui_layer):
		return
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "QaraQaqpaUI"
	_ui_layer.layer = 70
	add_child(_ui_layer)
	menu = Control.new()
	menu.name = "Frontend"
	_ui_layer.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop = ColorRect.new()
	_backdrop.color = Color("020b0c")
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	menu.add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas = Control.new()
	_canvas.name = "DesignCanvas1920"
	_canvas.size = DESIGN_SIZE
	_canvas.theme = Theme.new()
	_canvas.theme.default_font = UiStyle.SANS
	menu.add_child(_canvas)
	get_viewport().size_changed.connect(_fit_ui)
	_fit_ui()

func _fit_ui() -> void:
	if not is_instance_valid(_canvas):
		return
	var extent := get_viewport().get_visible_rect().size
	var factor := minf(extent.x / DESIGN_SIZE.x, extent.y / DESIGN_SIZE.y)
	_canvas.size = DESIGN_SIZE
	_canvas.scale = Vector2.ONE * factor
	_canvas.position = (extent - DESIGN_SIZE * factor) * .5

func _clear_screen(next: String) -> void:
	_ensure_ui()
	for child in _canvas.get_children():
		_canvas.remove_child(child)
		child.queue_free()
	menu_view = null
	map_view = null
	settings_view = null
	_modal = null
	_toast = null
	screen_id = next
	menu.modulate.a = 1.0
	menu.show()

func _mount(view: Control) -> void:
	_canvas.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _has_progress() -> bool:
	return int(Game.data.chapter) > 0 or not Game.data.items.is_empty() or not Game.data.freed.is_empty()

func _progress_percent() -> int:
	return roundi(clampf(float(Game.data.chapter) / float(LEVELS.size()), 0.0, 1.0) * 100.0)

# ------------------------------------------------------------------ main menu

func show_menu() -> void:
	if is_instance_valid(stage):
		return
	Sfx.play_music("menu")
	_clear_screen("menu")
	menu_view = MenuScene.instantiate()
	_mount(menu_view)
	menu_view.set_locale(Game.LANGS[clampi(int(Game.data.lang), 0, 2)])
	menu_view.set_save_state(_has_progress(), _progress_percent())
	menu_view.new_game_requested.connect(_request_new_game)
	menu_view.continue_requested.connect(_menu_continue)
	menu_view.settings_requested.connect(_show_settings.bind("menu"))
	menu_view.progress_requested.connect(_show_map)
	menu_view.language_changed.connect(_set_language)
	menu_view.exit_requested.connect(_quit_game)
	menu_view.menu_shown.connect(_label_menu_buttons)
	# Launch: studio logo -> title -> intro video -> menu. Automated runs (no display) and
	# returns from a chapter go straight to the menu.
	if not _first_open or DisplayServer.get_name() == "headless":
		menu_view.show_menu()
	_first_open = false
	if int(Game.data.chapter) >= LEVELS.size():
		_show_toast(Game.T("campaign_victory"))

## The menu artwork carries the captions; the invisible buttons get the game's own wording
## for screen readers, tooltips and the project's automated checks.
func _label_menu_buttons() -> void:
	if not is_instance_valid(menu_view) or menu_view._buttons.size() < 2:
		return
	var labels := [Game.T("campaign_start"), Game.T("campaign_continue")]
	for i in 2:
		var button: Button = menu_view._buttons[i]
		button.text = labels[i]
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(state, Color.TRANSPARENT)

func _menu_continue() -> void:
	if int(Game.data.chapter) >= LEVELS.size():
		_show_toast("Сапар аяқталды. Тарауларды «Прогресс» картасынан қайта ойнай аласыз.")
	else:
		_continue()

func _set_language(locale: String) -> void:
	var index := Game.LANGS.find(locale)
	if index < 0:
		return
	Game.data.lang = index
	Game.save()
	if is_instance_valid(menu_view):
		menu_view.set_locale(locale)

func _request_new_game() -> void:
	if not _has_progress():
		_continue()
		return
	_confirm("Жаңа сапар", "Ойынды бірінші тараудан бастайсыз. Қазіргі сақтаудың резервтік көшірмесі жасалады.", "Бастау", _start_new_game)

func _start_new_game() -> void:
	if is_instance_valid(stage):
		return
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "")
	last_backup_path = Game.save_path.get_basename() + "_before_new_game_" + stamp + ".json"
	var backup := FileAccess.open(last_backup_path, FileAccess.WRITE)
	if backup == null:
		_show_toast("Сақтаудың көшірмесі жасалмады. Жаңа сапар басталған жоқ.")
		return
	backup.store_string(JSON.stringify(Game.data))
	backup.close()
	var keep := {}
	for key in ["lang", "sound", "music_vol", "sfx_vol", "shake", "hitstop"]:
		if Game.data.has(key):
			keep[key] = Game.data[key]
	Game.data = Game.defaults()
	for key in keep:
		Game.data[key] = keep[key]
	Game.save()
	_close_modal()
	_continue()

func _quit_game() -> void:
	Game.save()
	get_tree().quit()

# ------------------------------------------------------------------ chapters (base logic)

func open_chapter(index: int, follow_story := true) -> void:
	_close_modal()
	super.open_chapter(index, follow_story)
	_attach_gameplay()

func _open_auction_replay() -> void:
	_close_modal()
	super._open_auction_replay()
	_attach_gameplay()

func _attach_gameplay() -> void:
	if not is_instance_valid(stage):
		return
	screen_id = "gameplay"
	gameplay_skin.attach_stage(stage)

func _chapter_names() -> Array:
	var names: Array = []
	for key in TITLES:
		names.append(Game.T(key))
	return names

# ------------------------------------------------------------------ map

func _show_map() -> void:
	_clear_screen("map")
	map_view = MapScene.instantiate()
	_mount(map_view)
	map_view.set_campaign_state(int(Game.data.chapter), _chapter_names(), int(Game.data.gold), 1, 0, 1)
	map_view.set_allies_count(Game.data.freed.size())
	map_view.level_requested.connect(_map_level_requested)
	map_view.locked_level_requested.connect(func(_id: String): _show_toast("Алдымен алдыңғы тарауды аяқтаңыз."))
	map_view.navigation_requested.connect(_map_navigation)
	map_view.back_requested.connect(show_menu)

func _map_level_requested(id: String) -> void:
	var index := MAP_IDS.find(id)
	if index < 0 or index > int(Game.data.chapter):
		return
	if index == int(Game.data.chapter) and index < LEVELS.size():
		_continue()
	else:
		# Same as the original "Unlocked chapters" list: the chapter opens again.
		_confirm(_chapter_names()[index], "Бұл тарауды қайта ойнайсыз. Жиналған прогресс сақталады.", "Ойнау", func():
			_close_modal()
			open_chapter(index, false))

func _map_navigation(section: String) -> void:
	match section:
		"settings": _show_settings("map")
		"collection", "gems": _show_collection()
		"quests", "mail": _show_quests()
		"achievements": _show_achievements()
		"gold": _info("Алтын", UiTr.t("Сізде %d алтын бар. Алтынды сапарда тауып, Байдың базарында жұмсай аласыз.") % int(Game.data.gold))

# ------------------------------------------------------------------ settings

func _show_settings(return_to: String = "menu") -> void:
	_settings_origin = return_to
	_clear_screen("settings")
	settings_view = SettingsScene.instantiate()
	settings_view.max_window = settings_store.max_window()
	_mount(settings_view)
	settings_view.set_values(_pending_settings if not _pending_settings.is_empty() else settings_store.current(), settings_store.current())
	var master_caption: Label = settings_view.label_patch(Rect2(.367, .350, .158, .040), "Жалпы дыбыс", 30, Color("011414"))
	master_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	settings_view.changed.connect(_preview_settings)
	settings_view.saved.connect(_save_settings)
	settings_view.back_requested.connect(_back_from_settings)
	settings_view.controls_requested.connect(_open_controls_from_settings)
	settings_view.general_requested.connect(_open_general_from_settings)

func _preview_settings(values: Dictionary) -> void:
	var before: Dictionary = settings_store.values
	settings_store.preview(values)
	var window_changed := int(values.get("mode", 0)) != int(before.mode) or int(values.get("resolution", 0)) != int(before.resolution)
	if window_changed and settings_store.window_locked() and not _window_hint_shown:
		_window_hint_shown = true
		_info("Терезе редактор ішінде", "Ойын Godot редакторының Game қойындысына ендірілген, сондықтан терезе өлшемі мен толық экран мұнда өзгермейді. Game қойындысының жоғарғы жағындағы «Embed Game on Next Play» белгісін алып тастап, F5 қайта басыңыз. Экспортталған ойында баптау бірден жұмыс істейді. Графика сапасы мен дыбыс қазір де өзгереді.")

func _save_settings(values: Dictionary) -> void:
	if settings_store.apply_values(values) != OK:
		_show_toast("Баптауларды сақтау мүмкін болмады.")
		return
	_pending_settings.clear()
	_back_from_settings()
	_show_toast("Баптаулар сақталды.")

func _back_from_settings() -> void:
	if screen_id == "settings":
		settings_store.revert()
	_pending_settings.clear()
	if _settings_origin == "map":
		_show_map()
	else:
		show_menu()

func _open_controls_from_settings() -> void:
	_pending_settings = settings_view.values.duplicate(true)
	_show_controls()

func _open_general_from_settings() -> void:
	_pending_settings = settings_view.values.duplicate(true)
	_show_general()

# ------------------------------------------------------------------ pages

func _show_controls() -> void:
	var column := _page("controls", "Басқару", "Ойындағы пернелер")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 12)
	column.add_child(grid)
	for entry in Game.T("pause_keys").split(" · "):
		var parts: PackedStringArray = entry.split(" — ", true, 1)
		var row := HBoxContainer.new()
		row.custom_minimum_size.x = 590
		row.add_theme_constant_override("separation", 14)
		grid.add_child(row)
		var cap := UiStyle.label(parts[0].strip_edges(), 24, UiStyle.CREAM, UiStyle.SANS)
		var cap_box := UiStyle.box(UiStyle.PANEL, Color(UiStyle.CREAM, .45), 10, 0)
		cap_box.content_margin_left = 14
		cap_box.content_margin_right = 14
		cap_box.content_margin_top = 4
		cap_box.content_margin_bottom = 4
		cap_box.border_width_bottom = 4
		cap.add_theme_stylebox_override("normal", cap_box)
		cap.custom_minimum_size.x = 150
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(cap)
		var text := UiStyle.label(parts[1].strip_edges() if parts.size() > 1 else "", 26, UiStyle.CREAM)
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(text)
	var mouse := _body(column, "Тінтуір: курсор соққы бағытын көрсетеді · сол батырма — қылыш · оң батырма — сиқыр. Esc — кідіріс.", UiStyle.MUTED)
	mouse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer(column).add_child(UiStyle.button("Артқа", _show_settings.bind(_settings_origin), true))

func _show_general() -> void:
	var column := _page("general", "Жалпы", "Qara Qaqpa · Baursak Overflow")
	var language_card := _card(column)
	language_card.add_child(UiStyle.label("Ойын тілі", 30, UiStyle.LIME, UiStyle.SERIF))
	var languages := HBoxContainer.new()
	languages.add_theme_constant_override("separation", 18)
	language_card.add_child(languages)
	var names := ["Қазақша", "Русский", "English"]
	for i in range(3):
		var code: String = Game.LANGS[i]
		var choice := UiStyle.button(names[i], func():
			_set_language(code)
			_show_general(), i == int(Game.data.lang))
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		languages.add_child(choice)
	_body(language_card, "Сюжет, диалогтар және ойын ішіндегі жазулар таңдалған тілде көрсетіледі. Суреттерге салынған мәзір жазулары қазақша.", UiStyle.MUTED)
	var game_card := _card(column)
	game_card.add_child(UiStyle.label("Ойын", 30, UiStyle.LIME, UiStyle.SERIF))
	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 18)
	game_card.add_child(toggles)
	var shake: bool = bool(Game.data.get("shake", true))
	var shake_button := UiStyle.button("%s: %s" % [Game.T("set_shake"), Game.T("set_on" if shake else "set_off")], func():
		Game.data.shake = not bool(Game.data.get("shake", true))
		Game.save()
		_show_general(), shake)
	shake_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggles.add_child(shake_button)
	var sound: bool = bool(Game.data.get("sound", true))
	var sound_button := UiStyle.button(Game.T("sound_on" if sound else "sound_off").replace(" [M]", ""), func():
		Sfx.set_enabled(not bool(Game.data.get("sound", true)))
		_show_general(), sound)
	sound_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggles.add_child(sound_button)
	# Attribution required by the CC BY 4.0 music licence (full list in CREDITS.md).
	var credits := _card(column)
	credits.add_child(UiStyle.label("Музыка", 26, UiStyle.LIME, UiStyle.SERIF))
	_body(credits, MUSIC_CREDIT, UiStyle.MUTED).add_theme_font_size_override("font_size", 21)
	_footer(column).add_child(UiStyle.button("Артқа", _show_settings.bind(_settings_origin), true))

func _show_quests() -> void:
	var column := _page("quests", "Квест", Game.T("campaign_subtitle"))
	var chapter: int = clampi(int(Game.data.chapter), 0, LEVELS.size())
	var names := _chapter_names()
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	column.add_child(list)
	for i in range(LEVELS.size()):
		var done := i < chapter
		var current := i == chapter
		var row_panel := PanelContainer.new()
		var row_style := UiStyle.box(Color("0d4038") if current else UiStyle.PANEL_SOFT, UiStyle.LIME if current else Color(UiStyle.LINE, .7), 18, 0)
		row_style.content_margin_left = 18
		row_style.content_margin_right = 22
		row_style.content_margin_top = 8
		row_style.content_margin_bottom = 8
		row_panel.add_theme_stylebox_override("panel", row_style)
		list.add_child(row_panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		row_panel.add_child(row)
		var number := UiStyle.label(str(i + 1), 26, UiStyle.INK if (done or current) else UiStyle.MUTED, UiStyle.SERIF)
		number.custom_minimum_size = Vector2(46, 46)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.LIME if current else (UiStyle.LIME_SOFT if done else UiStyle.INK), Color.TRANSPARENT if (done or current) else UiStyle.LINE, 23, 0))
		row.add_child(number)
		var title := UiStyle.label(str(names[i]), 28, UiStyle.CREAM if (done or current) else UiStyle.MUTED)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(title)
		row.add_child(UiStyle.chip("✓ Өтілді" if done else ("Ағымдағы" if current else "Жабық"), UiStyle.LIME if (done or current) else UiStyle.MUTED, 21))
	var secrets := 0
	for style in ["mine", "lake", "shadow", "prison", "surface"]:
		if Game.data.route_loot.has(style + ":chapter"):
			secrets += 1
	var stats := _body(column, Game.T("menu_progress", [_progress_percent(), secrets, 5, Game.data.freed.size()]), UiStyle.MUTED)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var footer := _footer(column)
	if int(Game.data.chapter) >= 4:
		footer.add_child(UiStyle.button(Game.T("auction_title"), _open_auction_replay))
	footer.add_child(UiStyle.button("Картаға оралу", _show_map, true))

func _show_achievements() -> void:
	var column := _page("achievements", "Жетістіктер", "Сапарда орындалған нақты мақсаттар")
	var secrets := 0
	for style in ["mine", "lake", "shadow", "prison", "surface"]:
		if Game.data.route_loot.has(style + ":chapter"):
			secrets += 1
	var rows := [
		["Алғашқы сапар", int(Game.data.chapter) >= 1, "icon_portal", "Жер асты қақпасынан өту"],
		["Құпия сандықтар", secrets >= 5, "icon_chest", UiTr.t("Бес құпия сандықты табу (%d / 5)") % secrets],
		["Базардан өту", Game.data.items.has("auction"), "icon_auction", "Байдың аукционына қатысу"],
		["Төрт одақтас", Game.data.freed.size() >= 4, "icon_dialogue", "Барлық батырларды босату"],
		["Толағайды құтқару", Game.data.freed.has("tolagay"), "icon_ability_tolagai", "Түрмеден алып батырды шығару"],
		["Дүлей жынды жеңу", int(Game.data.chapter) >= LEVELS.size(), "icon_attack", "Жер бетіне жол ашу"],
	]
	var unlocked_count := 0
	for entry in rows:
		if entry[1]:
			unlocked_count += 1
	column.add_child(UiStyle.chip(UiTr.t("%d / %d ашылды") % [unlocked_count, rows.size()], UiStyle.LIME, 22))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 16)
	column.add_child(grid)
	for entry in rows:
		var got: bool = entry[1]
		var tile := PanelContainer.new()
		tile.custom_minimum_size = Vector2(560, 0)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel", UiStyle.box(Color("0d4038") if got else UiStyle.PANEL_SOFT, UiStyle.LIME if got else Color(UiStyle.LINE, .7), 20, 18))
		grid.add_child(tile)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		tile.add_child(row)
		var icon := UiStyle.picture("res://art/ui/%s.png" % entry[2], Vector2(64, 64))
		icon.modulate = Color.WHITE if got else Color(.35, .45, .42, .8)
		row.add_child(icon)
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", 2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		text.add_child(UiStyle.label(str(entry[0]), 28, UiStyle.CREAM if got else UiStyle.MUTED))
		text.add_child(UiStyle.label(str(entry[3]), 21, UiStyle.MUTED if got else Color(UiStyle.MUTED, .65)))
		var mark := UiStyle.label("✓" if got else "○", 30, UiStyle.LIME if got else Color(UiStyle.MUTED, .5))
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(mark)
	_footer(column).add_child(UiStyle.button("Картаға оралу", _show_map, true))

func _show_collection() -> void:
	var column := _page("collection", "Одақтастар мен заттар", "Сапарда құтқарылған батырлар")
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	column.add_child(row)
	for id in ALLY_NAMES:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(290, 0)
		var freed: bool = Game.data.freed.has(id)
		card.add_theme_stylebox_override("panel", UiStyle.box(Color("0d4038") if freed else UiStyle.PANEL_SOFT, UiStyle.LIME if freed else Color(UiStyle.LINE, .7), 24, 18))
		row.add_child(card)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", 10)
		card.add_child(stack)
		var portrait := UiStyle.picture("res://ui/characters/avatars/avatar_%s.png" % ALLY_ASSETS[id], Vector2(230, 210))
		portrait.modulate = Color.WHITE if freed else Color(.30, .40, .38)
		stack.add_child(portrait)
		var name_label := UiStyle.label(ALLY_NAMES[id], 30, UiStyle.CREAM, UiStyle.SERIF)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(name_label)
		stack.add_child(UiStyle.chip("Босатылды" if freed else "Әлі табылмады", UiStyle.LIME if freed else UiStyle.MUTED, 20))
	var item_names := {"prologue_tumar": "Тумар", "key": "Кілт", "shield": "Қалқан", "auction": "Базардан өтті", "chest_opened": "Сандық ашылды"}
	var item_icons := {"prologue_tumar": "icon_shield", "key": "icon_key", "shield": "icon_shield", "auction": "icon_auction", "chest_opened": "icon_chest"}
	var items_card := _card(column)
	items_card.add_child(UiStyle.label("Заттар", 28, UiStyle.LIME, UiStyle.SERIF))
	var items := HFlowContainer.new()
	items.add_theme_constant_override("h_separation", 14)
	items.add_theme_constant_override("v_separation", 10)
	items_card.add_child(items)
	for item in Game.data.items:
		var entry := HBoxContainer.new()
		entry.add_theme_constant_override("separation", 8)
		entry.add_child(UiStyle.picture("res://art/ui/%s.png" % str(item_icons.get(item, "icon_chest")), Vector2(36, 36)))
		entry.add_child(UiStyle.chip(str(item_names.get(item, item)), UiStyle.CREAM, 21))
		items.add_child(entry)
	if Game.data.items.is_empty():
		_body(items_card, "Сапарда заттар әлі алынған жоқ.", UiStyle.MUTED)
	_footer(column).add_child(UiStyle.button("Картаға оралу", _show_map, true))

func _page(id: String, heading: String, subtitle: String = "") -> VBoxContainer:
	_clear_screen(id)
	var backdrop := UiStyle.Backdrop.new()
	_canvas.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var holder := CenterContainer.new()
	_canvas.add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1300, 0)
	var style := UiStyle.box(Color(UiStyle.INK, .96), Color(UiStyle.LIME, .5), 32, 48, true)
	style.content_margin_top = 36
	style.content_margin_bottom = 40
	panel.add_theme_stylebox_override("panel", style)
	holder.add_child(panel)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 20)
	panel.add_child(column)
	var kicker := UiStyle.label("QARA QAQPA", 20, UiStyle.LIME_SOFT)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(kicker)
	column.add_child(UiStyle.heading(heading, 56))
	column.add_child(UiStyle.ornament(460))
	if not subtitle.is_empty():
		var sub := _body(column, subtitle, UiStyle.MUTED)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return column

func _card(parent: Control) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL_SOFT, Color(UiStyle.LINE, .8), 22, 26))
	parent.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	card.add_child(stack)
	return stack

func _footer(parent: Control) -> HBoxContainer:
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	parent.add_child(gap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	parent.add_child(row)
	return row

func _body(parent: Control, text: String, color: Color = UiStyle.CREAM) -> Label:
	var label := UiStyle.label(text, 27, color, UiStyle.BODY)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

# ------------------------------------------------------------------ modal and toast

func _confirm(heading: String, text: String, positive: String, action: Callable) -> void:
	_close_modal()
	_ensure_ui()
	_focus_before_modal = get_viewport().gui_get_focus_owner()
	_modal = Control.new()
	_canvas.add_child(_modal)
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, .02, .02, .8)
	_modal.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var holder := CenterContainer.new()
	_modal.add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 0)
	var style := UiStyle.box(UiStyle.INK, UiStyle.LIME, 30, 52, true)
	style.content_margin_top = 40
	style.content_margin_bottom = 44
	panel.add_theme_stylebox_override("panel", style)
	holder.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	panel.add_child(column)
	column.add_child(UiStyle.heading(heading, 44))
	column.add_child(UiStyle.ornament(360))
	var message := _body(column, text)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var buttons := _footer(column)
	var cancel := UiStyle.button("Артқа", _close_modal)
	var accept := UiStyle.button(positive, action, true)
	for button in [cancel, accept]:
		button.custom_minimum_size = Vector2(300, 70)
		buttons.add_child(button)
	for button in [cancel, accept]:
		var other: Button = accept if button == cancel else cancel
		button.focus_next = button.get_path_to(other)
		button.focus_previous = button.get_path_to(other)
		button.focus_neighbor_left = button.get_path_to(other)
		button.focus_neighbor_right = button.get_path_to(other)
		button.focus_neighbor_top = button.get_path_to(other)
		button.focus_neighbor_bottom = button.get_path_to(other)
	cancel.grab_focus.call_deferred()

func _close_modal() -> void:
	if is_instance_valid(_modal):
		_canvas.remove_child(_modal)
		_modal.queue_free()
	_modal = null
	if is_instance_valid(_focus_before_modal) and _focus_before_modal.is_inside_tree() and _focus_before_modal.is_visible_in_tree():
		_focus_before_modal.grab_focus()
	_focus_before_modal = null

func _info(heading: String, text: String) -> void:
	_confirm(heading, text, "Түсінікті", _close_modal)

func _show_toast(message: String) -> void:
	if not is_instance_valid(_canvas):
		return
	if is_instance_valid(_toast):
		_toast.queue_free()
	_toast = UiStyle.label("◆  " + message, 26, UiStyle.CREAM, UiStyle.SANS)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var style := UiStyle.box(Color(UiStyle.INK, .97), UiStyle.LIME, 32, 0, true)
	style.content_margin_left = 34
	style.content_margin_right = 34
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	_toast.add_theme_stylebox_override("normal", style)
	_canvas.add_child(_toast)
	var extent := _toast.get_minimum_size()
	extent.x = minf(extent.x, 1500.0)
	_toast.size = extent
	var bottom := 905.0 if screen_id == "map" else 1030.0
	_toast.position = Vector2((DESIGN_SIZE.x - extent.x) * .5, bottom - extent.y)
	_toast.modulate.a = 0.0
	create_tween().tween_property(_toast, "modulate:a", 1.0, .18)
	_toast_serial += 1
	var serial := _toast_serial
	await get_tree().create_timer(4.0, true).timeout
	if serial == _toast_serial and is_instance_valid(_toast):
		_toast.queue_free()
		_toast = null

# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	# In a chapter, Esc belongs to the chapter's own pause menu.
	if is_instance_valid(stage) or not is_instance_valid(menu) or not menu.visible:
		return
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	if is_instance_valid(_modal):
		_close_modal()
	elif screen_id == "map":
		show_menu()
	elif screen_id == "settings":
		_back_from_settings()
	elif screen_id in ["controls", "general"]:
		_show_settings(_settings_origin)
	elif screen_id in ["quests", "achievements", "collection"]:
		_show_map()
	else:
		return
	get_viewport().set_input_as_handled()
