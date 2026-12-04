extends Node3D
## Renders the active objective and a short trail on traversable floor.

const GRID := .8
const STEPS := [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]
const TRAIL_INK := Color("#9bf7e6")
const GOAL_INK := Color("#ffd384")
const OUTLINE := Color("#16272b")
const ARROWS := ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"]
const TRAIL_COUNT := 6

var goal: Dictionary = {}
var trail: Array[Vector3] = []
var floor_cache: Dictionary = {}
var route_revision := ""
var route_goal := ""
var planned_from := Vector3.INF
var active_map := false
var glyphs: Array[MeshInstance3D] = []
var marker: Node3D
var plaque: Label3D
var header: PanelContainer
var caption: Label
var signs: Array[Dictionary] = []

func _ready() -> void:
	var arrow := arrow_mesh()
	for i in TRAIL_COUNT:
		var item := MeshInstance3D.new()
		item.name = "TrailArrow%d" % (i + 1)
		item.mesh = arrow
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(item)
		glyphs.append(item)
	marker = Node3D.new()
	marker.name = "ObjectiveMarker"
	add_child(marker)
	add_plate(marker, ring_mesh(.51, .67), OUTLINE, Vector3(0, .21, 0))
	add_plate(marker, ring_mesh(.55, .633), GOAL_INK, Vector3(0, .225, 0))
	var icon := Label3D.new()
	icon.text = "◆"
	icon.font_size = 45
	icon.outline_size = 13
	icon.pixel_size = .012
	icon.modulate = GOAL_INK
	icon.outline_modulate = OUTLINE
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.add_child(icon)
	icon.position.y = 2.05
	plaque = Label3D.new()
	plaque.font_size = 31
	plaque.outline_size = 12
	plaque.pixel_size = .009
	plaque.modulate = Color("#fff0c7")
	plaque.outline_modulate = Color("#182027")
	plaque.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.add_child(plaque)
	plaque.position.y = 2.52
	build_card()
	clear()

func add_sign(at: Vector3, text: String, points_to: String) -> void:
	var sign := Label3D.new()
	sign.text = text
	sign.font_size = 30
	sign.outline_size = 10
	sign.pixel_size = .0075
	sign.modulate = Color("#e3d5b4")
	sign.outline_modulate = Color("#1b262e")
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(sign)
	sign.global_position = at + Vector3.UP * 1.72
	sign.hide()
	signs.append({"label": sign, "at": at, "key": points_to})

func clear() -> void:
	goal = {}
	active_map = false
	route_goal = ""
	trail.clear()
	header.hide()
	marker.hide()
	for item in glyphs:
		item.hide()
	for sign in signs:
		sign.label.hide()

func update_goal(camera: Camera3D, at: Vector3, target: Dictionary, walkable: Callable,
		height: Callable, revision: String, planned: Array[Vector3] = []) -> void:
	if target.is_empty():
		clear()
		return
	goal = target
	active_map = true
	var target_at: Vector3 = target.at
	if route_revision != revision:
		floor_cache.clear()
		route_revision = revision
		route_goal = ""
	if not walkable.is_valid():
		trail = planned
	elif route_goal != target.id or planned_from.distance_squared_to(at) >= 3.24:
		route_goal = target.id
		planned_from = at
		trail = find_path(at, target_at, float(target.get("reach", 1.2)), walkable, height)
	draw_route(camera, at, target_at, height, walkable)

func draw_route(camera: Camera3D, at: Vector3, target_at: Vector3, height: Callable, walkable: Callable) -> void:
	var distance := flat(target_at - at).length()
	var along := trimmed(at)
	var leg := at
	var path_distance := 0.0
	for turn in along:
		path_distance += flat(turn - leg).length()
		leg = turn
	var visible_marker: bool = goal.get("marker", true) and distance < 11.0 and \
			(distance < 2.5 or (not along.is_empty() and path_distance < 15.0)) and not camera.is_position_behind(target_at)
	marker.visible = visible_marker
	marker.global_position = target_at
	plaque.visible = distance < 6.4
	plaque.text = goal.label
	var near_use := str(goal.get("key", "")) != "" and distance < float(goal.get("use", 1.72)) and absf(at.y - target_at.y) < 1.4
	var guidance := ""
	if near_use:
		guidance = str(goal.key) + "  ·  "
	var forward_point := at
	var previous := at
	var remaining := 1.0
	var index := 0
	for end in along:
		var segment := flat(end - previous)
		var length := segment.length()
		if length < .06:
			continue
		var direction := segment / length
		while remaining <= length and index < glyphs.size():
			var where := previous.lerp(end, remaining / length)
			if flat(where - target_at).length() < .70:
				break
			if walkable.is_valid() and not walkable.call(where, .21):
				remaining += 1.37
				continue
			var item := glyphs[index]
			var y := float(height.call(where)) if height.is_valid() else where.y
			item.global_position = Vector3(where.x, y + .24, where.z)
			item.rotation.y = atan2(-direction.x, -direction.z)
			item.show()
			if index == 0:
				forward_point = item.global_position
			index += 1
			remaining += 1.37
		if index >= glyphs.size():
			break
		if remaining > length:
			remaining -= length
		previous = end
	for i in range(index, glyphs.size()):
		glyphs[i].hide()
	if not near_use:
		if index > 0:
			guidance = screen_arrow(camera, at, forward_point) + "  "
		elif visible_marker and distance > 1.2 and (not trail.is_empty() or distance < 3.1):
			guidance = screen_arrow(camera, at, target_at) + "  "
	caption.text = guidance + str(goal.label)
	header.show()
	for sign in signs:
		sign.label.visible = sign.key != goal.id and flat(sign.at - at).length_squared() <= 38.0

func trimmed(at: Vector3) -> Array[Vector3]:
	if trail.size() < 2:
		return trail
	var nearest := 0
	var score := INF
	for i in trail.size():
		var distance := flat(trail[i] - at).length_squared()
		if distance <= score:
			score = distance
			nearest = i
	if nearest + 1 < trail.size() and score < .27:
		nearest += 1
	return trail.slice(nearest)

func find_path(from: Vector3, to: Vector3, reach: float, walkable: Callable, height: Callable) -> Array[Vector3]:
	if flat(to - from).length() <= reach:
		return []
	var origin := key_at(from)
	var seen := {origin: origin}
	var queue: Array[Vector2i] = [origin]
	var chosen := origin
	var found := false
	var cursor := 0
	while cursor < queue.size() and cursor < 12000:
		var cell := queue[cursor]
		cursor += 1
		var position := point(cell, height)
		if flat(to - position).length() <= reach:
			chosen = cell
			found = true
			break
		for step in STEPS:
			var next: Vector2i = cell + step
			if seen.has(next):
				continue
			if not floor_cache.has(next):
				floor_cache[next] = walkable.call(point(next, height), .34)
			if not floor_cache[next]:
				continue
			var midpoint := point(next, height).lerp(position, .5)
			if not walkable.call(midpoint, .34):
				continue
			seen[next] = cell
			queue.append(next)
	if not found:
		return []
	var points: Array[Vector3] = []
	while chosen != origin:
		points.push_front(point(chosen, height))
		chosen = seen[chosen]
	# Keep turns explicit. Straight runs can share one segment.
	var simple: Array[Vector3] = []
	for i in points.size():
		if i == 0 or i == points.size() - 1 or not (points[i] - points[i - 1]).normalized().is_equal_approx((points[i + 1] - points[i]).normalized()):
			simple.append(points[i])
	return simple

static func key_at(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / GRID), roundi(at.z / GRID))

static func point(cell: Vector2i, height: Callable) -> Vector3:
	var pos := Vector3(cell.x * GRID, 0, cell.y * GRID)
	pos.y = float(height.call(pos))
	return pos

static func flat(a: Vector3) -> Vector3:
	return Vector3(a.x, 0, a.z)

func screen_arrow(camera: Camera3D, a: Vector3, b: Vector3) -> String:
	var axis := camera.unproject_position(b) - camera.unproject_position(a)
	return ARROWS[posmod(roundi(axis.angle() / (PI / 4.0)), 8)]

func build_card() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	header = PanelContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	header.offset_left = -166
	header.offset_right = 166
	header.offset_top = 21
	header.offset_bottom = 65
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#17242cef")
	style.border_color = Color("#b2925f")
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	header.add_theme_stylebox_override("panel", style)
	caption = Label.new()
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_color_override("font_color", Color("#ffe0a4"))
	caption.add_theme_font_size_override("font_size", 17)
	header.add_child(caption)

func add_plate(root_node: Node3D, mesh: Mesh, color: Color, where: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = ink(color)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_node.add_child(part)
	part.position = where

func ink(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func ring_mesh(inner: float, outer: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 42:
		var a := Vector3(cos(TAU * i / 42.0), 0, sin(TAU * i / 42.0))
		var b := Vector3(cos(TAU * (i + 1) / 42.0), 0, sin(TAU * (i + 1) / 42.0))
		for v in [a * inner, a * outer, b * outer, a * inner, b * outer, b * inner]:
			tool.add_vertex(v)
	return tool.commit()

func arrow_mesh() -> ArrayMesh:
	var result := ArrayMesh.new()
	for layer in 2:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(ink(OUTLINE if layer == 0 else TRAIL_INK))
		var wide := .317 if layer == 0 else .232
		var bottom := .195 if layer == 0 else .125
		var tip := -.309 if layer == 0 else -.230
		var center := -.028 if layer == 0 else -.064
		var y := float(layer) * .009
		for position in [
			Vector3(0, y, tip), Vector3(wide, y, bottom), Vector3(0, y, center),
			Vector3(0, y, tip), Vector3(0, y, center), Vector3(-wide, y, bottom)]:
			tool.add_vertex(position)
		tool.commit(result)
	return result

