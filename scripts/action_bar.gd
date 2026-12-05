extends Control
## Bottom action bar: one slot per control with its key cap, an icon, a short name and a cooldown sweep.
## Replaces the old "Space · Roll ready · Q · Strike ..." text line. Reads the chapter's state every frame.

const SLOT := Vector2(58, 58)
const GAP := 7.0
const FRAME := Color("#8fcf3a")  # Qara Qaqpa lime frame
const DARK := Color("#062523e6")  # Qara Qaqpa deep teal
const READY := Color("#f4e8c8")
const SLOTS := [
	# key label, icon, name key, cooldown field, mana cost field
	["↑←↓→", "sword", "bar_attack", "", ""],
	["Q", "strike", "bar_strike", "heavy_cd", "HEAVY_COST"],
	["R", "magic", "bar_magic", "magic_cd", "MAGIC_COST"],
	["Space", "roll", "bar_roll", "roll_cd", ""],
	["X", "bow", "bar_bow", "bow_cd", "BOW_COST"],
	["T", "ally", "bar_ally", "", ""],
	["V", "bandage", "bar_bandage", "", ""],
	["E", "hand", "bar_use", "", ""],
]

var host: Node
var dialogue: Control
var peak := {}
var clock := 0.0
var flash := {}
var costs := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	var width := SLOTS.size() * SLOT.x + (SLOTS.size() - 1) * GAP
	# nudged right so it never touches the health panel in the bottom-left corner
	offset_left = -width * .5 + 44
	offset_right = width * .5 + 44
	offset_top = -SLOT.y - 44
	offset_bottom = -18


func _process(delta: float) -> void:
	clock += delta
	if not is_instance_valid(host):
		return
	if costs.is_empty():
		var script: Script = host.get_script()
		while script:
			for key in script.get_script_constant_map():
				if not costs.has(key):
					costs[key] = script.get_script_constant_map()[key]
			script = script.get_base_script()
	visible = not (is_instance_valid(dialogue) and dialogue.visible) and int(host.get("hp")) > 0
	for key in flash.keys():
		flash[key] = maxf(0.0, flash[key] - delta)
	queue_redraw()


func _cooldown(field: String) -> float:
	if field.is_empty():
		return 0.0
	var raw = host.get(field)
	if raw == null:
		return 0.0
	var value: float = float(raw)
	# remember the longest value seen so the sweep shows the fraction left
	if value > float(peak.get(field, 0.0)) + .01:
		peak[field] = value
	if value <= 0.0 and float(peak.get(field, 0.0)) > 0.0:
		peak[field] = 0.0
		flash[field] = .35
	return value


func _draw() -> void:
	if not is_instance_valid(host):
		return
	var font: Font = Game.font if Game.font else ThemeDB.fallback_font
	var mana: float = float(host.get("mana"))
	for i in SLOTS.size():
		var info: Array = SLOTS[i]
		var at := Vector2(i * (SLOT.x + GAP), 0)
		var box := Rect2(at, SLOT)
		var cd := _cooldown(info[3])
		var ally := ""
		if info[1] == "ally":
			ally = String(host.call("chosen_ally")) if host.has_method("chosen_ally") and bool(host.get("expanded_story")) else ""
			cd = float(host.call("ally_cooldown", ally)) if not ally.is_empty() else 0.0
			var key := "ally_" + ally
			if cd > float(peak.get(key, 0.0)) + .01:
				peak[key] = cd
			info = info.duplicate()
			info[3] = key
		var cost: float = float(costs.get(info[4], 0.0)) if not String(info[4]).is_empty() else 0.0
		var usable := cd <= 0.0 and mana >= cost
		if info[1] == "bandage":
			usable = int(host.get("dressings")) > 0 and bool(host.get("expanded_story"))
		elif info[1] == "ally":
			usable = not ally.is_empty() and cd <= 0.0
		elif info[1] == "bow":
			usable = usable and host.get("bow_cd") != null and bool(host.get("expanded_story"))
		var tint := READY if usable else Color("#7c8790")
		draw_rect(box, DARK)
		draw_rect(box, FRAME if usable else Color("#56606a"), false, 2.0)
		draw_rect(box.grow(-4), Color("#ffffff0d"), false, 1.0)
		_icon(info[1], box.get_center() + Vector2(0, -4), tint)
		# cooldown sweep from the top, clockwise
		var top: float = float(peak.get(info[3], 0.0))
		if cd > 0.0 and top > 0.0:
			var left := clampf(cd / top, 0.0, 1.0)
			var points := PackedVector2Array([box.get_center()])
			var steps := 24
			for s in steps + 1:
				var a := -PI * .5 + TAU * (1.0 - left) + TAU * left * float(s) / steps
				points.append(box.get_center() + Vector2(cos(a), sin(a)) * 42.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_clip_poly(points, box)
			draw_string(font, box.position + Vector2(0, 38), "%.1f" % cd, HORIZONTAL_ALIGNMENT_CENTER, SLOT.x, 18, Color.WHITE)
		elif mana < cost:
			draw_rect(box.grow(-2), Color("#1a3a6a66"))
		if float(flash.get(info[3], 0.0)) > 0.0:
			draw_rect(box, Color(1, .9, .6, flash[info[3]] * 1.6), false, 3.0)
		# key cap in the top-left corner
		var label: String = info[0]
		var cap_w := maxf(20.0, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 8)
		var cap := Rect2(at + Vector2(-4, -8), Vector2(cap_w, 18))
		draw_rect(cap, Color("#e9d8ad"))
		draw_rect(cap, Color("#3a2a18"), false, 1.0)
		draw_string(font, cap.position + Vector2(0, 13), label, HORIZONTAL_ALIGNMENT_CENTER, cap.size.x, 12, Color("#2a1d12"))
		if info[1] == "bandage":
			draw_string(font, at + Vector2(0, SLOT.y - 6), "×%d" % int(host.get("dressings")), HORIZONTAL_ALIGNMENT_RIGHT, SLOT.x - 6, 13, tint)
		if cost > 0.0:
			draw_string(font, at + Vector2(6, SLOT.y - 6), str(int(cost)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#8fd4ff") if mana >= cost else Color("#ff8a80"))
		# name under the slot (the ally slot names the chosen batyr)
		var caption := Game.T(info[2])
		if info[1] == "ally" and not ally.is_empty():
			caption = Game.T("ally_short_" + ally)
		draw_string(font, at + Vector2(-3, SLOT.y + 16), caption, HORIZONTAL_ALIGNMENT_CENTER, SLOT.x + 6, 11, tint)


func _clip_poly(points: PackedVector2Array, box: Rect2) -> void:
	var clipped := PackedVector2Array()
	for p in points:
		clipped.append(Vector2(clampf(p.x, box.position.x + 2, box.end.x - 2), clampf(p.y, box.position.y + 2, box.end.y - 2)))
	draw_colored_polygon(clipped, Color("#000000a8"))


func _icon(kind: String, c: Vector2, tint: Color) -> void:
	match kind:
		"sword":
			draw_line(c + Vector2(-13, 13), c + Vector2(12, -12), tint, 4.0)
			draw_line(c + Vector2(-16, 6), c + Vector2(-6, 16), tint, 3.0)
			draw_line(c + Vector2(-17, 17), c + Vector2(-13, 13), tint, 4.0)
		"strike":
			draw_circle(c, 8.0, tint)
			for k in 8:
				var d := Vector2.RIGHT.rotated(k * TAU / 8.0 + clock * .5)
				draw_line(c + d * 11.0, c + d * 17.0, tint, 2.5)
		"magic":
			var star := PackedVector2Array()
			for k in 10:
				var r := 16.0 if k % 2 == 0 else 6.5
				star.append(c + Vector2.UP.rotated(k * TAU / 10.0) * r)
			draw_colored_polygon(star, Color("#8fd4ff") if tint == READY else tint)
		"roll":
			draw_arc(c, 13.0, -PI * .1, PI * 1.45, 20, tint, 3.5, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(13, -9), c + Vector2(20, 2), c + Vector2(7, 1)]), tint)
		"bandage":
			draw_rect(Rect2(c - Vector2(15, 6), Vector2(30, 12)), tint)
			draw_rect(Rect2(c - Vector2(4, 13), Vector2(8, 26)), Color("#d9534f") if tint == READY else tint)
		"ally":
			# a small figure with a raised arm: "call a friend"
			draw_circle(c + Vector2(0, -10), 6.0, tint)
			draw_line(c + Vector2(0, -4), c + Vector2(0, 10), tint, 4.0)
			draw_line(c + Vector2(0, 0), c + Vector2(-10, 6), tint, 3.0)
			draw_line(c + Vector2(0, 0), c + Vector2(11, -11), tint, 3.0)
			draw_line(c + Vector2(0, 10), c + Vector2(-7, 18), tint, 3.0)
			draw_line(c + Vector2(0, 10), c + Vector2(7, 18), tint, 3.0)
		"bow":
			draw_arc(c + Vector2(6, 0), 16.0, PI * .55, PI * 1.45, 18, tint, 3.0, true)
			draw_line(c + Vector2(-0.5, -15), c + Vector2(-0.5, 15), Color(tint, .7), 1.5)
			draw_line(c + Vector2(-14, 0), c + Vector2(15, 0), tint, 2.5)
			draw_colored_polygon(PackedVector2Array([c + Vector2(17, 0), c + Vector2(10, -5), c + Vector2(10, 5)]), tint)
		"hand":
			draw_circle(c + Vector2(0, 4), 9.0, tint)
			for k in 4:
				draw_line(c + Vector2(-6 + k * 4, 0), c + Vector2(-6 + k * 4, -13), tint, 3.0)
			draw_line(c + Vector2(-9, 6), c + Vector2(-15, -2), tint, 3.0)
