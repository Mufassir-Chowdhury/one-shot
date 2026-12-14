class_name WallTile
extends Node2D
## One solid block in the y-sorted layer: a wall, a closed door or a piece
## of furniture. Draws its south face in the theme's material, a dark cap,
## a crisp edge highlight, and owns a light occluder so lamps cast shadows.

var game: Game
var c := 0
var r := 0
var h := 22.0
var th: Dictionary = {}
var open_n := false
var open_e := false
var open_s := false
var open_w := false
var lights := false
var door := false      # a closed door: kick it in
var lock := ""         # "steel" shutter or "key" door: doesn't give to a plain kick
var horiz := true      # door lies along x (blocks a north-south passage)
var prop := ""         # furniture: crate, barrel, booth, table, desk, plant, couch
var tb: Tris               # batches the whole tile into one draw call
var stains: Array = []  # [x along the face 0..1, size]: someone was put into this wall


func _ready() -> void:
	if prop == "plant" or prop == "table":
		return            # small props don't throw shadows
	var occ := LightOccluder2D.new()
	var poly := OccluderPolygon2D.new()
	var corners := _corners()
	var U := Vector2(0, -h)
	poly.polygon = PackedVector2Array([corners[0] + U, corners[1] + U, corners[2] + U, corners[3] + U])
	poly.cull_mode = OccluderPolygon2D.CULL_DISABLED
	occ.occluder = poly
	add_child(occ)


func _corners() -> Array:
	var T := Game.T
	var o := position
	return [game.iso(Vector2(c * T, r * T)) - o, game.iso(Vector2((c + 1) * T, r * T)) - o,
		game.iso(Vector2((c + 1) * T, (r + 1) * T)) - o, game.iso(Vector2(c * T, (r + 1) * T)) - o]


func _draw() -> void:
	tb = Tris.new()
	_paint()
	tb.commit(self)


func _paint() -> void:
	var k := _corners()
	var A: Vector2 = k[0]
	var B: Vector2 = k[1]
	var C: Vector2 = k[2]
	var D: Vector2 = k[3]
	var U := Vector2(0, -h)
	if door:
		_draw_door(A, B, C, D, U)
		return
	if prop != "":
		_draw_prop(A, B, C, D)
		return
	var face := Color(th["face"])
	var top := Color(th["top"])
	var edge := Color(th["edge"])
	if open_s:
		tb.draw_colored_polygon(PackedVector2Array([D, C, C + U, D + U]), face)
		_material(D, C, U, face)
		# baseboard and a soft lip of light along the top of the face
		tb.draw_line(D + Vector2(0, -1.5), C + Vector2(0, -1.5), Color(0, 0, 0, 0.55), 3.0)
		tb.draw_line(D + U + Vector2(0, 1), C + U + Vector2(0, 1), Color(edge, 0.35), 1.0)
		if lights:
			_sconce(D.lerp(C, 0.5) + U * 0.55)
		for st in stains:
			_stain(D.lerp(C, st[0]) + U * 0.45, st[1])
	tb.draw_colored_polygon(PackedVector2Array([A + U, B + U, C + U, D + U]), top)
	if open_n:
		tb.draw_line(A + U, B + U, Color(edge, 0.7), 1.0)
	if open_e:
		tb.draw_line(B + U, C + U, Color(edge, 0.5), 1.0)
	if open_s:
		tb.draw_line(C + U, D + U, edge, 1.2)
	if open_w:
		tb.draw_line(D + U, A + U, Color(edge, 0.5), 1.0)


## Blood on the wall face: an impact blot with runs dripping to the floor.
func _stain(p: Vector2, sz: float) -> void:
	var col := Color("#6a0a1c")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.x * 13.0 + sz * 7.0)
	tb.draw_circle(p, sz, Color(col, 0.9))
	for i in 7:
		tb.draw_circle(p + Vector2(rng.randf_range(-sz, sz) * 1.4, rng.randf_range(-sz, sz) * 0.8), rng.randf_range(1.0, sz * 0.5), Color(col, 0.85))
	for i in 4:
		var x := p.x + rng.randf_range(-sz, sz)
		tb.draw_line(Vector2(x, p.y), Vector2(x, p.y + rng.randf_range(4.0, h * 0.5)), Color(col, 0.8), rng.randf_range(1.0, 2.0))


## Wall face material, drawn into the quad D-C-(C+U)-(D+U).
func _material(D: Vector2, C: Vector2, U: Vector2, face: Color) -> void:
	var w := C.x - D.x
	match th["wall"]:
		"brick":
			var rows := int(-U.y / 4.0)
			for i in rows:
				var y := D.y - i * 4.0
				tb.draw_line(Vector2(D.x, y), Vector2(C.x, y), Color(0, 0, 0, 0.28), 1.0)
				var off := 0.0 if i % 2 == 0 else 5.0
				var x := D.x + off
				while x < C.x:
					tb.draw_line(Vector2(x, y), Vector2(x, y - 4.0), Color(0, 0, 0, 0.22), 1.0)
					x += 10.0
				if (c * 3 + i) % 5 == 0:
					tb.draw_rect(Rect2(D.x + fmod(c * 7.0 + i * 3.0, w - 8.0), y - 3.5, 8, 3), Color(1, 1, 1, 0.05))
		"panel":
			var n := 3
			for i in n + 1:
				var x := D.x + w * i / n
				tb.draw_line(Vector2(x, D.y), Vector2(x, D.y + U.y), Color(0, 0, 0, 0.35), 1.0)
			tb.draw_line(D + U * 0.4, C + U * 0.4, Color(th["edge"], 0.25), 1.0)
		_:
			# plaster: a dado rail and faint panel seams
			tb.draw_rect(Rect2(D + U * 0.35, Vector2(w, -U.y * 0.35)), Color(0, 0, 0, 0.12))
			tb.draw_line(D + U * 0.35, C + U * 0.35, Color(1, 1, 1, 0.12), 1.0)
			if c % 2 == 0:
				tb.draw_line(D, D + U, Color(0, 0, 0, 0.15), 1.0)


func _sconce(p: Vector2) -> void:
	var lc := Color(th["light"][0])
	tb.draw_circle(p, 9.0, Color(lc, 0.10))
	tb.draw_circle(p, 5.0, Color(lc, 0.22))
	tb.draw_rect(Rect2(p - Vector2(3, 2), Vector2(6, 4)), lc.lightened(0.3))


## A heavy door: a slab across the middle of the tile in the theme's wood or
## steel, with the accent as a painted stripe and a brass handle.
func _draw_door(A: Vector2, B: Vector2, C: Vector2, D: Vector2, U: Vector2) -> void:
	var slab := Color(th["face"]).darkened(0.25)
	var acc := Color(th["accent"])
	if lock == "steel":
		slab = Color("#4f555c")
		acc = Color("#ffb000")
	elif lock == "key":
		slab = Color("#23262e")
		acc = Color("#ffd23d")
	var inset := 0.46
	var p0: Vector2
	var p1: Vector2
	var q0: Vector2
	var q1: Vector2
	if horiz:
		p0 = A.lerp(D, 0.5 - inset * 0.5)
		p1 = B.lerp(C, 0.5 - inset * 0.5)
		q0 = A.lerp(D, 0.5 + inset * 0.5)
		q1 = B.lerp(C, 0.5 + inset * 0.5)
		tb.draw_colored_polygon(PackedVector2Array([q0, q1, q1 + U, q0 + U]), slab)
		tb.draw_line(q0 + U * 0.5, q1 + U * 0.5, Color(acc, 0.8), 2.0)
		tb.draw_circle(q0.lerp(q1, 0.82) + U * 0.45, 1.6, Color("#d8b25a"))
		tb.draw_line(q0, q1, Color(0, 0, 0, 0.5), 2.0)
	else:
		p0 = A.lerp(B, 0.5 - inset * 0.5)
		p1 = D.lerp(C, 0.5 - inset * 0.5)
		q0 = A.lerp(B, 0.5 + inset * 0.5)
		q1 = D.lerp(C, 0.5 + inset * 0.5)
	tb.draw_colored_polygon(PackedVector2Array([p0 + U, p1 + U, q1 + U, q0 + U]), slab.lightened(0.15))
	tb.draw_polyline(PackedVector2Array([p0 + U, p1 + U, q1 + U, q0 + U, p0 + U]), Color(th["edge"], 0.8), 1.0)
	if not horiz:
		tb.draw_line((p0 + q0) * 0.5 + U, (p1 + q1) * 0.5 + U, Color(acc, 0.8), 2.0)
	if lock == "steel":
		# hazard chevrons across the top of the shutter
		for i in 5:
			var k := (i + 0.5) / 5.0
			var a := p0.lerp(p1, k) + U
			var b := q0.lerp(q1, k) + U
			tb.draw_line(a, b, Color("#111111", 0.8) if i % 2 == 0 else Color(acc, 0.9), 3.0)
	elif lock == "key":
		var mid := (p0 + p1 + q0 + q1) * 0.25 + U
		tb.draw_rect(Rect2(mid - Vector2(4, 3), Vector2(8, 6)), Color("#0c0c10"))
		tb.draw_circle(mid, 1.8, acc)


## Furniture: lower than walls, blocks movement and shots like cover.
func _draw_prop(A: Vector2, B: Vector2, C: Vector2, D: Vector2) -> void:
	var U := Vector2(0, -h)
	var cen := (A + C) * 0.5
	var acc := Color(th["accent"])
	match prop:
		"crate":
			var i := 2.0
			var a := A + Vector2(i, i * 0.8)
			var b := B + Vector2(-i, i * 0.8)
			var cc := C + Vector2(-i, -i * 0.8)
			var d := D + Vector2(i, -i * 0.8)
			tb.draw_colored_polygon(PackedVector2Array([d, cc, cc + U, d + U]), Color("#6b4a2c"))
			for s in 3:
				var y := d.y + U.y * (s + 0.5) / 3.0
				tb.draw_line(Vector2(d.x, y), Vector2(cc.x, y), Color(0, 0, 0, 0.3), 1.0)
			tb.draw_line(d, cc + U, Color(0, 0, 0, 0.3), 1.5)
			tb.draw_colored_polygon(PackedVector2Array([a + U, b + U, cc + U, d + U]), Color("#8a6640"))
			tb.draw_polyline(PackedVector2Array([a + U, b + U, cc + U, d + U, a + U]), Color(0, 0, 0, 0.45), 1.0)
			tb.draw_line((a + d) * 0.5 + U, (b + cc) * 0.5 + U, Color(0, 0, 0, 0.25), 1.0)
			if (c + r) % 3 == 0:
				tb.draw_rect(Rect2(d.x + 4, d.y + U.y * 0.7, 9, 4), Color(acc, 0.8))
		"barrel":
			var top := cen + U
			Art.ellipse(tb, cen + Vector2(0, 3), 11, 6, Color(0, 0, 0, 0.35))
			tb.draw_rect(Rect2(top.x - 10, top.y, 20, -U.y), Color("#7a2a1e") if (c + r) % 2 else Color("#2d4a5c"))
			tb.draw_line(Vector2(top.x - 10, top.y - U.y * 0.35), Vector2(top.x + 10, top.y - U.y * 0.35), Color(0, 0, 0, 0.35), 1.5)
			tb.draw_line(Vector2(top.x - 10, top.y - U.y * 0.7), Vector2(top.x + 10, top.y - U.y * 0.7), Color(0, 0, 0, 0.35), 1.5)
			Art.ellipse(tb, top, 10, 5, Color("#5a1e16") if (c + r) % 2 else Color("#1f3442"))
			tb.draw_arc(top, 7.0, 0, TAU, 16, Color(0, 0, 0, 0.3), 1.0)
		"desk", "booth", "couch":
			var col := Color("#4a3426") if prop == "desk" else (Color("#5c1a2c") if prop == "booth" else Color("#2a2a30"))
			tb.draw_colored_polygon(PackedVector2Array([D, C, C + U, D + U]), col.darkened(0.3))
			tb.draw_colored_polygon(PackedVector2Array([A + U, B + U, C + U, D + U]), col)
			tb.draw_line(D + U, C + U, Color(1, 1, 1, 0.15), 1.0)
			if prop == "desk" and (c + r) % 2 == 0:
				tb.draw_rect(Rect2(cen + U + Vector2(-7, -9), Vector2(14, 9)), Color("#111"))
				tb.draw_rect(Rect2(cen + U + Vector2(-6, -8), Vector2(12, 7)), Color("#7fd0ff", 0.55))
			elif prop != "desk":
				tb.draw_line(A + U + Vector2(0, 3), B + U + Vector2(0, 3), col.lightened(0.2), 3.0)
		"table":
			Art.ellipse(tb, cen + Vector2(0, 2), 12, 6, Color(0, 0, 0, 0.35))
			tb.draw_line(cen, cen + U, Color("#1a1a1a"), 2.0)
			Art.ellipse(tb, cen + U, 12, 7, Color("#3a2a22"))
			tb.draw_circle(cen + U + Vector2(3, -1), 2.0, Color(acc, 0.9))
		"plant":
			Art.ellipse(tb, cen + Vector2(0, 2), 9, 5, Color(0, 0, 0, 0.35))
			tb.draw_rect(Rect2(cen.x - 6, cen.y + U.y * 0.5, 12, -U.y * 0.5), Color("#3a3a3e"))
			for i in 7:
				var ang := -PI / 2.0 + (i - 3) * 0.45
				tb.draw_line(cen + U * 0.5, cen + U * 0.5 + Vector2.from_angle(ang) * Vector2(13, 16), Color("#2f5a34").lightened(0.05 * (i % 3)), 3.0, true)
