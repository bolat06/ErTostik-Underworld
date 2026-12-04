extends RefCounted

const BG = Color("0E0B09")
const STONE = Color("2B1D14")
const BORDER = Color("805B35")
const GOLD = Color("E0B04A")
const TEAL = Color("3FD0C9")
const INK = Color("4A3626")
const PAPER = Color("E7CCA1")
const TEXT = Color("F2E6CF")
const MUTED = Color("CDBFA6")

static func flat(fill: Color, edge: Color, radius: int = 10, width: int = 2) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

static func theme() -> Theme:
	var t = Theme.new()
	t.default_font_size = 27
	var path = "res://art/ui/fonts/PT_Sans-Web-Regular.ttf"
	if ResourceLoader.exists(path):
		t.default_font = load(path)
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", TEXT)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", BG)
	t.set_color("font_disabled_color", "Button", Color("8A7863"))
	t.set_stylebox("normal", "Button", flat(STONE, BORDER))
	t.set_stylebox("hover", "Button", flat(Color("48301D"), GOLD))
	t.set_stylebox("pressed", "Button", flat(GOLD, GOLD))
	t.set_stylebox("focus", "Button", flat(Color(0,0,0,0), TEAL, 10, 3))
	t.set_stylebox("disabled", "Button", flat(Color("1D1711"), Color("46392A")))
	return t

static func label(value: String, size: int = 27, color: Color = TEXT, centered: bool = false) -> Label:
	var l = Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if centered:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

static func heading(value: String, size: int = 44) -> Label:
	var l = label(value, size, GOLD, true)
	var path = "res://art/ui/fonts/Philosopher-Bold.ttf"
	if ResourceLoader.exists(path):
		l.add_theme_font_override("font", load(path))
	return l

static func button(value: String, size: Vector2 = Vector2(220, 56), primary: bool = false) -> Button:
	var b = Button.new()
	b.text = value
	b.custom_minimum_size = size
	if primary:
		b.add_theme_stylebox_override("normal", flat(GOLD, Color("F6D78B")))
		b.add_theme_stylebox_override("hover", flat(Color("F6D78B"), GOLD))
		b.add_theme_color_override("font_color", BG)
		b.add_theme_color_override("font_hover_color", BG)
		b.add_theme_color_override("font_focus_color", BG)
	return b

static func image(path: String, size: Vector2) -> TextureRect:
	var img = TextureRect.new()
	img.custom_minimum_size = size
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(path):
		img.texture = load(path)
	return img

static func margin(parent: Control, amount: int) -> MarginContainer:
	var m = MarginContainer.new()
	parent.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, amount)
	return m

static func parchment() -> StyleBoxTexture:
	var panel = StyleBoxTexture.new()
	panel.texture = preload("res://art/ui/auction/panel_parchment.png")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		panel.set_texture_margin(side, 44.0)
		panel.set_content_margin(side, 24.0)
	return panel
