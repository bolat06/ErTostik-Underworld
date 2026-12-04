extends Node

const TITLES := ["cave_title", "dark_cave_title", "zhelayak_title", "koltausar_title",
	"sakkulak_title", "tolagay_title", "duley_title"]
const LEVELS := [
	preload("res://scenes/chapters/tutorial_cave.tscn"),
	preload("res://scenes/chapters/dark_cave.tscn"),
	preload("res://scenes/chapters/zhelayak_prison.tscn"),
	preload("res://scenes/chapters/koltausar_lake.tscn"),
	preload("res://scenes/chapters/sakkulak_secret.tscn"),
	preload("res://scenes/chapters/tolagay_prison.tscn"),
	preload("res://scenes/chapters/duley_finale.tscn"),
]
const AUCTION = preload("res://scenes/chapters/auction_room.tscn")
const PORTRAIT = preload("res://art/ui/portraits/portrait_tostik.png")

var stage: Node3D
var selection := 0
var auction_active := false
var auction_replay := false
var menu: Control
var choose_chapters := false

func _ready() -> void:
	show_menu()

func show_menu() -> void:
	if is_instance_valid(menu):
		remove_child(menu)
		menu.queue_free()
	Sfx.play_music("menu")
	menu = Control.new()
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color("#10191b")
	menu.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	menu.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 64)
	for edge in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 44)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 38)
	margin.add_child(row)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.custom_minimum_size.x = 540
	column.add_theme_constant_override("separation", 12)
	row.add_child(column)
	var completed := int(Game.data.chapter) >= LEVELS.size()
	var title := _label(column, "Ер Төстік", 66, Color("#f0dca9"))
	title.add_theme_font_override("font", Game.font)
	_label(column, Game.T("campaign_subtitle"), 31, Color("#a9cfba"))
	var rule := HSeparator.new()
	column.add_child(rule)
	if completed:
		_label(column, Game.T("campaign_victory"), 25, Color("#efdcaa"))
		_label(column, Game.T("campaign_completed"), 17, Color("#afd1bd"))
	else:
		_button(column, Game.T("campaign_start" if Game.data.chapter == 0 else "campaign_continue"), _continue, true)
		var next := clampi(Game.data.chapter, 0, TITLES.size() - 1)
		_label(column, Game.T(TITLES[next]), 16, Color("#9db1a9"))

	if Game.data.chapter > 0:
		_button(column, Game.T("campaign_chapters"), func():
			choose_chapters = not choose_chapters
			show_menu())
		if choose_chapters:
			var list := OptionButton.new()
			list.custom_minimum_size.y = 38
			for i in mini(Game.data.chapter + 1, LEVELS.size()):
				list.add_item(Game.T(TITLES[i]), i)
			if Game.data.chapter >= 4:
				list.add_item(Game.T("auction_title"), LEVELS.size())
			list.select(-1)
			list.item_selected.connect(func(i: int):
				var id := list.get_item_id(i)
				if id == LEVELS.size():
					_open_auction_replay()
				else:
					open_chapter(id, false))
			column.add_child(list)

	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 7)
	column.add_child(options)
	for i in Game.LANGS.size():
		_button(options, Game.LANGS[i].to_upper(), func():
			Game.data.lang = i
			Game.save()
			show_menu(), i == Game.data.lang)
	_button(options, Game.T("sound_on" if Game.data.sound else "sound_off").replace(" [M]", ""), func():
		Game.data.sound = not Game.data.sound
		Game.save()
		show_menu())
	_button(options, Game.T("campaign_exit"), func(): get_tree().quit())

	var art := TextureRect.new()
	art.texture = PORTRAIT
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art.modulate = Color("#e8d7b8")
	row.add_child(art)

func _label(parent: Control, caption: String, pts: int, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", pts)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, action: Callable, accent := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 42
	button.add_theme_font_size_override("font_size", 17)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#375a4a") if accent else Color("#1d2d2b")
		if state != "normal":
			style.bg_color = style.bg_color.lightened(.16)
		style.set_border_width_all(1)
		style.border_color = Color("#bb9b5c") if accent else Color("#466052")
		style.set_corner_radius_all(5)
		style.content_margin_left = 12
		style.content_margin_right = 12
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#f3e1bd"))
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _continue() -> void:
	open_chapter(clampi(Game.data.chapter, 0, LEVELS.size() - 1), true)

func open_chapter(index: int, follow_story := true) -> void:
	if is_instance_valid(stage) or index < 0 or index >= LEVELS.size():
		return
	selection = index
	auction_replay = false
	auction_active = follow_story and index == 4 and not Game.data.items.has("auction")
	if is_instance_valid(menu):
		menu.hide()
	stage = (AUCTION if auction_active else LEVELS[index]).instantiate()
	stage.expanded_story = true
	stage.closed.connect(_stage_closed)
	add_child(stage)

func _open_auction_replay() -> void:
	if is_instance_valid(stage):
		return
	auction_active = true
	auction_replay = true
	menu.hide()
	stage = AUCTION.instantiate()
	stage.closed.connect(_stage_closed)
	add_child(stage)

func _stage_closed(completed: bool) -> void:
	stage.hide()
	stage.queue_free()
	stage = null
	if not completed or auction_replay:
		show_menu()
		return
	if auction_active:
		open_chapter.call_deferred(selection, true)
		return
	Game.data.chapter = maxi(Game.data.chapter, selection + 1)
	Game.save()
	if selection + 1 < LEVELS.size():
		open_chapter.call_deferred(selection + 1, true)
	else:
		show_menu()
