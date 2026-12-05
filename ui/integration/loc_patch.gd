extends RefCounted
## Covers a caption baked into menu artwork (Kazakh) with the same caption in the chosen
## language. The cover takes its colours from the artwork itself (left and right edge of
## the caption box), so it blends into buttons and panels.

const SERIF = preload("res://ui/fonts/PT_Serif-Web-Bold.ttf")

static var _images := {}


static func lang() -> String:
	return Game.LANGS[clampi(int(Game.data.lang), 0, 2)]


## text: [kk, ru, en]. Returns null when the artwork's own Kazakh caption is kept.
static func patch(parent: Control, texture: Texture2D, rect: Rect2, text: Array, fill := .62) -> Control:
	var index := clampi(int(Game.data.lang), 0, 2)
	if index == 0 or texture == null:
		return null
	var image := _image(texture)
	var left := _sample(image, rect.position + Vector2(0, rect.size.y * .5))
	var right := _sample(image, rect.position + Vector2(rect.size.x, rect.size.y * .5))
	var cover := TextureRect.new()
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.set_color(0, left)
	gradient.set_color(1, right)
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.width = 64
	tex.height = 4
	cover.texture = tex
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_SCALE
	parent.add_child(cover)
	cover.anchor_left = rect.position.x
	cover.anchor_top = rect.position.y
	cover.anchor_right = rect.end.x
	cover.anchor_bottom = rect.end.y
	var label := Label.new()
	label.text = str(text[index])
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", SERIF)
	var mid := left.lerp(right, .5)
	var light := mid.get_luminance() > .45
	label.add_theme_color_override("font_color", Color("#0b1d14") if light else Color("#f4e8c8"))
	if not light:
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .55))
		label.add_theme_constant_override("shadow_offset_y", 2)
	cover.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fit := func() -> void:
		var h := cover.size.y
		if h <= 1.0:
			return
		var size := maxi(8, int(h * fill))
		while size > 8 and SERIF.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > cover.size.x * .96:
			size -= 1
		label.add_theme_font_size_override("font_size", size)
	cover.resized.connect(fit)
	fit.call_deferred()
	return cover


static func _image(texture: Texture2D) -> Image:
	var key := texture.resource_path
	if not _images.has(key):
		var image := texture.get_image()
		if image and image.is_compressed():
			image.decompress()
		_images[key] = image
	return _images[key]


static func _sample(image: Image, uv: Vector2) -> Color:
	if image == null:
		return Color("#062523")
	var p := Vector2i(clampi(int(uv.x * image.get_width()), 0, image.get_width() - 1),
		clampi(int(uv.y * image.get_height()), 0, image.get_height() - 1))
	# average a small vertical strip so anti-aliased text edges don't tint the cover
	var sum := Color(0, 0, 0, 0)
	var n := 0
	for dy in range(-3, 4):
		var y := clampi(p.y + dy * 2, 0, image.get_height() - 1)
		sum += image.get_pixel(p.x, y)
		n += 1
	return Color(sum.r / n, sum.g / n, sum.b / n, 1.0)
