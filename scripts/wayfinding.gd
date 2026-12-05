extends Node3D
## Renders the active objective and a short trail on traversable floor.

const GRID := .8
const STEPS := [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]
const TRAIL_INK := Color("#ff5236")
const TRAIL_GLOW := Color("#ffb08a")
const GOAL_INK := Color("#ffd384")
const OUTLINE := Color("#16272b")
const ARROWS := ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"]
const TRAIL_COUNT := 5
const SPACING := 1.75
var pulse_clock := 0.0

var goal: Dictionary = {}
var trail: Array[Vector3] = []
var floor_cache: Dictionary = {}
var route_revision := ""
var route_goal := ""
var planned_from := Vector3.INF
var active_map := false
var glyphs: Array[MeshInstance3D] = []
## One compass arrow that circles the hero's feet and turns smoothly (any of 360°)
## toward the next bend of the walkable path, not straight through walls.
const ORBIT := 1.25
const TURN_RATE := 11.0
var pointer: Node3D
var pointer_yaw := 0.0
var pointer_goal_yaw := 0.0
var pointer_wanted := false
var pointer_fresh := true
var pointer_floor := 0.0
var hero_at := Vector3.ZERO
var hero: Node3D  # followed every rendered frame so the arrow never lags behind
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
	pointer = Node3D.new()
	pointer.name = "CompassArrow"
	add_child(pointer)
	var blade := MeshInstance3D.new()
	blade.mesh = arrow_mesh(true)
	blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blade.scale = Vector3(1.15, 1, 1.15)
	pointer.add_child(blade)
	pointer.hide()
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
	pointer_wanted = false
	pointer_fresh = true
	if is_instance_valid(pointer):
		pointer.hide()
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
	var remaining := 1.1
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
				remaining += SPACING
				continue
			var item := glyphs[index]
			var y := float(height.call(where)) if height.is_valid() else where.y
			# no arrows painted on stair steps: from the iso camera they stack on each other
			if height.is_valid() and absf(float(height.call(where + direction * .45)) - float(height.call(where - direction * .45))) > .12:
				remaining += .4
				continue
			# on stairs two arrows can land almost on top of each other: keep them apart
			if index > 0 and glyphs[index - 1].global_position.distance_to(Vector3(where.x, y + .06, where.z)) < SPACING * .8:
				remaining += .4
				continue
			item.global_position = Vector3(where.x, y + .06, where.z)
			item.rotation.y = atan2(-direction.x, -direction.z)
			item.show()
			if index == 0:
				forward_point = item.global_position
			index += 1
			remaining += SPACING
		if index >= glyphs.size():
			break
		if remaining > length:
			remaining -= length
		previous = end
	for i in range(index, glyphs.size()):
		glyphs[i].hide()
	# the floor trail is replaced by the single compass arrow below
	for item in glyphs:
		item.hide()
	aim_pointer(at, target_at, along, near_use, height)
	if not near_use:
		if index > 0:
			guidance = screen_arrow(camera, at, forward_point) + "  "
		elif visible_marker and distance > 1.2 and (not trail.is_empty() or distance < 3.1):
			guidance = screen_arrow(camera, at, target_at) + "  "
	caption.text = guidance + str(goal.label)
	header.show()
	for sign in signs:
		sign.label.visible = sign.key != goal.id and flat(sign.at - at).length_squared() <= 38.0

## Heading = a point ~1.8 m ahead along the planned path (so it bends round corners),
## or straight at the goal once it is close or the path is short.
func aim_pointer(at: Vector3, target_at: Vector3, along: Array[Vector3], near_use: bool, height: Callable) -> void:
	hero_at = at
	pointer_floor = float(height.call(at)) if height.is_valid() else at.y
	var to_goal := flat(target_at - at)
	if near_use or to_goal.length() < 1.3:
		pointer_wanted = false
		return
	var ahead := target_at
	var walked := 0.0
	var previous := at
	for turn in along:
		var step := flat(turn - previous).length()
		if walked + step >= 1.8:
			ahead = previous.lerp(turn, (1.8 - walked) / maxf(step, .001))
			break
		walked += step
		previous = turn
		ahead = turn
	var dir := flat(ahead - at)
	if dir.length() < .2:
		dir = to_goal
	pointer_goal_yaw = atan2(-dir.x, -dir.z)
	if pointer_fresh:
		pointer_yaw = pointer_goal_yaw
		pointer_fresh = false
	pointer_wanted = true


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

func ink(color: Color, on_top := false, order := 0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if on_top:
		# drawn over bodies and props so the compass is never hidden behind the hero
		mat.no_depth_test = true
		mat.render_priority = 10 + order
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

## A bold floor arrow (shaft + head, tip toward -Z) with a dark rim, like a painted road sign.
func arrow_mesh(on_top := false) -> ArrayMesh:
	var result := ArrayMesh.new()
	for layer in 3:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var color: Color = [OUTLINE, TRAIL_INK, TRAIL_GLOW][layer]
		tool.set_material(ink(color, on_top, layer))
		var grow: float = [.07, 0.0, -.0][layer]
		var y := float(layer) * .008
		var head_w := .34 + grow
		var shaft_w := .13 + grow * .8
		var tip := -.42 - grow * 1.3
		var neck := -.06 + grow * .2
		var tail := .36 + grow
		var tris: Array[Vector3] = []
		if layer < 2:
			tris = [
				Vector3(0, y, tip), Vector3(head_w, y, neck), Vector3(-head_w, y, neck),
				Vector3(-shaft_w, y, neck), Vector3(shaft_w, y, neck), Vector3(shaft_w, y, tail),
				Vector3(-shaft_w, y, neck), Vector3(shaft_w, y, tail), Vector3(-shaft_w, y, tail)]
		else:
			# a lighter highlight on the head so it reads as glowing paint
			tris = [Vector3(0, y, tip + .1), Vector3(.13, y, neck - .04), Vector3(-.13, y, neck - .04)]
		for v in tris:
			tool.add_vertex(v)
		tool.commit(result)
	return result


## Arrows light up one after another toward the goal, so the trail reads as motion.
func _process(delta: float) -> void:
	pulse_clock += delta
	if is_instance_valid(pointer):
		pointer.visible = pointer_wanted
		if pointer_wanted:
			# frame-rate independent ease: always the short way round, no snapping
			pointer_yaw = lerp_angle(pointer_yaw, pointer_goal_yaw, 1.0 - exp(-TURN_RATE * delta))
			var facing := Vector3(-sin(pointer_yaw), 0, -cos(pointer_yaw))
			var breathe := sin(pulse_clock * 3.6) * .07
			if is_instance_valid(hero):
				hero_at = hero.global_position
			# an egg-shaped orbit: farther out when pointing away from the camera so the
			# floor arrow clears the hero's head, closer when pointing toward the camera
			var reach := ORBIT - .4 * facing.z + 1.5 * pow(maxf(0.0, -facing.z), 2.0)
			pointer.global_position = Vector3(hero_at.x, pointer_floor + .07, hero_at.z) + facing * (reach + breathe)
			pointer.rotation = Vector3(0, pointer_yaw, 0)
	for i in glyphs.size():
		var item := glyphs[i]
		if not item.visible:
			continue
		var wave := maxf(0.0, sin(pulse_clock * 4.2 - i * 1.1))
		var size := 1.0 + wave * .22
		item.scale = Vector3(size, 1, size)
