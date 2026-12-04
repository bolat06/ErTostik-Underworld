extends CanvasLayer
## Travel screen between chapters: the portal swallows the screen, a swirling tunnel carries Er Tostik
## to the next world with its name, a countdown + progress bar, and a fact about Kazakh culture or a
## gameplay tip at the bottom. E / Space / Enter skips once the world is "open".
## Usage: var screen = TRAVEL.new(); screen.title = "..."; add_child(screen); await screen.done

signal done

const DURATION := 3.2
const SKIP_AFTER := 1.0
const TUNNEL := """
shader_type canvas_item;
uniform float open = 0.0;
uniform float speed = 1.0;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.78, 1.0);
	float r = length(p);
	float a = atan(p.y, p.x);
	float depth = 0.25 / max(r, 0.02);
	float spin = TIME * 0.6 * speed;
	float rings = sin(depth * 6.0 - TIME * 5.0 * speed) * 0.5 + 0.5;
	float arms = sin(a * 5.0 + depth * 2.0 - spin * 3.0) * 0.5 + 0.5;
	vec3 teal = vec3(0.18, 0.85, 0.78);
	vec3 gold = vec3(1.0, 0.78, 0.38);
	vec3 deep = vec3(0.03, 0.05, 0.09);
	vec3 col = mix(deep, mix(teal, gold, arms), rings * smoothstep(0.0, 0.9, r) * 0.85);
	col += gold * smoothstep(0.12, 0.0, r) * 1.6;            // bright exit at the far end
	col *= smoothstep(1.25, 0.35, r) * 0.55 + 0.45;          // vignette
	float iris = smoothstep(open * 1.3, open * 1.3 - 0.06, r); // opens from the centre
	COLOR = vec4(col, iris);
}
"""

var title := ""
var tunnel: ColorRect
var eta: Label
var bar: ProgressBar
var hint: Label
var clock := 0.0
var finished := false


func _ready() -> void:
	layer = 95
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	tunnel = ColorRect.new()
	tunnel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tunnel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = TUNNEL
	var mat := ShaderMaterial.new()
	mat.shader = shader
	tunnel.material = mat
	add_child(tunnel)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	column.offset_left = -360
	column.offset_right = 360
	column.offset_top = -120
	column.offset_bottom = 60
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	column.modulate.a = 0.0
	add_child(column)
	_text(column, Game.T("travel_entered").to_upper(), 16, Color("#bff3e6"))
	var heading := _text(column, Game.T("travel_next", [title]), 32, Color("#ffe2a6"))
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.custom_minimum_size.x = 720
	eta = _text(column, "", 18, Color("#e8f1ec"))
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(420, 10)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var back := StyleBoxFlat.new()
	back.bg_color = Color("#0c1418c0")
	back.set_corner_radius_all(5)
	back.border_color = Color("#c9a25a")
	back.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#f2c46a")
	fill.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	column.add_child(bar)
	# fact or tip, alternating at random, at the bottom
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0d1519d9")
	style.border_color = Color("#c9a25a")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", style)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	card.offset_left = -430
	card.offset_right = 430
	card.offset_top = -132
	card.offset_bottom = -40
	card.modulate.a = 0.0
	add_child(card)
	var inside := VBoxContainer.new()
	card.add_child(inside)
	var tip := randf() < .4
	var key := ("tip_%d" % randi_range(0, 5)) if tip else ("fact_%d" % randi_range(0, 6))
	_text(inside, Game.T("travel_tip" if tip else "travel_fact"), 14, Color("#f2c46a"))
	var body := _text(inside, Game.T(key), 17, Color("#e9efe9"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint = _text(self, "", 13, Color("#9fb7ad"))
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -360
	hint.offset_top = -30
	hint.offset_right = -20
	hint.offset_bottom = -10
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Sfx.play("portal", 0.0, .8)
	# the portal swallows the screen, then the words fade in
	var t := create_tween()
	t.tween_method(func(v: float): mat.set_shader_parameter("open", v), 0.0, 1.0, .7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(black, "color:a", 1.0, .7)
	t.tween_property(column, "modulate:a", 1.0, .35)
	t.parallel().tween_property(card, "modulate:a", 1.0, .5)


func _process(delta: float) -> void:
	if finished:
		return
	clock += delta
	var left := maxf(0.0, DURATION - clock)
	bar.value = 100.0 * clampf(clock / DURATION, 0.0, 1.0)
	eta.text = Game.T("travel_eta", [ceili(left)]) if left > 0.0 else Game.T("travel_ready")
	hint.text = "E / Space" if clock > SKIP_AFTER else ""
	(tunnel.material as ShaderMaterial).set_shader_parameter("speed", 1.0 + clock * .5)
	if clock >= DURATION + .6:
		_leave()


func _unhandled_input(event: InputEvent) -> void:
	if finished or clock < SKIP_AFTER:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_F]:
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	finished = true
	done.emit()
	# the next chapter fades itself in underneath; this screen fades away on top
	var t := create_tween()
	for child in get_children():
		if child is CanvasItem:
			t.parallel().tween_property(child, "modulate:a", 0.0, .55)
	t.tween_callback(queue_free)


func _text(parent: Node, caption: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#05080a"))
	label.add_theme_constant_override("outline_size", 5)
	if Game.font and size >= 30:
		label.add_theme_font_override("font", Game.font)
	parent.add_child(label)
	return label
