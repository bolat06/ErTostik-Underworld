extends RefCounted
## Shared styling for the campaign screens added around the supplied V5.2 art.
## Serif headings/buttons echo the lettering baked into the supplied artwork;
## sans text is used for descriptions so long Kazakh lines stay readable.

const INK := Color("041a1b")
const INK_DEEP := Color("020d0e")
const PANEL := Color("073532")
const PANEL_SOFT := Color("0a2f2c")
const LINE := Color("28635b")
const LIME := Color("b7ff37")
const LIME_SOFT := Color("8fcf3a")
const CREAM := Color("f4e8c8")
const MUTED := Color("a3bfb2")
const GOLD := Color("f2c75c")

const SERIF: Font = preload("res://ui/fonts/ui_serif.tres")
const SANS: Font = preload("res://ui/fonts/ui_sans.tres")
const BODY: Font = preload("res://ui/fonts/ui_body.tres")


## Thin horizontal ornament: two fading lines with a lime rhombus in the middle,
## echoing the dividers drawn in the supplied menu and settings artwork.
class Ornament extends Control:
	var tint := Color("b7ff37")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var mid := size * .5
		var reach := size.x * .5 - 4.0
		for side: float in [-1.0, 1.0]:
			var steps := 18
			for i in range(steps):
				var a := float(i) / steps
				var b := float(i + 1) / steps
				var color := Color(tint, .9 * (1.0 - a))
				draw_line(mid + Vector2(side * (26.0 + reach * a * .92), 0), mid + Vector2(side * (26.0 + reach * b * .92), 0), color, 2.0, true)
			draw_circle(mid + Vector2(side * 19.0, 0), 3.0, tint)
		var r := 11.0
		var diamond := PackedVector2Array([mid + Vector2(0, -r), mid + Vector2(r, 0), mid + Vector2(0, r), mid + Vector2(-r, 0)])
		draw_colored_polygon(diamond, tint)
		var inner := PackedVector2Array([mid + Vector2(0, -r * .45), mid + Vector2(r * .45, 0), mid + Vector2(0, r * .45), mid + Vector2(-r * .45, 0)])
		draw_colored_polygon(inner, Color("041a1b"))


## Soft radial backdrop used behind generated pages (no flat black screens).
class Backdrop extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		resized.connect(queue_redraw)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("031112"))
		var center := size * Vector2(.5, .42)
		var radius := size.length() * .55
		for i in range(14, 0, -1):
			var t := float(i) / 14.0
			draw_circle(center, radius * t, Color(.03, .19, .17, .09 * (1.0 - t) + .015))
		# Faint crystal sparks, deterministic so screenshots stay stable.
		var rng := RandomNumberGenerator.new()
		rng.seed = 71
		for _i in range(46):
			var p := Vector2(rng.randf() * size.x, rng.randf() * size.y)
			draw_circle(p, rng.randf_range(1.0, 2.6), Color(.55, 1.0, .45, rng.randf_range(.08, .32)))


static func box(fill: Color = PANEL, border: Color = LINE, radius := 18, pad := 24, shadow := false) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = border
	result.set_border_width_all(2 if border.a > 0.0 else 0)
	result.set_corner_radius_all(radius)
	result.content_margin_left = pad
	result.content_margin_right = pad
	result.content_margin_top = pad
	result.content_margin_bottom = pad
	result.anti_aliasing = true
	if shadow:
		result.shadow_color = Color(0, 0, 0, .55)
		result.shadow_size = 26
		result.shadow_offset = Vector2(0, 10)
	return result

static func label(text: String, size := 30, color: Color = CREAM, font: Font = null) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_override("font", font if font != null else (SANS if size >= 26 else BODY))
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result

static func heading(text: String, size := 54, color: Color = CREAM) -> Label:
	var result := label(text, size, color, SERIF)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .65))
	result.add_theme_constant_override("shadow_offset_y", 4)
	result.add_theme_constant_override("shadow_offset_x", 0)
	return result

static func ornament(width := 520.0, tint: Color = LIME) -> Control:
	var result := Ornament.new()
	result.tint = tint
	result.custom_minimum_size = Vector2(width, 26)
	result.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return result

static func chip(text: String, color: Color = LIME, size := 22) -> Label:
	var result := label(text, size, color, SANS)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bg := box(Color(color, .12), Color(color, .55), 40, 0)
	bg.content_margin_left = 20
	bg.content_margin_right = 20
	bg.content_margin_top = 6
	bg.content_margin_bottom = 6
	result.add_theme_stylebox_override("normal", bg)
	result.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return result

static func button(text: String, callback: Callable, primary := false) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size = Vector2(240, 68)
	result.add_theme_font_override("font", SERIF)
	result.add_theme_font_size_override("font_size", 29)
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var ink := INK if primary else CREAM
	for state in ["font_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		result.add_theme_color_override(state, ink)
	result.add_theme_color_override("font_hover_color", INK if primary else LIME)
	result.add_theme_color_override("font_disabled_color", MUTED.darkened(.35))
	var normal := box(LIME if primary else PANEL, LIME if primary else LINE, 34, 14)
	var hover := box(LIME.lightened(.12) if primary else Color("0d4540"), LIME, 34, 14)
	var pressed := box(LIME.darkened(.18) if primary else INK, LIME, 34, 14)
	if primary:
		for style: StyleBoxFlat in [normal, hover]:
			style.shadow_color = Color(LIME, .28)
			style.shadow_size = 14
	result.add_theme_stylebox_override("normal", normal)
	result.add_theme_stylebox_override("hover", hover)
	result.add_theme_stylebox_override("pressed", pressed)
	var focus := box(Color.TRANSPARENT, CREAM, 38, 14)
	focus.set_border_width_all(3)
	focus.set_expand_margin_all(5)
	result.add_theme_stylebox_override("focus", focus)
	result.add_theme_stylebox_override("disabled", box(INK, Color(LINE, .6), 34, 14))
	result.pressed.connect(callback)
	return result

static func picture(path: String, extent: Vector2) -> TextureRect:
	var result := TextureRect.new()
	if ResourceLoader.exists(path):
		result.texture = load(path)
	result.custom_minimum_size = extent
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result
