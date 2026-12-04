extends Control

const Arenas = preload("res://scripts/chapter_arenas.gd")
var route: RefCounted
var large := false
var ink := Color("#59442f")
var paper := Color("#cbb389")
var outlines: Array[Rect2] = []
var arena_start := 0
var bounds := Rect2()
var factor := 1.0
var origin := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cave: bool = route.style_name == "cave"
	var footprints: Array = route.ROOMS if cave else route.rooms
	for rect: Rect2 in footprints:
		outlines.append(rect)
	if route.style_name == "lake":
		outlines.append(route._rect(route.data.bridge))
	outlines.append(Rect2(-1,7,2,4))
	arena_start = outlines.size()
	for rect: Rect2i in Arenas.ROOMS[route.style_name]:
		outlines.append(Rect2(rect))
	outlines.append(Rect2(-1,-10,2,8))
	if cave:
		outlines.append(Rect2(-5,-15,10,6))
	bounds = outlines[0]
	for rect in outlines:
		bounds = bounds.merge(rect)
	_layout()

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
		offset_left = -260
		offset_right = 260
		offset_top = -294
		offset_bottom = 294
	else:
		set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		offset_left = -185
		offset_right = -20
		offset_top = 90
		offset_bottom = 292

func project(p: Vector2) -> Vector2:
	return origin + (p-bounds.position)*factor

func _draw() -> void:
	if outlines.is_empty():
		return
	var margin := 25.0 if large else 8.0
	factor = minf((size.x-2*margin)/bounds.size.x,(size.y-65)/bounds.size.y)
	origin = Vector2((size.x-bounds.size.x*factor)*.5,(size.y-bounds.size.y*factor)*.5+3)
	draw_rect(Rect2(Vector2.ZERO,size),paper)
	draw_rect(Rect2(Vector2(4,4),size-Vector2(8,8)),ink,false,2)
	if large:
		for i in 380:
			var px := posmod(i*197+17, int(size.x)-16)+8
			var py := posmod(i*73+i*i*13, int(size.y)-16)+8
			draw_line(Vector2(px,py),Vector2(px+i%6+1,py+1),Color("#63472919"))
		draw_rect(Rect2(Vector2(9,9),size-Vector2(18,18)),Color("#836748"),false,1)
		var compass := Vector2(45,76)
		draw_circle(compass,13,ink,false,1.2,true)
		draw_colored_polygon(PackedVector2Array([compass+Vector2(0,-21),compass+Vector2(5,3),compass+Vector2(-5,3)]),ink)
		draw_line(compass+Vector2(0,5),compass+Vector2(0,20),ink,1.5)
		draw_line(compass+Vector2(-19,0),compass+Vector2(19,0),ink,1)
	var title_key: String = {"cave":"dark_cave_title","mine":"zhelayak_title","lake":"koltausar_title","shadow":"sakkulak_title","prison":"tolagay_title","surface":"duley_title"}[route.style_name]
	draw_string(ThemeDB.fallback_font,Vector2(12,27 if large else 22),Game.T(title_key) if large else Game.T("fork_map")+" · Tab",HORIZONTAL_ALIGNMENT_CENTER,size.x-24,21 if large else 12,ink)
	for i in outlines.size():
		var box := Rect2(project(outlines[i].position),outlines[i].size*factor)
		draw_rect(box.grow(1.4 if large else .7),ink)
	for i in outlines.size():
		var box := Rect2(project(outlines[i].position),outlines[i].size*factor)
		draw_rect(box, Color("#ba8765") if i>=arena_start else Color("#eadaba"))
	if large:
		for x in range(ceili(bounds.position.x),ceili(bounds.end.x),2):
			draw_line(project(Vector2(x,bounds.position.y)),project(Vector2(x,bounds.end.y)),Color("#71563120"))
		for y in range(ceili(bounds.position.y),ceili(bounds.end.y),2):
			draw_line(project(Vector2(bounds.position.x,y)),project(Vector2(bounds.end.x,y)),Color("#71563120"))
	var marks: Array = []
	if route.style_name == "cave":
		marks = [route.WEST_SEAL,route.EAST_SEAL]
	else:
		for p in route.data.controls:
			marks.append(route._point(p))
	for mark: Vector3 in marks:
		draw_circle(project(Vector2(mark.x,mark.z)),3.7 if large else 2.4,Color("#984020"))
	if large:
		var trail := Vector2(0,50)
		draw_arc(project(trail),6,0,TAU,18,ink,1.5,true)
		var gate := project(Vector2(0,-3))
		draw_line(gate+Vector2(-4,-4),gate+Vector2(4,4),ink,2)
		draw_line(gate+Vector2(4,-4),gate+Vector2(-4,4),ink,2)
	var pos: Vector3 = route.host.hero.position
	var at := project(Vector2(pos.x,pos.z))
	draw_circle(at,5.0 if large else 3.6,ink)
	draw_circle(at,3.5 if large else 2.4,Color("#4fedbb"))
	if large:
		draw_string(ThemeDB.fallback_font,Vector2(16,size.y-13),Game.T("atlas_legend"),HORIZONTAL_ALIGNMENT_CENTER,size.x-32,14,ink)
