extends RefCounted

const Stone = preload("res://scripts/dungeon_space.gd")
const Models = preload("res://scripts/models.gd")
const ART := "res://art/environment/ertostik/common/"
# Connected footprints in metres. The first rects widen each boss hall (more room to fight). North galleries outside the main gate end in blind chambers.
const ROOMS := {
	"cave": [Rect2i(-11,-3,23,8), Rect2i(-8,-3,17,8), Rect2i(-7,4,8,3), Rect2i(-2,4,7,4), Rect2i(-12,-5,6,5), Rect2i(6,-5,7,6), Rect2i(-15,-2,4,6)],
	"mine": [Rect2i(-14,-3,29,6), Rect2i(-13,5,27,2), Rect2i(-11,-3,23,6), Rect2i(-3,2,6,6), Rect2i(-12,1,5,5), Rect2i(7,0,6,6), Rect2i(-10,5,21,2), Rect2i(-14,-7,5,6), Rect2i(9,-6,6,4)],
	"lake": [Rect2i(-13,2,26,4), Rect2i(-13,-3,26,2), Rect2i(-13,-3,3,9), Rect2i(10,-3,3,9), Rect2i(-3,-3,6,11), Rect2i(-10,2,20,4), Rect2i(-9,-3,3,6), Rect2i(6,-3,3,6), Rect2i(-10,-3,20,2), Rect2i(-14,-5,6,5), Rect2i(8,-6,5,6)],
	"shadow": [Rect2i(-13,-2,26,3), Rect2i(-13,4,26,2), Rect2i(-13,-2,3,8), Rect2i(10,-2,3,8), Rect2i(-4,-3,8,11), Rect2i(-10,-2,20,3), Rect2i(-9,0,4,6), Rect2i(5,0,4,6), Rect2i(-9,4,18,2), Rect2i(-12,-6,6,6), Rect2i(8,-7,5,6)],
	"prison": [Rect2i(-14,-3,28,3), Rect2i(-12,3,25,3), Rect2i(-14,-3,3,9), Rect2i(11,-3,3,9), Rect2i(-3,-3,6,11), Rect2i(-11,-3,22,3), Rect2i(-8,-2,3,8), Rect2i(5,0,4,7), Rect2i(-8,3,17,3), Rect2i(-14,-6,6,6), Rect2i(9,-6,5,6), Rect2i(8,4,5,3)],
	"surface": [Rect2i(-13,-3,26,4), Rect2i(-10,3,20,3), Rect2i(-13,-3,3,9), Rect2i(10,-3,3,9), Rect2i(-3,-3,6,11), Rect2i(-10,-3,20,4), Rect2i(-8,0,4,4), Rect2i(4,0,4,6), Rect2i(-6,3,14,3), Rect2i(-13,-6,6,5), Rect2i(8,-6,6,5), Rect2i(-2,6,4,2)]
}
# Bigger boss halls: one wide open core per hall (x -15..15, z -3..7) on top of the original shapes.
# It stops at z -3 so the cage gate (z -4) still seals the rescue chamber behind it.
# The final steppe arena keeps its chasm (line of sight matters there), so it only grows at the edges.
const HALL_GROWTH := {
	"mine": [Rect2i(-15,-3,30,10)],
	"lake": [Rect2i(-15,-3,30,10)],
	"shadow": [Rect2i(-15,-3,30,10)],
	"prison": [Rect2i(-15,-3,30,10)],
	"surface": [Rect2i(-15,-3,2,9), Rect2i(13,-3,2,9), Rect2i(-12,6,24,1)],
}


static func rooms(style: String) -> Array:
	return ROOMS[style] + HALL_GROWTH.get(style, [])


const THEME := {
	"cave": ["01_caves/serpent_totem", "01_caves/stalagmite_cluster", "#686654"],
	"mine": ["03_copper_mines/claw_obelisk", "03_copper_mines/copper_ore", "#8c5d45"],
	"lake": ["04_underground_lake/wave_totem", "04_underground_lake/water_basin", "#356576"],
	"shadow": ["05_shadow_realm/shadow_obelisk", "05_shadow_realm/echo_stone", "#58506e"],
	"prison": ["06_ancient_prison/bull_totem", "06_ancient_prison/broken_pillar", "#695646"],
	"surface": ["07_steppe_arena/steppe_menhir", "07_steppe_arena/fire_brazier", "#977247"]
}

static func floor_point(p: Vector2, style: String) -> bool:
	for r: Rect2i in rooms(style):
		if Rect2(r).has_point(p):
			return true
	return false

static func contains(at: Vector3, radius: float, style: String, grotto: bool) -> bool:
	for x in [-radius, radius]:
		for z in [-radius, radius]:
			var p := Vector2(at.x+x, at.z+z)
			if floor_point(p, style):
				continue
			if absf(p.x) < 1.08 and p.y >= -9.8 and p.y <= 10.0:
				continue
			if grotto and p.y < -9.36 and p.y > -14.8 and absf(p.x) < 5.35:
				continue
			return false
	return true

static func build(host: Node3D, style: String) -> void:
	var floor_cells := {}
	for r: Rect2i in rooms(style):
		for z in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				floor_cells[Vector2i(x,z)] = true
	for r: Rect2i in [Rect2i(-1,-10,2,7), Rect2i(-1,8,2,2)]:
		for z in range(r.position.y, r.end.y):
			for x in range(-1,1):
				floor_cells[Vector2i(x,z)] = true
	# Merge each horizontal strip. Every rendered edge follows the same footprint as movement.
	for z in range(-10,10):
		var x := -16
		while x < 16:
			if not floor_cells.has(Vector2i(x,z)):
				x += 1
				continue
			var start := x
			while floor_cells.has(Vector2i(x,z)):
				x += 1
			Stone.slabs(host.geometry, Vector3((start+x)*.5,-.018,z+.5), Vector2(x-start,1),style)
	var edge_blocks: Array[Transform3D] = []
	var coping: Array[Transform3D] = []
	for cell: Vector2i in floor_cells:
		for direction: Vector2i in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]:
			if floor_cells.has(cell+direction) or (cell.y == -10 and direction == Vector2i.UP) or (cell.y == 9 and direction == Vector2i.DOWN):
				continue
			var center := Vector3(cell.x+.5+direction.x*.65,0,cell.y+.5+direction.y*.65)
			var height := .46 if direction == Vector2i.DOWN else .80
			if style == "surface" or style == "lake":
				height *= .62
			var b := Basis(Vector3.UP, PI*.5 if direction.x else 0.0)
			edge_blocks.append(Transform3D(b.scaled_local(Vector3(.98,height+1.7,.34)),center+Vector3.UP*(height-1.7)*.5))
			coping.append(Transform3D(b.scaled_local(Vector3(.99,.13,.48)),center+Vector3.UP*(height+.055)))
	var stone := Color(THEME[style][2])
	_blocks(host.geometry,edge_blocks,stone.darkened(.36),style)
	_blocks(host.geometry,coping,stone.lightened(.15),style,true)
	# Outcrops below the walkable rim catch the light and show the drop.
	var natural := "res://art/environment/ertostik/tutorial/natural/"
	for cell: Vector2i in floor_cells:
		for dir: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			if floor_cells.has(cell+dir) or floor_cells.has(cell+dir*2) or cell.y < -7 or (cell.x*3+cell.y)%5:
				continue
			var scatter := posmod(cell.x*23+cell.y*7,11)*.1
			var pos := Vector3(cell.x+.5+dir.x*(2.0+scatter),-1.86,cell.y+.5+dir.y*(2.0+scatter))
			var rock: Node3D = host.load_model(host.geometry,natural+"rock_boulder.glb",pos)
			rock.rotation.y = .8*cell.x+.6*cell.y
			rock.scale = Vector3(1.7+scatter,1.45+scatter,2.1+scatter)
			if style in ["cave","shadow","lake"] and (cell.y+cell.x)%2==0:
				var quartz: Node3D = host.load_model(host.geometry,ART+"00_common/crystal_cluster.glb",pos+Vector3.UP*.82)
				quartz.scale *= .74
	var ruin: Array = ROOMS[style]
	for i in range(ruin.size()-2,ruin.size()):
		var room := Rect2(ruin[i])
		var center := room.get_center()
		var at := Vector3(center.x,0,center.y)
		host.load_model(host.geometry,ART+THEME[style][i%2]+".glb",at)
		var light := OmniLight3D.new()
		light.position = at + Vector3.UP*2.2
		light.light_color = Stone.PALETTES[style]
		light.light_energy = 2.4
		light.omni_range = 6
		host.geometry.add_child(light)
	match style:
		"cave":
			for p in [Vector3(-6,.02,3),Vector3(8,.02,-2),Vector3(-12,.02,0)]:
				host.load_model(host.geometry,ART+"01_caves/stalagmite_cluster.glb",p).scale *= .76
		"prison":
			for p in [Vector3(-8,.01,2),Vector3(8.8,.01,4),Vector3(-10,.01,-1.2)]:
				host.load_model(host.geometry,ART+"06_ancient_prison/broken_pillar.glb",p).scale *= .86
			host.load_model(host.geometry,ART+"06_ancient_prison/prison_seal.glb",Vector3(-2,0,-2.6)).scale *= .66
		"mine":
			for i in range(-5,6):
				host.load_model(host.geometry, ART+"03_copper_mines/mine_track_2m.glb",Vector3(i*2,.012,-1)).rotation.y = PI*.5
		"lake":
			for x in range(-7,8,2):
				for z in range(-1,6,2):
					host.load_model(host.geometry, ART+"04_underground_lake/water_tile_2m.glb",Vector3(x,-.40,z))
		"surface":
			for side in [-1,1]:
				host.load_model(host.geometry,ART+"00_common/column_balbal.glb",Vector3(side*7.8,0,-2.1))
				host.load_model(host.geometry,ART+"07_steppe_arena/fire_brazier.glb",Vector3(side*8.4,0,-2)).scale *= .76
			for x in [-12,12]:
				host.load_model(host.geometry,ART+"07_steppe_arena/mountain_ridge.glb",Vector3(x,-1.3,-9)).scale *= 2.4
		"shadow":
			for x in [-10,10]:
				var echo: Node3D = host.load_model(host.geometry,ART+"05_shadow_realm/echo_stone.glb",Vector3(x,1.2,-4))
				var lift := echo.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
				lift.tween_property(echo,"position:y",1.85,1.6)
				lift.tween_property(echo,"position:y",1.2,1.6)
	host.get_node("Lantern").omni_range = 8.0

# Low parapets frame galleries without hiding actors under the overhead camera.
static func patrol_step(host: Node3D, guard: RefCounted, home: Vector3, clock: float, delta: float) -> void:
	var target := home + Vector3.RIGHT * sin(clock*.66+home.z)*.85
	var offset: Vector3 = target-guard.body.position
	if offset.length() < .08:
		host.play(guard.player,"Idle")
		return
	host.face(guard.body,offset)
	host.move_body(guard.body,offset.limit_length(.85*delta),.3)
	host.play(guard.player,"Walk")

static func gallery_edges(host: Node3D, rooms: Array, style: String) -> void:
	var cells := {}
	for r: Rect2 in rooms:
		for x in range(floori(r.position.x), ceili(r.end.x)):
			for z in range(floori(r.position.y), ceili(r.end.y)):
				if r.has_point(Vector2(x+.5, z+.5)):
					cells[Vector2i(x,z)] = true
	var base: Array[Transform3D] = []
	var caps: Array[Transform3D] = []
	for cell: Vector2i in cells:
		for dir: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if cells.has(cell+dir) or (absf(cell.x+.5)<1.5 and cell.y==10 and dir==Vector2i.UP):
				continue
			var z := cell.y+.5+dir.y*.60
			var altitude := clampf((z-10)/6,0,1)*3.2+clampf((z-34)/6,0,1)*3.2
			var pos := Vector3(cell.x+.5+dir.x*.60,altitude,z)
			var rot := Basis(Vector3.UP, PI*.5 if dir.x else 0.0)
			var high := .28 if dir==Vector2i.DOWN else .55
			base.append(Transform3D(rot * Basis.from_scale(Vector3(.99,high+1.4,.25)),pos+Vector3.UP*(high-1.4)*.5))
			caps.append(Transform3D(rot * Basis.from_scale(Vector3(.98,.12,.34)),pos+Vector3.UP*(high+.04)))
	var tint := Color(THEME[style][2])
	_blocks(host.geometry,base,tint.darkened(.34),style)
	_blocks(host.geometry,caps,tint.lightened(.13),style,true)

static func _blocks(parent: Node3D, transforms: Array[Transform3D], tint: Color, style := "", lighter := false) -> void:
	var mesh := BoxMesh.new()
	if style.is_empty():
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.roughness = .9
		mesh.material = material
	else:
		# Expeditions V4 chapter rock (visual only; see scripts/v4_look.gd).
		mesh.material = preload("res://scripts/v4_look.gd").wall_material(style, lighter)
	var pieces := MultiMesh.new()
	pieces.transform_format = MultiMesh.TRANSFORM_3D
	pieces.mesh = mesh
	pieces.instance_count = transforms.size()
	for i in transforms.size():
		pieces.set_instance_transform(i,transforms[i])
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = pieces
	parent.add_child(batch)
