extends Control

var route: RefCounted

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -198
	offset_right = -20
	offset_top = 94
	offset_bottom = 284

func _draw() -> void:
	if not route:
		return
	var frame := Rect2(Vector2.ZERO, size)
	draw_rect(frame, Color("#151e25e9"))
	draw_rect(frame, Color("#81745a"), false, 1.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(12, 21), Game.T("fork_map"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#efdab3"))
	for room: Rect2 in route.ROOMS:
		var color := Color("#657a82")
		if room == route.WEST_ROOM:
			color = Color("#72af93") if route.charged[0] else Color("#a9896c")
		elif room == route.EAST_ROOM:
			color = Color("#72af93") if route.charged[1] else Color("#a77961")
		elif room == route.VAULT:
			color = Color("#eaca79") if route.charged[0] and route.charged[1] else Color("#455054")
		var rect := Rect2(project(room.position), room.size * Vector2(3.78, 3.06))
		draw_rect(rect, color)
		draw_rect(rect, color.lightened(.32), false, .78)
	var guide: Vector3 = route.NPC_AT
	draw_circle(project(Vector2(guide.x, guide.z)), 2.25, Color("#8cead1"))
	var hero: Vector3 = route.host.hero.position
	draw_circle(project(Vector2(hero.x, hero.z)), 4.2, Color("#0d1620"))
	draw_circle(project(Vector2(hero.x, hero.z)), 2.85, Color("#fff0ba"))
	var charge := "%d / 2" % (int(route.charged[0]) + int(route.charged[1]))
	draw_string(font, Vector2(13, size.y - 8), Game.T("fork_map_seals", [charge]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#d6e5dc"))

func project(point: Vector2) -> Vector2:
	return Vector2(83, 28) + Vector2(point.x * 3.78, (point.y - 10) * 3.06)
