extends "res://ui/common/art_screen.gd"

signal saved(values: Dictionary)
signal back_requested
signal controls_requested
signal general_requested
## Emitted on every change so the game can preview it before saving.
signal changed(values: Dictionary)

const ART = preload("res://ui/settings/assets/settings.png")
const KNOB = preload("res://ui/settings/assets/knob.svg")
const MODES = ["Терезе", "Толық экран"]
const RESOLUTIONS = [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440)]
## Normalised rectangles of the three content panels in the artwork.
const SECTIONS := {"sound": Rect2(0.290,0.176,0.632,0.226), "graphics": Rect2(0.290,0.420,0.632,0.222), "controls": Rect2(0.290,0.660,0.632,0.082)}
const SIDEBAR := {"sound": Rect2(0.079,0.202,0.196,0.080), "graphics": Rect2(0.079,0.294,0.196,0.080), "controls": Rect2(0.079,0.385,0.196,0.080)}
const QUALITIES = ["Төмен", "Орташа", "Жоғары"]
const MODES_TR = [["Терезе", "Окно", "Window"], ["Толық экран", "Полный экран", "Fullscreen"]]
const QUALITIES_TR = [["Төмен", "Низкое", "Low"], ["Орташа", "Среднее", "Medium"], ["Жоғары", "Высокое", "High"]]

static func _tr(words: Array) -> String:
	return str(words[clampi(int(Game.data.lang), 0, 2)])
var values := {"music":70,"sfx":100,"voice":80,"mode":0,"resolution":0,"quality":2}
var sliders: Dictionary = {}
var number_labels: Dictionary = {}
var option_labels: Dictionary = {}
var first_option: Button
var controls_button: Button
var save_button: Button
## Largest window that fits the monitor; bigger resolutions are skipped.
var max_window := Vector2i(100000, 100000)
## Values as last saved, to show whether there are unsaved changes.
var saved_values: Dictionary = {}
var option_arrows: Dictionary = {}
var section := "sound"
var _section_frame: Panel
var _sidebar_ring: Panel
var _unsaved: Label

func _ready() -> void:
	patch_font = preload("res://ui/fonts/ui_serif.tres")
	hit_radius = 40
	build_surface(ART)
	for c in [
			[Rect2(0.395,0.045,0.21,0.075), ["Баптаулар", "Настройки", "Settings"]],
			[Rect2(0.158,0.215,0.10,0.05), ["Дыбыс", "Звук", "Sound"]],
			[Rect2(0.158,0.305,0.10,0.05), ["Графика", "Графика", "Graphics"]],
			[Rect2(0.158,0.397,0.10,0.05), ["Басқару", "Управление", "Controls"]],
			[Rect2(0.160,0.488,0.10,0.05), ["Жалпы", "Общие", "General"]],
			[Rect2(0.366,0.180,0.13,0.048), ["Дыбыс", "Звук", "Sound"]],
			[Rect2(0.366,0.423,0.13,0.05), ["Графика", "Графика", "Graphics"]],
			[Rect2(0.366,0.668,0.13,0.052), ["Басқару", "Управление", "Controls"]],
			[Rect2(0.366,0.250,0.15,0.038), ["Музыка", "Музыка", "Music"]],
			[Rect2(0.366,0.300,0.15,0.038), ["Дыбыс әсерлері", "Звуковые эффекты", "Sound effects"]],
			[Rect2(0.366,0.350,0.15,0.038), ["Диалог дауысы", "Голос диалогов", "Dialogue voice"]],
			[Rect2(0.338,0.492,0.16,0.038), ["Экран режимі", "Режим экрана", "Screen mode"]],
			[Rect2(0.338,0.541,0.16,0.038), ["Ажыратымдылық", "Разрешение", "Resolution"]],
			[Rect2(0.338,0.591,0.16,0.038), ["Графика сапасы", "Качество графики", "Graphics quality"]],
			[Rect2(0.683,0.683,0.17,0.042), ["Пернелерді баптау", "Клавиши", "Key bindings"]],
			[Rect2(0.232,0.822,0.09,0.05), ["Артқа", "Назад", "Back"]],
			[Rect2(0.712,0.818,0.095,0.06), ["Сақтау", "Сохранить", "Save"]]]:
		preload("res://ui/integration/loc_patch.gd").patch(page, ART, c[0], c[1], .78)
	_add_slider("music",0.270)
	_add_slider("sfx",0.320)
	_add_slider("voice",0.370)
	first_option = _add_option("mode",0.510)
	_add_option("resolution",0.560)
	_add_option("quality",0.610)
	controls_button = hit(Rect2(0.593,0.672,0.292,0.067),"Пернелерді баптау",func(): controls_requested.emit())
	_section_frame = Panel.new()
	_section_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := style(Color.TRANSPARENT, Color(lime, 0.9), 26)
	frame.set_expand_margin_all(3)
	_section_frame.add_theme_stylebox_override("panel", frame)
	place(_section_frame, SECTIONS.sound)
	_sidebar_ring = Panel.new()
	_sidebar_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sidebar_ring.add_theme_stylebox_override("panel", style(Color.TRANSPARENT, cream, 40))
	place(_sidebar_ring, SIDEBAR.sound)
	hit(SIDEBAR.sound,"Дыбыс",func(): show_section("sound"))
	hit(SIDEBAR.graphics,"Графика",func(): show_section("graphics"))
	hit(SIDEBAR.controls,"Басқару",func(): show_section("controls"))
	hit(Rect2(0.079,0.475,0.196,0.080),"Жалпы",func(): general_requested.emit())
	hit(Rect2(0.141,0.800,0.206,0.094),"Артқа",func(): back_requested.emit())
	save_button = hit(Rect2(0.605,0.797,0.279,0.101),"Сақтау",func(): saved.emit(values.duplicate(true)))
	_unsaved = Label.new()
	_unsaved.text = "● Сақталмаған өзгерістер"
	_unsaved.add_theme_font_override("font", preload("res://ui/fonts/ui_sans.tres"))
	_unsaved.add_theme_font_size_override("font_size", 22)
	_unsaved.add_theme_color_override("font_color", lime)
	_unsaved.add_theme_color_override("font_outline_color", ink)
	_unsaved.add_theme_constant_override("outline_size", 6)
	_unsaved.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unsaved.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(_unsaved, Rect2(0.605,0.905,0.279,0.035))
	if saved_values.is_empty():
		saved_values = values.duplicate()
	_refresh()
	show_section(section, false)

## Highlights one settings group (sidebar entry + its panel) and moves focus into it.
func show_section(id: String, move_focus := true) -> void:
	if not SECTIONS.has(id):
		return
	section = id
	var target: Rect2 = SECTIONS[id]
	var ring: Rect2 = SIDEBAR[id]
	for item in [[_section_frame, target], [_sidebar_ring, ring]]:
		var node: Control = item[0]
		var rect: Rect2 = item[1]
		node.anchor_left = rect.position.x
		node.anchor_top = rect.position.y
		node.anchor_right = rect.end.x
		node.anchor_bottom = rect.end.y
	_section_frame.modulate.a = 0.0
	create_tween().tween_property(_section_frame, "modulate:a", 1.0, 0.18)
	if not move_focus:
		return
	match id:
		"sound": sliders["music"].grab_focus()
		"graphics": first_option.grab_focus()
		"controls": controls_button.grab_focus()

func _add_slider(key: String, y: float) -> void:
	var cover := Panel.new()
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_theme_stylebox_override("panel",style(Color("011414"), Color.TRANSPARENT, 18))
	place(cover,Rect2(0.544,y-0.022,0.299,0.044))
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	var track := style(Color("07524d"))
	track.content_margin_top = 9
	track.content_margin_bottom = 9
	var filled := style(lime)
	filled.content_margin_top = 9
	filled.content_margin_bottom = 9
	slider.add_theme_stylebox_override("slider",track)
	slider.add_theme_stylebox_override("grabber_area",filled)
	slider.add_theme_stylebox_override("grabber_area_highlight",filled)
	slider.add_theme_icon_override("grabber",KNOB)
	slider.add_theme_icon_override("grabber_highlight",KNOB)
	place(slider,Rect2(0.546,y-0.020,0.290,0.040))
	sliders[key] = slider
	number_labels[key] = label_patch(Rect2(0.852,y-0.022,0.068,0.044),"",30,Color("011414"))
	number_labels[key].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(_volume_changed.bind(key))

func _volume_changed(value: float, key: String) -> void:
	values[key] = roundi(value)
	number_labels[key].text = "%d%%" % values[key]
	_update_unsaved()
	changed.emit(values.duplicate(true))

func _add_option(key: String, y: float) -> Button:
	option_labels[key] = label_patch(Rect2(0.626,y-0.017,0.230,0.034),"",29,Color("00332d"))
	option_labels[key].get_parent().add_theme_stylebox_override("panel", style(Color("00332d"), Color.TRANSPARENT, 14))
	var left := hit(Rect2(0.574,y-0.025,0.031,0.050),"Алдыңғы",_cycle.bind(key,-1))
	var right := hit(Rect2(0.872,y-0.025,0.031,0.050),"Келесі",_cycle.bind(key,1))
	option_arrows[key] = [left, right]
	# The whole value pill also advances the option.
	hit(Rect2(0.626,y-0.020,0.230,0.040),"Келесі мән",_cycle.bind(key,1)).focus_mode = Control.FOCUS_NONE
	return left

func _cycle(key: String, delta: int) -> void:
	if key == "resolution" and int(values["mode"]) == 1:
		return
	var count := 2 if key == "mode" else (RESOLUTIONS.size() if key == "resolution" else 3)
	var next := int(values[key])
	for _i in range(count):
		next = posmod(next + delta, count)
		if key != "resolution" or _fits(next):
			break
	values[key] = next
	_refresh()
	changed.emit(values.duplicate(true))

func _fits(index: int) -> bool:
	var res: Vector2i = RESOLUTIONS[index]
	return index == 0 or (res.x <= max_window.x and res.y <= max_window.y)

## Called after a successful save, so the unsaved marker clears.
func mark_saved() -> void:
	saved_values = values.duplicate()
	if is_node_ready():
		_refresh()

func set_values(new_values: Dictionary, saved: Dictionary = {}) -> void:
	for key in values.keys():
		if new_values.has(key):
			var maximum := 100 if key in ["music","sfx","voice"] else (1 if key == "mode" else (RESOLUTIONS.size() - 1 if key == "resolution" else 2))
			values[key] = clampi(int(new_values[key]),0,maximum)
	saved_values = saved.duplicate() if not saved.is_empty() else values.duplicate()
	if is_node_ready():
		_refresh()

func _refresh() -> void:
	for key in sliders:
		sliders[key].set_value_no_signal(values[key])
		number_labels[key].text = "%d%%" % values[key]
	option_labels["mode"].text = _tr(MODES_TR[int(values["mode"])])
	var res: Vector2i = RESOLUTIONS[int(values["resolution"])]
	option_labels["resolution"].text = "%d × %d" % [res.x,res.y]
	option_labels["quality"].text = _tr(QUALITIES_TR[int(values["quality"])])
	# Window size only matters in windowed mode.
	var fullscreen := int(values["mode"]) == 1
	option_labels["resolution"].modulate = Color(1, 1, 1, 0.45 if fullscreen else 1.0)
	if fullscreen:
		option_labels["resolution"].text += "  ·  толық экран"
	if option_arrows.has("resolution"):
		for arrow: Button in option_arrows["resolution"]:
			arrow.disabled = fullscreen
	_update_unsaved()

func _update_unsaved() -> void:
	if not is_instance_valid(_unsaved):
		return
	var dirty := false
	for key in values:
		if saved_values.has(key) and int(saved_values[key]) != int(values[key]):
			dirty = true
	_unsaved.visible = dirty

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		back_requested.emit()
		get_viewport().set_input_as_handled()
