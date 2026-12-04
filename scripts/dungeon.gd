extends RefCounted
## Deterministic dungeon generator: same seed -> same map on every peer.

const MW := 44
const MH := 34
const TS := 2.0

var grid := PackedByteArray()
var rooms: Array = []        # each: [x, z, w, h] in tiles
var rng := RandomNumberGenerator.new()

func generate(seed_: int) -> void:
	rng.seed = seed_
	grid.resize(MW * MH)
	grid.fill(0)
	var rs: Array = []
	for _t in 600:
		if rs.size() >= 10: break
		var w := rng.randi_range(6, 11)
		var h := rng.randi_range(5, 9)
		var x := rng.randi_range(2, MW - w - 3)
		var z := rng.randi_range(2, MH - h - 3)
		var ok := true
		for o in rs:
			if x < o[0] + o[2] + 2 and x + w + 2 > o[0] and z < o[1] + o[3] + 2 and z + h + 2 > o[1]:
				ok = false
				break
		if ok: rs.append([x, z, w, h])
	# chain rooms by nearest neighbour so the path snakes through the level
	var order: Array = [rs.pop_front()]
	while rs.size() > 0:
		var l := ctr(order[-1])
		var bi := 0
		var bd := 1 << 30
		for i in rs.size():
			var c := ctr(rs[i])
			var d: int = absi(c.x - l.x) + absi(c.y - l.y)
			if d < bd:
				bd = d
				bi = i
		order.append(rs.pop_at(bi))
	rooms = order
	for r in rooms: carve(r[0], r[1], r[2], r[3])
	for i in range(1, rooms.size()): link(rooms[i - 1], rooms[i])
	for _k in 2: link(rooms[rng.randi() % rooms.size()], rooms[rng.randi() % rooms.size()])

func ctr(r: Array) -> Vector2i:
	return Vector2i(r[0] + r[2] / 2, r[1] + r[3] / 2)

func carve(x: int, z: int, w: int, h: int) -> void:
	for j in range(z, z + h):
		for i in range(x, x + w):
			if i > 0 and j > 0 and i < MW - 1 and j < MH - 1:
				grid[j * MW + i] = 1

func link(a: Array, b: Array) -> void:
	var ca := ctr(a)
	var cb := ctr(b)
	if rng.randf() < 0.5:
		carve(mini(ca.x, cb.x), ca.y, absi(ca.x - cb.x) + 2, 2)
		carve(cb.x, mini(ca.y, cb.y), 2, absi(ca.y - cb.y) + 2)
	else:
		carve(ca.x, mini(ca.y, cb.y), 2, absi(ca.y - cb.y) + 2)
		carve(mini(ca.x, cb.x), cb.y, absi(ca.x - cb.x) + 2, 2)

func is_floor(tx: int, tz: int) -> bool:
	return tx >= 0 and tz >= 0 and tx < MW and tz < MH and grid[tz * MW + tx] == 1

func wall(tx: int, tz: int) -> bool:
	return not is_floor(tx, tz)

func tile_of(v: float) -> int:
	return int(floor(v / TS))

func hits_wall(x: float, z: float, r: float) -> bool:
	for tz in range(tile_of(z - r), tile_of(z + r) + 1):
		for tx in range(tile_of(x - r), tile_of(x + r) + 1):
			if wall(tx, tz): return true
	return false

func los(x0: float, z0: float, x1: float, z1: float) -> bool:
	var d := Vector2(x1 - x0, z1 - z0).length()
	var n := maxi(1, int(d / 0.8))
	for i in range(1, n):
		var t := float(i) / n
		if wall(tile_of(x0 + (x1 - x0) * t), tile_of(z0 + (z1 - z0) * t)): return false
	return true

func tile_center(tx: int, tz: int) -> Vector2:
	return Vector2(tx * TS + TS / 2, tz * TS + TS / 2)

func room_center(r: Array) -> Vector2:
	var c := ctr(r)
	return tile_center(c.x, c.y)

func rand_in_room(r: Array, g: RandomNumberGenerator) -> Vector2:
	return tile_center(g.randi_range(r[0] + 1, r[0] + r[2] - 2), g.randi_range(r[1] + 1, r[1] + r[3] - 2))
