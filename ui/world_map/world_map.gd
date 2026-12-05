extends "res://ui/common/art_screen.gd"
const UiTr = preload("res://ui/integration/ui_tr.gd")
## Production campaign view. Artwork stays unchanged; progression is supplied by the game.
## chapter is the next/current chapter, 0..6, or 7 when the campaign is complete.

signal level_requested(level_id: String)
signal navigation_requested(section: String)
signal locked_level_requested(level_id: String)
signal back_requested

const ART = preload("res://ui/world_map/assets/world_map.png")
const IDS = ["E", "D", "C", "B", "A", "S", "S+"]
const NAMES = ["Жер асты қақпасы", "Қараңғы үңгір", "Желаяқтың тұтқыны", "Көлтаусар мекені", "Саққұлақ құпиясы", "Толағайдың түрмесі", "Жер бетіне жол"]
const CENTERS = [Vector2(0.189,0.615),Vector2(0.315,0.57),Vector2(0.441,0.534),Vector2(0.563,0.494),Vector2(0.677,0.468),Vector2(0.791,0.435),Vector2(0.919,0.435)]
const NAME_Y = [0.658,0.616,0.575,0.535,0.511,0.483,0.480]
const STATUS_Y = [0.737,0.694,0.653,0.615,0.589,0.563,0.564]

class ChapterBadge extends Control:
	var state := "locked"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var points := PackedVector2Array([
			Vector2(size.x * .5, 0), Vector2(size.x, size.y * .25),
			Vector2(size.x, size.y * .75), Vector2(size.x * .5, size.y),
			Vector2(0, size.y * .75), Vector2(0, size.y * .25)
		])
		var edge := Color("49645e")
		var fill := Color("052522")
		if state == "current":
			edge = Color("b7ff37")
			fill = Color("244b29")
		elif state == "completed":
			edge = Color("c6e59c")
			fill = Color("123c35")
		draw_colored_polygon(points, fill)
		points.append(points[0])
		draw_polyline(points, edge, 4.0, true)

var unlocked: Array = [true,false,false,false,false,false,false]
var completed: Array = [false,false,false,false,false,false,false]
var _chapter := 0
var _campaign_mode := true
var _chapter_names: Array = NAMES.duplicate()
var _stats := {"gold":0,"level":1,"xp":0,"max_xp":1}
var _allies := 0
var _badges: Array[ChapterBadge] = []
var _badge_labels: Array[Label] = []
var _statuses: Array[Label] = []
var _names: Array[Label] = []
var _node_buttons: Array[Button] = []
var _gold: Label
var _level: Label
var _xp: Label
var _xp_bar: ProgressBar
var _allies_button: Button
var _summary: Label

func _ready() -> void:
	build_surface(ART)
	# Replace the full numeric area, including the sample + currency button.
	_gold = label_patch(Rect2(0.748,0.029,0.089,0.052), "0", 30)
	_gold.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hit(Rect2(0.718,0.021,0.131,0.065), "Алтын", _navigate.bind("gold"))
	# The campaign has no gems or mailbox. Use these spaces for actual navigation.
	_allies_button = _text_button(Rect2(0.590,0.021,0.112,0.065), "", _navigate.bind("collection"), 21)
	_text_button(Rect2(0.864,0.016,0.059,0.077), "Квест", _navigate.bind("quests"), 22)
	_level = label_patch(Rect2(0.117,0.194,0.136,0.034), "1 / 7 тарау", 25, Color("001c1e"))
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_level.add_theme_color_override("font_color", lime)
	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	_xp_bar.max_value = 7
	_xp_bar.value = 0
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bar.add_theme_stylebox_override("background",style(Color("123b38"),cream,18))
	_xp_bar.add_theme_stylebox_override("fill",style(lime,Color.TRANSPARENT,18))
	place(_xp_bar,Rect2(0.115,0.237,0.138,0.032))
	_xp = Label.new()
	_xp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_xp.add_theme_font_size_override("font_size",21)
	_xp.add_theme_color_override("font_color",cream)
	_xp.add_theme_color_override("font_outline_color",ink)
	_xp.add_theme_constant_override("outline_size",5)
	_xp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(_xp,Rect2(0.115,0.237,0.138,0.032))
	var mission := label_patch(Rect2(0.831,0.187,0.147,0.086), "Толағайды құтқарып,\nдәуді жеңіп,\nауылға оралу.", 24, Color("011c1d"))
	mission.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in range(IDS.size()):
		var c: Vector2 = CENTERS[i]
		# Dynamic hexagons cover the sample unlocked state without editing the art.
		var badge := ChapterBadge.new()
		place(badge, Rect2(c.x-0.027,c.y-0.050,0.054,0.100))
		_badges.append(badge)
		var badge_label := Label.new()
		badge_label.text = IDS[i]
		badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_label.add_theme_font_size_override("font_size", 43 if i < 6 else 35)
		badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place(badge_label,Rect2(c.x-0.025,c.y-0.046,0.050,0.092))
		_badge_labels.append(badge_label)
		# Mask the full original label oval before drawing the chapter-name pill.
		var label_cover := Panel.new()
		label_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label_cover.add_theme_stylebox_override("panel",style(Color("011e21"),Color.TRANSPARENT,18))
		# The baked final node is a wider red "locked" sample; mask its glow fully.
		var spread := 0.066 if i == IDS.size() - 1 else 0.058
		place(label_cover,Rect2(c.x-spread,NAME_Y[i]-0.006,spread*2.0,0.089))
		if i == IDS.size() - 1:
			var glow_cover := Panel.new()
			glow_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
			glow_cover.add_theme_stylebox_override("panel",style(Color("011c1f"),Color.TRANSPARENT,40))
			place(glow_cover,Rect2(c.x-0.036,c.y-0.066,0.072,0.128))
		page.move_child(badge, page.get_child_count() - 1)
		page.move_child(badge_label, page.get_child_count() - 1)
		var name_label := label_patch(Rect2(c.x-0.054,NAME_Y[i],0.108,0.072), "", 25, Color("062b29"))
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.get_parent().add_theme_stylebox_override("panel", style(Color("062b29"),Color("426e56"),22))
		_names.append(name_label)
		# Cover ALL baked stars. Completion is a fact, not an invented rating.
		var status := label_patch(Rect2(c.x-0.051,STATUS_Y[i]-0.003,0.102,0.043), "", 22, Color("011f22"))
		_statuses.append(status)
		var button := hit(Rect2(c.x-0.057,c.y-0.054,0.114,0.220), NAMES[i], _select_level.bind(i))
		_node_buttons.append(button)
	# Remove the baked red sample quest notification.
	var quest_notice := label_patch(Rect2(0.082,0.323,0.027,0.049), "", 1, Color("062723"))
	quest_notice.get_parent().add_theme_stylebox_override("panel", style(Color("062723"),Color.TRANSPARENT,24))
	for item in [["quests",Rect2(0.017,0.322,0.093,0.13)], ["achievements",Rect2(0.017,0.457,0.093,0.115)], ["collection",Rect2(0.017,0.573,0.093,0.112)], ["settings",Rect2(0.017,0.686,0.093,0.12)], ["settings",Rect2(0.928,0.014,0.048,0.078)]]:
		hit(item[1], _navigation_name(item[0]), _navigate.bind(item[0]))
	_text_button(Rect2(0.028,0.866,0.146,0.061), "← Артқа", func(): back_requested.emit(), 28)
	_summary = label_patch(Rect2(0.205,0.866,0.570,0.061), "", 26, Color.TRANSPARENT)
	_summary.add_theme_color_override("font_color", Color("cfe3d6"))
	_summary.add_theme_color_override("font_outline_color", ink)
	_summary.add_theme_constant_override("outline_size", 8)
	_refresh()

func _text_button(rect: Rect2, text: String, callback: Callable, font_size: int) -> Button:
	var button := hit(rect, text, callback)
	button.text = text
	button.add_theme_font_size_override("font_size",font_size)
	button.add_theme_color_override("font_color",cream)
	button.add_theme_color_override("font_hover_color",lime)
	button.add_theme_stylebox_override("normal",style(Color("082e29"),Color("83ad43"),18))
	return button

func _navigation_name(section: String) -> String:
	return {"quests":"Квест", "achievements":"Жетістіктер", "collection":"Кейіпкерлер", "settings":"Баптаулар"}.get(section,section)

## Primary API. Legacy level/XP arguments are retained for callers, but campaign
## progress is displayed as completed chapters because campaign XP is not awarded.
func set_campaign_state(chapter: int, chapter_names: Array, gold: int, _player_level: int, _xp_value: int, _max_xp: int) -> void:
	_campaign_mode = true
	_chapter = clampi(chapter,0,IDS.size())
	_stats.gold = maxi(gold,0)
	for i in range(IDS.size()):
		unlocked[i] = i <= _chapter
		completed[i] = i < _chapter
		if i < chapter_names.size():
			var caption := str(chapter_names[i])
			# Existing campaign titles include "1-тарау · "; the badge carries order.
			_chapter_names[i] = caption.substr(caption.find(" · ")+3) if " · " in caption else caption
	if is_node_ready():
		_refresh()

func set_allies_count(count: int) -> void:
	_allies = clampi(count,0,4)
	if is_node_ready():
		_refresh_stats()

## Kept for reuse outside the campaign. Gem data is deliberately not displayed:
## the delivered game has no gem currency.
func set_player_stats(gold: int, _gems: int, player_level: int, xp: int, max_xp: int) -> void:
	_campaign_mode = false
	_stats = {"gold":maxi(gold,0),"level":maxi(player_level,1),"xp":maxi(xp,0),"max_xp":maxi(max_xp,1)}
	if is_node_ready():
		_refresh_stats()

## Compatibility with the supplied widget. Ratings are not shown as campaign stars.
func set_level_state(level_id: String, available: bool, _rating: int = 0) -> void:
	var index := IDS.find(level_id)
	if index < 0:
		return
	unlocked[index] = available
	if is_node_ready():
		_refresh()

func _refresh_stats() -> void:
	_gold.text = str(_stats.gold)
	_gold.tooltip_text = UiTr.t("%d алтын") % int(_stats.gold)
	_allies_button.text = UiTr.t("Одақтастар · %d/4") % _allies
	if _campaign_mode:
		_level.text = UiTr.t("%d / 7 тарау") % mini(_chapter+1,7)
		_xp_bar.max_value = 7
		_xp_bar.value = _chapter
		_xp.text = UiTr.t("%d / 7 өтілді") % _chapter
	else:
		_level.text = UiTr.t("%d-деңгей") % int(_stats.level)
		_xp_bar.max_value = int(_stats.max_xp)
		_xp_bar.value = clampi(int(_stats.xp),0,int(_stats.max_xp))
		_xp.text = "%d / %d" % [int(_stats.xp),int(_stats.max_xp)]

func _refresh() -> void:
	_refresh_stats()
	for i in range(IDS.size()):
		var state := "completed" if completed[i] else ("current" if unlocked[i] else "locked")
		_badges[i].state = state
		_badges[i].queue_redraw()
		_badge_labels[i].add_theme_color_override("font_color",cream if unlocked[i] else Color("7e9790"))
		_names[i].text = str(_chapter_names[i])
		var name_length := str(_chapter_names[i]).length()
		_names[i].add_theme_font_size_override("font_size",21 if name_length > 22 else (23 if name_length > 14 else 25))
		_names[i].add_theme_color_override("font_color",cream if unlocked[i] else Color("8da59c"))
		_statuses[i].text = "✓ Өтілді" if completed[i] else ("Ағымдағы" if unlocked[i] else "Жабық")
		_statuses[i].add_theme_color_override("font_color",lime if unlocked[i] else Color("8da59c"))
		_node_buttons[i].tooltip_text = "%d-тарау · %s · %s" % [i+1,str(_chapter_names[i]),_statuses[i].text]
	_summary.text = "Кампания аяқталды · 7 / 7 тарау" if _chapter >= IDS.size() else UiTr.t("Өтілді: %d / 7 · Ашық тарауды таңдаңыз") % _chapter

func _select_level(index: int) -> void:
	if unlocked[index]:
		level_requested.emit(IDS[index])
	else:
		locked_level_requested.emit(IDS[index])

func _navigate(section: String) -> void:
	navigation_requested.emit(section)

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		back_requested.emit()
		get_viewport().set_input_as_handled()
