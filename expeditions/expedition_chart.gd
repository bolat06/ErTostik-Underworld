extends Control

var route: Node3D
var bounds := Rect2()
var scale_factor := 1.0
var focus := Vector2.INF

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -226
	offset_right = -17
	offset_top = 91
	offset_bottom = 344
	for room in route.floor_rects:
		bounds = bounds.merge(room) if bounds.has_area() else room
	scale_factor = minf(183.0 / bounds.size.x, 185.0 / bounds.size.y)

func project(p: Vector2) -> Vector2:
	return Vector2((size.x - bounds.size.x * scale_factor) / 2, 29) + (p - bounds.position) * scale_factor

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#141c29ed"))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#737a85"), false, 1)
	var text := ThemeDB.fallback_font
	draw_string(text, Vector2(11, 19), route.localized(route.data.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#f3dcc0"))
	var ink := Color("#" + str(route.data.accent))
	for room in route.floor_rects:
		draw_rect(Rect2(project(room.position), room.size * scale_factor), ink.darkened(.58))
	for detour in route.data.detours:
		for box in detour.rects:
			var water: Rect2 = route.rect(box)
			draw_rect(Rect2(project(water.position), water.size * scale_factor),
				ink.lightened(.2) if route.has_flag(detour.key) else Color("#315776"))
	if is_instance_valid(route.guide) and route.guide.active_map:
		var from: Vector3 = route.host.hero.position
		for next in route.guide.trimmed(from):
			var start := project(Vector2(from.x, from.z))
			var finish := project(Vector2(next.x, next.z))
			draw_line(start, finish, Color("#18262ee8"), 3.1, true)
			draw_line(start, finish, Color("#92e7d9e8"), 1.45, true)
			from = next
	for key in route.data.camps:
		var at: Vector3 = route.camp_position(key)
		draw_circle(project(Vector2(at.x, at.z)), 3.1, Color("#7ecaae"))
	for key in route.data.actions:
		var at: Vector3 = route.action_position(key)
		if key == "Cache" and route.host.hero.position.distance_to(at) > 9.5 and not route.has_flag(key):
			continue
		var point := project(Vector2(at.x, at.z))
		draw_circle(point, 3.37, Color("#141b25"))
		draw_circle(point, 2.45, Color("#82d3b0") if route.has_flag(key) else Color("#f2be74"))
	if is_instance_valid(route.guide) and route.guide.active_map and not route.guide.goal.is_empty():
		var goal_at: Vector3 = route.guide.goal.at
		var p := project(Vector2(goal_at.x, goal_at.z))
		draw_circle(p, 7.0, Color("#182027"))
		draw_arc(p, 6.5, 0.0, TAU, 24, Color("#ffdf9b"), 1.5, true)
		draw_circle(p, 2.7, Color("#ffe4ae"))
	if focus.is_finite() and route.note_time > 0:
		draw_arc(project(focus), 7.0, 0, TAU, 20, Color("#ffb57d"), 1.2, true)
	if is_instance_valid(route.host.hero):
		var pos: Vector3 = route.host.hero.position
		draw_circle(project(Vector2(pos.x, pos.z)), 4.1, Color("#fff0d8"))
	var count: int = route.count_flags(route.data.fights.map(func(key): return "guard_" + str(key)))
	var line: String = route.localized(["Күзет: %d/%d", "Дозоры: %d/%d", "Patrols: %d/%d"]) % [count, route.data.fights.size()]
	draw_string(text, Vector2(11, size.y - 9), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#aebfcb"))
