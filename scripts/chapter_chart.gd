extends Control
## Chapter map.
## Small: a round compass minimap centred on Er Tostik that turns with him (his facing is always "up"),
##        with fog of war, live enemy dots, goals, chest, trader and the boss gate.
## Large (Tab): north-up parchment atlas of everything discovered, facing arrow and an icon legend.

const Arenas = preload("res://scripts/chapter_arenas.gd")
const RADIUS := 98.0
const ZOOM := 7.2   # minimap pixels per metre
const INK := Color("#4a3624")
const PAPER := Color("#d8c39a")
const PAPER_DARK := Color("#b89c6e")
const FLOOR := Color("#f0e2c2")
const ARENA := Color("#c98d62")
const FOG := Color("#8f7652")
const GOAL := Color("#c2461f")
const DONE := Color("#3f9a62")
const ENEMY := Color("#d22d2d")
const HERO := Color("#2fd6b0")
const GOLD := Color("#e0a52a")
const LEVELS := [6.4, 3.2, 0.0]

var route: RefCounted
var large := false
var outlines: Array[Rect2] = []
var levels: Array[float] = []
var seen: Array[bool] = []
var arena_start := 0
var bounds := Rect2()
var factor := 1.0
var origin := Vector2.ZERO
var heading := 0.0
var clock := 0.0
var mask: Control
var view: Control
var dial: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cave: bool = route.style_name == "cave"
	var footprints: Array = route.ROOMS if cave else route.rooms
	for rect: Rect2 in footprints:
		_add(rect)
	if route.style_name == "lake":
		_add(route._rect(route.data.bridge))
	_add(Rect2(-1, 7, 2, 4), 0.0)
	arena_start = outlines.size()
	for rect: Rect2i in Arenas.ROOMS[route.style_name]:
		_add(Rect2(rect), 0.0)
	_add(Rect2(-1, -10, 2, 8), 0.0)
	if cave:
		_add(Rect2(-5, -15, 10, 6), 0.0)
	bounds = outlines[0]
	for rect in outlines:
		bounds = bounds.merge(rect)
	# round minimap: a circle that clips the turning map inside it
	mask = Control.new()
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.draw.connect(func(): mask.draw_circle(mask.size * .5, RADIUS, Color.WHITE))
	add_child(mask)
	view = Control.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.draw.connect(_draw_minimap)
	mask.add_child(view)
	dial = Control.new()
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dial.draw.connect(_draw_dial)
	add_child(dial)
	_layout()


func _add(rect: Rect2, level := -1.0) -> void:
	outlines.append(rect)
	if level < 0.0:
		var mid := rect.get_center().y
		level = route.height(mid) if route.has_method("height") else (6.4 if mid >= 38.0 else (3.2 if mid >= 16.0 else 0.0))
	levels.append(level)
	seen.append(false)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_TAB and not route.host.reading:
		large = not large
		_layout()
		visible = true
		queue_redraw()
		get_viewport().set_input_as_handled()


func _layout() -> void:
	if large:
		set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		offset_left = -300
		offset_right = 300
		offset_top = -320
		offset_bottom = 320
	else:
		set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		offset_left = -238
		offset_right = -18
		offset_top = 88
		offset_bottom = 328
	if mask:
		mask.visible = not large
		dial.visible = not large
		mask.position = Vector2(0, 0)
		mask.size = Vector2(size.x, size.x)
		view.size = mask.size
		dial.size = Vector2(size.x, size.y)


func _process(delta: float) -> void:
	clock += delta
	var hero: Node3D = route.host.hero
	if not is_instance_valid(hero):
		return
	# fog of war: rooms open up as the hero comes near them
	var at := Vector2(hero.position.x, hero.position.z)
	for i in outlines.size():
		if not seen[i] and outlines[i].grow(2.6).has_point(at) and absf(levels[i] - hero.position.y) < 1.8:
			seen[i] = true
	if route.get("boss_ready") or hero.position.z < 9.0:
		for i in range(arena_start, outlines.size()):
			seen[i] = true
	heading = lerp_angle(heading, hero.rotation.y, minf(1.0, delta * 7.0))
	if not large:
		mask.size = Vector2(size.x, size.x)
		view.size = mask.size
		dial.size = size
		mask.queue_redraw()
		view.queue_redraw()
		dial.queue_redraw()


# ------------------------------------------------------------------ shared data

func _marks() -> Array:
	# [world position, kind, done]
	var out: Array = []
	if route.style_name == "cave":
		var charged: Array = route.get("charged") if route.get("charged") else [false, false]
		out.append([route.WEST_SEAL, "goal", charged[0]])
		out.append([route.EAST_SEAL, "goal", charged[1]])
		out.append([route.VAULT_CACHE, "chest", false])
		out.append([route.NPC_AT, "guide", false])
	else:
		var lit: Array = route.lit
		for i in route.data.controls.size():
			out.append([route._point(route.data.controls[i]), "goal", i < lit.size() and lit[i]])
		if route.data.has("cache"):
			out.append([route._point(route.data.cache), "chest", Game.data.route_loot.has(route.style_name + ":chapter")])
		out.append([route.GUIDE_AT, "guide", false])
		if is_instance_valid(route.get("camp_trader")):
			out.append([route.camp_trader.position, "trader", false])
	out.append([Vector3(0, 0, 9.4), "boss", false])
	return out


func _enemies() -> Array:
	var out: Array = []
	for group in route.groups:
		for patrol in group:
			var body = patrol.actor.body
			if is_instance_valid(body) and body.visible and patrol.actor.hp > 0:
				out.append(body.position)
	var pack = route.get("pack")
	if pack:
		for beast in pack.beasts:
			if not beast.asleep and beast.actor.hp > 0 and is_instance_valid(beast.actor.body):
				out.append(beast.actor.body.position)
	var foe = route.host.get("foe")
	if foe and is_instance_valid(foe.body) and foe.body.visible and foe.hp > 0:
		out.append(foe.body.position)
	return out


func _room_seen(at: Vector3) -> bool:
	var p := Vector2(at.x, at.z)
	for i in outlines.size():
		if seen[i] and outlines[i].grow(.6).has_point(p):
			return true
	return false


func _title() -> String:
	var key: String = {"cave": "dark_cave_title", "mine": "zhelayak_title", "lake": "koltausar_title", "shadow": "sakkulak_title",
		"prison": "tolagay_title", "surface": "duley_title"}[route.style_name]
	return Game.T(key)


func _floor_name(y: float) -> String:
	return Game.T("floor_progress", [1 if y > 4.8 else (2 if y > 1.6 else 3)])


# ------------------------------------------------------------------ icons (drawn on any canvas item)

static func _icon(c: CanvasItem, kind: String, at: Vector2, s: float, done := false, pulse := 0.0) -> void:
	match kind:
		"goal":
			var tint := DONE if done else GOAL
			if not done:
				c.draw_arc(at, s * (1.5 + pulse * .6), 0, TAU, 20, Color(tint, .55 * (1.0 - pulse)), 1.5, true)
			var rune := PackedVector2Array([at + Vector2(0, -s), at + Vector2(s * .8, 0), at + Vector2(0, s), at + Vector2(-s * .8, 0)])
			c.draw_colored_polygon(rune, tint)
			c.draw_polyline(rune + PackedVector2Array([rune[0]]), INK, 1.0, true)
			if done:
				c.draw_polyline(PackedVector2Array([at + Vector2(-s * .4, 0), at + Vector2(-s * .1, s * .35), at + Vector2(s * .45, -s * .35)]), Color.WHITE, 1.4, true)
		"chest":
			var box := Rect2(at - Vector2(s, s * .7), Vector2(s * 2, s * 1.4))
			c.draw_rect(box, Color("#7a5a3a") if done else GOLD)
			c.draw_rect(box, INK, false, 1.0)
			c.draw_line(at - Vector2(s, s * .15), at + Vector2(s, -s * .15), INK, 1.0)
		"guide":
			c.draw_circle(at, s * .8, Color("#f4e6c8"))
			c.draw_arc(at, s * .8, 0, TAU, 14, INK, 1.0, true)
			c.draw_circle(at + Vector2(0, -s * .1), s * .3, INK)
		"trader":
			c.draw_circle(at, s * .85, GOLD)
			c.draw_arc(at, s * .85, 0, TAU, 14, INK, 1.0, true)
			c.draw_rect(Rect2(at - Vector2(s * .25, s * .25), Vector2(s * .5, s * .5)), INK)
		"boss":
			c.draw_circle(at, s * 1.05, Color("#2a1a12"))
			c.draw_circle(at + Vector2(-s * .38, -s * .1), s * .26, Color("#ff6a3a"))
			c.draw_circle(at + Vector2(s * .38, -s * .1), s * .26, Color("#ff6a3a"))
			c.draw_line(at + Vector2(-s * .45, s * .5), at + Vector2(s * .45, s * .5), Color("#ff6a3a"), 1.2)
		"enemy":
			c.draw_circle(at, s * (.75 + pulse * .2), ENEMY)
			c.draw_arc(at, s * .75, 0, TAU, 12, Color("#3a0808"), 1.0, true)
		"stairs":
			for k in 3:
				c.draw_line(at + Vector2(-s, (k - 1) * s * .55), at + Vector2(s, (k - 1) * s * .55), INK, 1.2)


static func _hero_arrow(c: CanvasItem, at: Vector2, angle: float, s: float) -> void:
	var tip := Vector2(0, -s * 1.25).rotated(angle)
	var left := Vector2(-s * .8, s * .8).rotated(angle)
	var right := Vector2(s * .8, s * .8).rotated(angle)
	var notch := Vector2(0, s * .35).rotated(angle)
	var shape := PackedVector2Array([at + tip, at + right, at + notch, at + left])
	c.draw_colored_polygon(shape, HERO)
	c.draw_polyline(shape + PackedVector2Array([shape[0]]), INK, 1.4, true)


# ------------------------------------------------------------------ minimap (turns with the hero)

func _draw_minimap() -> void:
	var hero: Node3D = route.host.hero
	if not is_instance_valid(hero):
		return
	var centre := view.size * .5
	var me := Vector2(hero.position.x, hero.position.z)
	var level := hero.position.y
	view.draw_rect(Rect2(Vector2.ZERO, view.size), FOG)
	# old parchment fibres
	for i in 60:
		var px := float(posmod(i * 197 + 17, int(view.size.x)))
		var py := float(posmod(i * 73 + i * i * 13, int(view.size.y)))
		view.draw_line(Vector2(px, py), Vector2(px + i % 5 + 2, py + 1), Color("#5a442a22"))
	view.draw_set_transform(centre, heading, Vector2(ZOOM, ZOOM))
	var line := 1.3 / ZOOM
	for i in outlines.size():
		if not seen[i]:
			continue
		var r := Rect2(outlines[i].position - me, outlines[i].size)
		view.draw_rect(r.grow(line * 1.6), INK)
	for i in outlines.size():
		if not seen[i]:
			continue
		var r := Rect2(outlines[i].position - me, outlines[i].size)
		var base := ARENA if i >= arena_start else FLOOR
		var other := absf(levels[i] - level) > 1.6
		view.draw_rect(r, base.darkened(.32) if other else base)
	# faint tile grid on the hero's floor
	for gx in range(floori(me.x - 16), ceili(me.x + 16), 2):
		view.draw_line(Vector2(gx - me.x, -16), Vector2(gx - me.x, 16), Color("#6b512f1c"), line)
	for gz in range(floori(me.y - 16), ceili(me.y + 16), 2):
		view.draw_line(Vector2(-16, gz - me.y), Vector2(16, gz - me.y), Color("#6b512f1c"), line)
	view.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var pulse := fmod(clock * 1.2, 1.0)
	for mark: Array in _marks():
		var at: Vector3 = mark[0]
		if not _room_seen(at) and mark[1] != "boss":
			continue
		var p := centre + (Vector2(at.x, at.z) - me).rotated(heading) * ZOOM
		if p.distance_to(centre) > RADIUS - 6.0:
			p = centre + (p - centre).limit_length(RADIUS - 8.0)  # far goals stick to the rim
		_icon(view, mark[1], p, 5.0, mark[2], pulse)
	for at: Vector3 in _enemies():
		if absf(at.y - level) > 1.6:
			continue
		var p := centre + (Vector2(at.x, at.z) - me).rotated(heading) * ZOOM
		if p.distance_to(centre) < RADIUS:
			_icon(view, "enemy", p, 4.2, false, sin(clock * 9.0) * .5 + .5)
	# sight cone ahead of the hero
	var cone := PackedVector2Array([centre, centre + Vector2(-26, -58), centre + Vector2(26, -58)])
	view.draw_colored_polygon(cone, Color(HERO, .10))
	_hero_arrow(view, centre, 0.0, 7.5)


func _draw_dial() -> void:
	var centre := Vector2(size.x * .5, size.x * .5)
	# brass ring with tick marks
	dial.draw_arc(centre, RADIUS + 5.0, 0, TAU, 64, Color("#2a1d12"), 9.0, true)
	dial.draw_arc(centre, RADIUS + 5.0, 0, TAU, 64, Color("#c9a25a"), 5.0, true)
	dial.draw_arc(centre, RADIUS + 1.0, 0, TAU, 64, INK, 1.4, true)
	for k in 36:
		var a := heading + k * TAU / 36.0
		var dir := Vector2(sin(a), -cos(a))
		var inner := RADIUS + (1.0 if k % 9 == 0 else 3.0)
		dial.draw_line(centre + dir * inner, centre + dir * (RADIUS + 8.0), Color("#5a3d1e"), 1.4 if k % 9 == 0 else .8)
	# cardinal letters turn with the world
	var names := Game.T("map_dirs").split(" ")
	for k in 4:
		var a := heading + k * PI * .5
		var dir := Vector2(sin(a), -cos(a))
		var p := centre + dir * (RADIUS + 5.0)
		dial.draw_circle(p, 9.0 if k == 0 else 7.0, Color("#7a2a14") if k == 0 else Color("#2a1d12"))
		var txt: String = names[k]
		var w := 13 if k == 0 else 10
		dial.draw_string(Game.font if Game.font else ThemeDB.fallback_font, p + Vector2(-w * .36, w * .36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, w, Color("#f6e7c4"))
	# floor and title plate under the dial
	var plate := Rect2(Vector2(8, size.x + 6), Vector2(size.x - 16, 26))
	dial.draw_rect(plate, Color("#2a1d12d8"))
	dial.draw_rect(plate, Color("#c9a25a"), false, 1.2)
	var hero: Node3D = route.host.hero
	var line := _floor_name(hero.position.y) if is_instance_valid(hero) else ""
	dial.draw_string(Game.font if Game.font else ThemeDB.fallback_font, plate.position + Vector2(0, 18), line + "  ·  Tab", HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 13, Color("#f2dfb4"))


# ------------------------------------------------------------------ atlas (Tab)

func project(p: Vector2) -> Vector2:
	return origin + (p - bounds.position) * factor


func _draw() -> void:
	if not large or outlines.is_empty():
		return
	var font: Font = Game.font if Game.font else ThemeDB.fallback_font
	var top := 64.0
	var bottom := 78.0
	factor = minf((size.x - 60) / bounds.size.x, (size.y - top - bottom) / bounds.size.y)
	origin = Vector2((size.x - bounds.size.x * factor) * .5, top + (size.y - top - bottom - bounds.size.y * factor) * .5)
	# parchment with burnt edge and a double ornamental border
	draw_rect(Rect2(Vector2(-6, -6), size + Vector2(12, 12)), Color("#00000070"))
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	for i in 420:
		var px := posmod(i * 197 + 17, int(size.x) - 16) + 8
		var py := posmod(i * 73 + i * i * 13, int(size.y) - 16) + 8
		draw_line(Vector2(px, py), Vector2(px + i % 6 + 1, py + 1), Color("#63472918"))
	for k in 12:
		draw_rect(Rect2(Vector2(k, k), size - Vector2(k, k) * 2), Color(PAPER_DARK, .12 * (12 - k) / 12.0), false, 1.0)
	draw_rect(Rect2(Vector2(10, 10), size - Vector2(20, 20)), INK, false, 2.0)
	draw_rect(Rect2(Vector2(16, 16), size - Vector2(32, 32)), Color("#8a6a44"), false, 1.0)
	for corner in [Vector2(16, 16), Vector2(size.x - 16, 16), Vector2(16, size.y - 16), size - Vector2(16, 16)]:
		_ornament(corner)
	draw_string(font, Vector2(20, 46), _title(), HORIZONTAL_ALIGNMENT_CENTER, size.x - 40, 22, INK)
	# rooms: discovered ones inked in, unknown ones only sketched
	for i in outlines.size():
		var box := Rect2(project(outlines[i].position), outlines[i].size * factor)
		if seen[i]:
			draw_rect(box.grow(1.6), INK)
	for i in outlines.size():
		var box := Rect2(project(outlines[i].position), outlines[i].size * factor)
		if seen[i]:
			var base := ARENA if i >= arena_start else FLOOR
			draw_rect(box, base.lerp(PAPER_DARK, .18 if levels[i] < 1.6 else (.08 if levels[i] < 4.8 else 0.0)))
		else:
			_dashed(box, Color("#7a5e3a80"))
	for x in range(ceili(bounds.position.x), ceili(bounds.end.x), 2):
		draw_line(project(Vector2(x, bounds.position.y)), project(Vector2(x, bounds.end.y)), Color("#71563118"))
	for y in range(ceili(bounds.position.y), ceili(bounds.end.y), 2):
		draw_line(project(Vector2(bounds.position.x, y)), project(Vector2(bounds.end.x, y)), Color("#71563118"))
	# floor labels down the left margin
	for f in 3:
		var y: float = [47.0, 25.0, 3.0][f]
		if y >= bounds.position.y and y <= bounds.end.y:
			draw_string(font, project(Vector2(bounds.position.x, y)) + Vector2(-2, 0), str(f + 1), HORIZONTAL_ALIGNMENT_RIGHT, -1, 15, Color("#7a5e3a"))
	draw_set_transform(project(Vector2(0, 37)), 0, Vector2.ONE)
	_icon(self, "stairs", Vector2.ZERO, 6.0)
	draw_set_transform(project(Vector2(0, 13)), 0, Vector2.ONE)
	_icon(self, "stairs", Vector2.ZERO, 6.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var pulse := fmod(clock * 1.2, 1.0)
	for mark: Array in _marks():
		var at: Vector3 = mark[0]
		if _room_seen(at) or mark[1] in ["boss", "goal"]:
			_icon(self, mark[1], project(Vector2(at.x, at.z)), 7.0, mark[2], pulse)
	for at: Vector3 in _enemies():
		if _room_seen(at):
			_icon(self, "enemy", project(Vector2(at.x, at.z)), 4.6, false, sin(clock * 9.0) * .5 + .5)
	var hero: Node3D = route.host.hero
	if is_instance_valid(hero):
		var me := project(Vector2(hero.position.x, hero.position.z))
		draw_circle(me, 13.0, Color(HERO, .16 + .1 * sin(clock * 4.0)))
		_hero_arrow(self, me, -hero.rotation.y, 8.0)
	# compass rose
	var rose := Vector2(size.x - 58, 92)
	draw_circle(rose, 20, Color("#efe0bd"))
	draw_arc(rose, 20, 0, TAU, 32, INK, 1.4, true)
	draw_colored_polygon(PackedVector2Array([rose + Vector2(0, -28), rose + Vector2(6, 0), rose + Vector2(-6, 0)]), Color("#7a2a14"))
	draw_colored_polygon(PackedVector2Array([rose + Vector2(0, 28), rose + Vector2(6, 0), rose + Vector2(-6, 0)]), INK)
	draw_line(rose + Vector2(-26, 0), rose + Vector2(26, 0), INK, 1.2)
	draw_string(font, rose + Vector2(-6, -31), Game.T("map_north"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#7a2a14"))
	# icon legend
	var items := [["goal", "map_goal"], ["chest", "map_chest"], ["trader", "map_trader"], ["enemy", "map_enemy"], ["boss", "map_boss"]]
	var step := (size.x - 60) / (items.size() + 1)
	var row := size.y - 40
	_hero_arrow(self, Vector2(38, row - 4), 0.0, 6.0)
	draw_string(font, Vector2(50, row + 1), Game.T("map_you"), HORIZONTAL_ALIGNMENT_LEFT, step - 22, 13, INK)
	for k in items.size():
		var x: float = 30 + step * (k + 1)
		_icon(self, items[k][0], Vector2(x + 8, row - 4), 6.0, false, 0.0)
		draw_string(font, Vector2(x + 20, row + 1), Game.T(items[k][1]), HORIZONTAL_ALIGNMENT_LEFT, step - 24, 13, INK)
	draw_string(font, Vector2(20, size.y - 20), Game.T("map_hint"), HORIZONTAL_ALIGNMENT_CENTER, size.x - 40, 11, Color("#7a5e3a"))


func _ornament(at: Vector2) -> void:
	# small steppe "қошқар мүйіз" curl at each corner
	var flip := Vector2(1 if at.x < size.x * .5 else -1, 1 if at.y < size.y * .5 else -1)
	var c := at + flip * 14.0
	draw_arc(c, 8, 0, TAU, 18, INK, 1.3, true)
	draw_arc(c + flip * Vector2(9, 0), 4.5, 0, TAU, 12, INK, 1.1, true)
	draw_arc(c + flip * Vector2(0, 9), 4.5, 0, TAU, 12, INK, 1.1, true)
	draw_circle(c, 2.2, Color("#7a2a14"))


func _dashed(box: Rect2, tint: Color) -> void:
	var corners := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y), box.position]
	for k in 4:
		var a: Vector2 = corners[k]
		var b: Vector2 = corners[k + 1]
		var length := a.distance_to(b)
		var t := 0.0
		while t < length:
			draw_line(a.lerp(b, t / length), a.lerp(b, minf(1.0, (t + 4.0) / length)), tint, 1.0)
			t += 8.0
