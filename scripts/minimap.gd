extends Control
## Explored-area minimap drawn in the HUD.

var world
const S := 3.4
var _t := 0.0

func _process(d: float) -> void:
	_t -= d
	if visible and _t <= 0:
		_t = .1
		queue_redraw()

func _draw() -> void:
	if world == null or not world.running or world.me == null or world.seen.is_empty(): return
	var dg = world.dg
	var mw: int = dg.MW
	var mh: int = dg.MH
	var ts: float = world.TS
	draw_rect(Rect2(Vector2.ZERO, size), Color(.01, .03, .08, .78))
	draw_rect(Rect2(Vector2.ZERO, size), Color(.25, .66, 1, .8), false, 1.5)
	var off := (size - Vector2(mw, mh) * S) / 2
	var fc: Color = Color(.3, .45, .7, .85)
	for z in mh:
		for x in mw:
			if world.seen[z * mw + x] == 1 and dg.is_floor(x, z):
				draw_rect(Rect2(off + Vector2(x, z) * S, Vector2(S, S)), fc)
	for en in world.enemies.values():
		var tx := int(en.x / ts)
		var tz := int(en.z / ts)
		if tx >= 0 and tz >= 0 and tx < mw and tz < mh and world.seen[tz * mw + tx] == 1:
			draw_circle(off + Vector2(en.x, en.z) / ts * S, 4.5 if en.boss else 2.0, Color(1, .3, .35))
	if world.shrine and not world.shrine_used:
		var sp: Vector2 = off + Vector2(world.shrine.x, world.shrine.z) / ts * S
		draw_rect(Rect2(sp - Vector2(3, 3), Vector2(6, 6)), Color(1, .85, .3))
	if world.portal:
		var pp: Vector2 = off + Vector2(world.portal.x, world.portal.z) / ts * S
		draw_circle(pp, 5.0 + sin(world.t * 6) * 1.5, Color(.4, .9, 1))
	for h in world.heroes.values():
		draw_circle(off + Vector2(h.x, h.z) / ts * S, 3.5, Color.WHITE if h == world.me else Color(.4, .85, 1))
