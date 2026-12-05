extends Node
## Qara Qaqpa look for the chapter HUD: panels, captions, buttons and portraits.
## It only restyles Controls that the chapter already builds; it never reads or writes
## gameplay state, never consumes input and leaves every bar's fill colour as designed
## (health stays red, mana teal, crit gold).

const PANEL := Color("082729ee")
const PANEL_RAISED := Color("0d3633f2")
const EDGE := Color("35634b")
const LIME := Color("b7ff37")
const CREAM := Color("f4e8c8")
const MUTED := Color("abc4b7")
const PORTRAITS := "res://ui/characters/portraits/portrait_"
const AVATARS := "res://ui/characters/avatars/avatar_"
const ALIASES := {
	"saqqulaq": "sakkulak", "tolagay": "tolagai", "aldar": "aldar_kose",
	"duley": "duley_zhyn", "zheztyrnaq": "zheztyrnak", "zhalmauyz": "zhalmauyz_kempir",
}
## Menus that have their own Qara Qaqpa styling in their scripts.
const OWN_STYLE := ["res://scripts/pause_menu.gd", "res://scripts/action_bar.gd"]

var _stage: Node
var _texture_cache: Dictionary = {}
var _scan := 0.0
var _pause_layer: CanvasLayer
var pause_button: Button
const PAUSE_MENU_PATH := "res://scripts/pause_menu.gd"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func attach_stage(stage: Node) -> void:
	_stage = stage
	_scan = 0.0
	_ensure_pause_button()
	set_process(is_instance_valid(_stage))


## On-screen pause: opens the chapter's own pause menu, exactly as Esc does.
func _ensure_pause_button() -> void:
	if is_instance_valid(_pause_layer):
		return
	_pause_layer = CanvasLayer.new()
	_pause_layer.name = "QaraPauseButton"
	_pause_layer.layer = 12
	add_child(_pause_layer)
	pause_button = Button.new()
	pause_button.name = "PauseButton"
	pause_button.icon = load("res://art/ui/icon_pause.png")
	pause_button.expand_icon = true
	pause_button.add_theme_constant_override("icon_max_width", 26)
	pause_button.text = "Esc"
	pause_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pause_button.add_theme_font_size_override("font_size", 15)
	pause_button.add_theme_color_override("font_color", CREAM)
	pause_button.add_theme_color_override("font_hover_color", LIME)
	pause_button.tooltip_text = Game.T("pause_title")
	pause_button.accessibility_name = Game.T("pause_title")
	pause_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Never steals Space / Enter from the game.
	pause_button.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed"]:
		var box := _panel(PANEL if state == "normal" else (Color("12443d") if state == "hover" else Color("06201f")), LIME if state != "normal" else EDGE, 14)
		box.content_margin_left = 12
		box.content_margin_right = 14
		box.content_margin_top = 8
		box.content_margin_bottom = 8
		if state == "hover":
			box.shadow_color = Color(LIME, .25)
			box.shadow_size = 8
		pause_button.add_theme_stylebox_override(state, box)
	_pause_layer.add_child(pause_button)
	pause_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	pause_button.offset_left = -112
	pause_button.offset_right = -22
	pause_button.offset_top = -70
	pause_button.offset_bottom = -22
	pause_button.pressed.connect(_open_pause)
	pause_button.visible = false


## True when Esc would open the pause menu right now.
func can_pause() -> bool:
	if not is_instance_valid(_stage) or get_tree().paused:
		return false
	if not bool(_stage.get("expanded_story")) or bool(_stage.get("finished")) or bool(_stage.get("opening")):
		return false
	if _stage.get("hp") != null and int(_stage.get("hp")) <= 0:
		return false
	for child: Node in _stage.get_children():
		var script: Script = child.get_script() as Script
		if script != null and script.resource_path == PAUSE_MENU_PATH:
			return false
	return true


func _open_pause() -> void:
	if not can_pause():
		return
	# Same three lines the chapter runs on Esc (scripts/tutorial_cave.gd).
	var pause: Node = (load(PAUSE_MENU_PATH) as GDScript).new()
	pause.chapter = _stage
	_stage.add_child(pause)


func _process(delta: float) -> void:
	if not is_instance_valid(_stage) or _stage.is_queued_for_deletion():
		_stage = null
		if is_instance_valid(pause_button):
			pause_button.visible = false
		set_process(false)
		return
	if is_instance_valid(pause_button):
		pause_button.visible = can_pause()
	_scan -= delta
	if _scan > 0.0:
		return
	# Chapters add panels later (dialogue, shop, boss bars): restyle new ones a few times a second.
	_scan = .25
	for canvas: Node in _stage.find_children("*", "CanvasLayer", true, false):
		_skin_tree(canvas)


func _skin_tree(node: Node) -> void:
	var script: Script = node.get_script() as Script
	if script != null and script.resource_path in OWN_STYLE:
		return
	if node is Control and not node.has_meta("qara_skinned"):
		node.set_meta("qara_skinned", true)
		_skin_control(node as Control)
	for child: Node in node.get_children():
		_skin_tree(child)


func _skin_control(control: Control) -> void:
	if control is PanelContainer or control is Panel:
		var old := control.get_theme_stylebox("panel") as StyleBoxFlat
		# Only visible framed panels: leave transparent layout helpers and drawn maps alone.
		if old == null or old.bg_color.a < .35:
			return
		var box := _panel(PANEL_RAISED if old.bg_color.v > .14 else PANEL, EDGE, maxi(old.corner_radius_top_left, 10))
		for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			box.set_content_margin(side, old.get_content_margin(side))
		box.shadow_color = old.shadow_color
		box.shadow_size = old.shadow_size
		control.add_theme_stylebox_override("panel", box)
	elif control is Label:
		var label := control as Label
		var color := label.get_theme_color("font_color")
		# Warm gold captions become the Qara Qaqpa lime; every other colour keeps its meaning.
		if color.r > .7 and color.g > .55 and color.b < .55 and color.r - color.b > .3:
			label.add_theme_color_override("font_color", LIME)
	elif control is Button:
		_skin_button(control as Button)
	elif control is TextureRect:
		_replace_art(control as TextureRect)


func _skin_button(button: Button) -> void:
	var original := button.get_theme_stylebox("normal") as StyleBoxFlat
	if original == null or original.bg_color.a < .2:
		return
	var primary := original.bg_color.g > original.bg_color.r * 1.2 and original.bg_color.v > .3
	var states := {"normal": _panel(Color("1a4a2c") if primary else PANEL_RAISED, LIME if primary else EDGE, 10),
		"hover": _panel(Color("254c35"), LIME, 10), "pressed": _panel(Color("143a28"), LIME, 10),
		"focus": _panel(Color(0, 0, 0, 0), CREAM, 10)}
	for state: String in states:
		var box: StyleBoxFlat = states[state]
		for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			box.set_content_margin(side, original.get_content_margin(side))
		button.add_theme_stylebox_override(state, box)
	button.add_theme_color_override("font_color", CREAM)
	button.add_theme_color_override("font_hover_color", LIME)


func _replace_art(image: TextureRect) -> void:
	if image.texture == null:
		return
	var path := image.texture.resource_path
	var stem := path.get_file().get_basename()
	var destination := ""
	if stem.begins_with("portrait_"):
		var id := stem.trim_prefix("portrait_")
		destination = PORTRAITS + str(ALIASES.get(id, id)) + ".png"
	elif stem.begins_with("avatar_"):
		var id := stem.trim_prefix("avatar_")
		destination = AVATARS + str(ALIASES.get(id, id)) + ".png"
	if not destination.is_empty() and destination != path and ResourceLoader.exists(destination):
		if not _texture_cache.has(destination):
			_texture_cache[destination] = load(destination)
		image.texture = _texture_cache[destination]


func _panel(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box
