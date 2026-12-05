extends Control
# All layout coordinates are normalized from the original reference image.
var page: Control
var cream := Color("f4e8c8")
var lime := Color("b7ff37")
var ink := Color("041a1b")
## Font for labels drawn over the artwork; screens with serif art lettering override it.
var patch_font: Font = preload("res://ui/fonts/ui_sans.tres")
## Corner radius for hover/focus outlines of invisible hit areas.
var hit_radius := 22

func build_surface(texture: Texture2D) -> void:
	var bg := ColorRect.new()
	bg.color = ink
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var aspect := AspectRatioContainer.new()
	aspect.ratio = float(texture.get_width()) / float(texture.get_height())
	add_child(aspect)
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page = Control.new()
	aspect.add_child(page)
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func place(node: Control, rect: Rect2) -> void:
	page.add_child(node)
	node.anchor_left = rect.position.x
	node.anchor_top = rect.position.y
	node.anchor_right = rect.end.x
	node.anchor_bottom = rect.end.y
	node.offset_left = 0
	node.offset_top = 0
	node.offset_right = 0
	node.offset_bottom = 0

func style(fill: Color, border: Color = Color.TRANSPARENT, radius: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(3 if border.a > 0 else 0)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	return s

func hit(rect: Rect2, hint: String, callback: Callable) -> Button:
	var b := Button.new()
	# The artwork already shows the caption: no tooltip, but keep it for accessibility.
	b.accessibility_name = hint
	b.set_meta("caption", hint)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	var hover := style(Color(lime, 0.07), Color(lime, 0.85), hit_radius)
	hover.shadow_color = Color(lime, 0.22)
	hover.shadow_size = 12
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", style(Color(0,0,0,0.22), lime, hit_radius))
	var focus := style(Color.TRANSPARENT, cream, hit_radius)
	focus.set_expand_margin_all(3)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("disabled", style(Color(0,0,0,0.50), Color.TRANSPARENT, hit_radius))
	place(b, rect)
	b.pressed.connect(callback)
	return b

func label_patch(rect: Rect2, text: String, font_size: int, bg: Color = Color("041a1b")) -> Label:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", style(bg, Color.TRANSPARENT, 4))
	place(panel, rect)
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", patch_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", cream)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return label
