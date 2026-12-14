class_name LevelArt
extends Node2D
## Floor of the room, drawn in world coordinates inside the camera layer.
## Materials come from the level's theme; contact shadows along every wall
## ground the room, and painted lines and rugs add the accent.

var grid: Array = []
var th: Dictionary = {}
var tb: Tris


func setup(g: Array, theme: Dictionary) -> void:
	grid = g
	th = theme
	queue_redraw()


func _solid(c: int, r: int) -> bool:
	if c < 0 or r < 0 or c >= Game.COLS or r >= Game.ROWS:
		return true
	return grid[r][c] == 1 or grid[r][c] == 3


func _hash(c: int, r: int, k := 0) -> int:
	return absi((c * 73856093) ^ (r * 19349663) ^ (k * 83492791))


## The floor is cut into 4x4-tile chunks, each its own canvas item. A light
## is then only shaded on the chunks it actually reaches instead of on every
## pixel of one room-sized item. Rugs and wall shadows go on a last layer.
const CHUNK := 4
var chunk_ids: Array = []      # RIDs of chunk canvas items, plus the detail layer last
var chunk_tb: Array = []


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for rid in chunk_ids:
			RenderingServer.free_rid(rid)


func _draw() -> void:
	var ncx := ceili(Game.COLS / float(CHUNK))
	var ncy := ceili(Game.ROWS / float(CHUNK))
	while chunk_ids.size() < ncx * ncy + 1:
		var rid := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(rid, get_canvas_item())
		chunk_ids.append(rid)
	chunk_tb = []
	for i in chunk_ids.size():
		chunk_tb.append(Tris.new())
	_paint()
	for i in chunk_ids.size():
		RenderingServer.canvas_item_clear(chunk_ids[i])
		var t: Tris = chunk_tb[i]
		if not t.idx.is_empty():
			RenderingServer.canvas_item_add_triangle_array(chunk_ids[i], t.idx, t.pts, t.cols)
	chunk_tb = []


func _paint() -> void:
	if grid.is_empty():
		return
	var T := Game.T
	var f1 := Color(th["f1"])
	var f2 := Color(th["f2"])
	var mat: String = th["floor"]
	for r in Game.ROWS:
		for c in Game.COLS:
			if grid[r][c] == 1:
				continue
			var o := Vector2(c * T, r * T)
			tb = chunk_tb[(r / CHUNK) * ceili(Game.COLS / float(CHUNK)) + c / CHUNK]
			match mat:
				"wood":
					_wood(o, c, r, f1, f2)
				"tile":
					tb.draw_rect(Rect2(o, Vector2(T, T)), f1 if ((c / 2) + (r / 2)) % 2 == 0 else f2)
					tb.draw_rect(Rect2(o, Vector2(T, T)), Color(0, 0, 0, 0.25), false, 1.0)
				"carpet":
					tb.draw_rect(Rect2(o, Vector2(T, T)), f1)
					var cc := o + Vector2(T, T) * 0.5
					tb.draw_polyline(PackedVector2Array([cc + Vector2(0, -8), cc + Vector2(8, 0), cc + Vector2(0, 8), cc + Vector2(-8, 0), cc + Vector2(0, -8)]), f2, 1.0)
				"marble":
					tb.draw_rect(Rect2(o, Vector2(T, T)), f1 if ((c / 2) + (r / 2)) % 2 == 0 else f2)
					if _hash(c, r) % 3 == 0:
						var a := o + Vector2(_hash(c, r, 1) % T, 0)
						var b := o + Vector2(_hash(c, r, 2) % T, T)
						tb.draw_line(a, a.lerp(b, 0.5) + Vector2(5, 0), Color(1, 1, 1, 0.07), 1.0, true)
						tb.draw_line(a.lerp(b, 0.5) + Vector2(5, 0), b, Color(1, 1, 1, 0.07), 1.0, true)
					if c % 2 == 0:
						tb.draw_line(o, o + Vector2(0, T), Color(0, 0, 0, 0.2), 1.0)
					if r % 2 == 0:
						tb.draw_line(o, o + Vector2(T, 0), Color(0, 0, 0, 0.2), 1.0)
				_:
					_concrete(o, c, r, f1, f2)
	tb = chunk_tb[chunk_tb.size() - 1]
	# rugs in the middle of big open areas
	if th["rug"] != "":
		_rugs(Color(th["rug"]))
	# contact shadow along walls: the cheapest way to make a room feel solid
	for r in Game.ROWS:
		for c in Game.COLS:
			if _solid(c, r) or grid[r][c] == 2:
				continue
			var o := Vector2(c * T, r * T)
			if _solid(c, r - 1):
				_shade(Rect2(o, Vector2(T, 10)), Vector2.DOWN)
			if _solid(c - 1, r):
				_shade(Rect2(o, Vector2(8, T)), Vector2.RIGHT)
			if _solid(c + 1, r):
				_shade(Rect2(o + Vector2(T - 8, 0), Vector2(8, T)), Vector2.LEFT)
			if _solid(c, r + 1):
				_shade(Rect2(o + Vector2(0, T - 6), Vector2(T, 6)), Vector2.UP)


func _shade(rc: Rect2, inward: Vector2) -> void:
	var steps := 4
	for i in steps:
		var k := float(i) / steps
		var sub: Rect2
		if inward == Vector2.DOWN:
			sub = Rect2(rc.position + Vector2(0, rc.size.y * k), Vector2(rc.size.x, rc.size.y / steps))
		elif inward == Vector2.UP:
			sub = Rect2(rc.position + Vector2(0, rc.size.y * (1.0 - k - 1.0 / steps)), Vector2(rc.size.x, rc.size.y / steps))
		elif inward == Vector2.RIGHT:
			sub = Rect2(rc.position + Vector2(rc.size.x * k, 0), Vector2(rc.size.x / steps, rc.size.y))
		else:
			sub = Rect2(rc.position + Vector2(rc.size.x * (1.0 - k - 1.0 / steps), 0), Vector2(rc.size.x / steps, rc.size.y))
		tb.draw_rect(sub, Color(0, 0, 0, 0.32 * (1.0 - k)))


func _concrete(o: Vector2, c: int, r: int, f1: Color, f2: Color) -> void:
	var T := Game.T
	var h := _hash(c, r)
	tb.draw_rect(Rect2(o, Vector2(T, T)), f1.lerp(f2, float(h % 7) / 7.0))
	# slab joints every three tiles
	if c % 3 == 0:
		tb.draw_line(o, o + Vector2(0, T), Color(0, 0, 0, 0.3), 1.0)
	if r % 3 == 0:
		tb.draw_line(o, o + Vector2(T, 0), Color(0, 0, 0, 0.3), 1.0)
	if h % 9 == 0:
		Art.ellipse(tb, o + Vector2(h % 20 + 6, (h / 7) % 20 + 6), 9.0, 6.0, Color(0, 0, 0, 0.16))
	if h % 13 == 0:
		var a := o + Vector2(4, (h / 3) % 24 + 4)
		tb.draw_polyline(PackedVector2Array([a, a + Vector2(9, 3), a + Vector2(15, -2), a + Vector2(24, 4)]), Color(0, 0, 0, 0.35), 1.0, true)
	# painted safety stripe one step off the walls: the accent on the floor
	var acc := Color(th["accent"], 0.55)
	if _solid(c, r - 1) and not _solid(c, r):
		tb.draw_line(o + Vector2(0, 5), o + Vector2(T, 5), acc, 2.0)
	if _solid(c - 1, r) and not _solid(c, r):
		tb.draw_line(o + Vector2(5, 0), o + Vector2(5, T), acc, 2.0)


func _wood(o: Vector2, c: int, r: int, f1: Color, f2: Color) -> void:
	var T := Game.T
	for k in 4:
		var y := o.y + k * 8.0
		var seg := _hash(c / 2, r * 4 + k)
		var tone := f1.lerp(f2, float(seg % 5) / 5.0).lightened(0.02 * float(seg % 3))
		tb.draw_rect(Rect2(Vector2(o.x, y), Vector2(T, 8)), tone)
		tb.draw_line(Vector2(o.x, y), Vector2(o.x + T, y), Color(0, 0, 0, 0.35), 1.0)
		if (c + k * 3 + r) % 4 == 0:
			tb.draw_line(Vector2(o.x + 8 * (k % 3), y), Vector2(o.x + 8 * (k % 3), y + 8), Color(0, 0, 0, 0.35), 1.0)
		tb.draw_line(Vector2(o.x + 2, y + 4), Vector2(o.x + T - 3, y + 4 + (seg % 3) - 1), Color(1, 1, 1, 0.03), 1.0)


func _rugs(col: Color) -> void:
	var T := Game.T
	var placed := 0
	for r in range(2, Game.ROWS - 4, 4):
		for c in range(2, Game.COLS - 5, 6):
			if placed >= 3:
				return
			if _hash(c, r, 9) % 3 != 0:
				continue
			var ok := true
			for rr in range(r, r + 3):
				for cc in range(c, c + 4):
					if grid[rr][cc] != 0:
						ok = false
			if not ok:
				continue
			var rc := Rect2(c * T + 6, r * T + 6, 4 * T - 12, 3 * T - 12)
			tb.draw_rect(rc, col)
			tb.draw_rect(rc.grow(-4), Color(th["accent"], 0.18), false, 1.5)
			for k in int(rc.size.x / 4.0):
				var x := rc.position.x + 2.0 + k * 4.0
				tb.draw_line(Vector2(x, rc.position.y), Vector2(x, rc.position.y - 3), Color(col.lightened(0.25), 0.6), 1.0)
				tb.draw_line(Vector2(x, rc.end.y), Vector2(x, rc.end.y + 3), Color(col.lightened(0.25), 0.6), 1.0)
			tb.draw_rect(rc.grow(-9), Color(0, 0, 0, 0.25), false, 1.0)
			placed += 1
