class_name Overlay
extends Node2D
## Screen-space effects drawn above the depth-sorted room: laser sights,
## bullets in flight, dash afterimages, x-ray outline of the player behind
## walls, guard alert markers and floating score text.

const GUN_H := 19.0

var game: Game


func _ready() -> void:
	z_index = 20


func _process(_delta: float) -> void:
	queue_redraw()


func _label_at(p: Vector2, s: String, c: Color) -> void:
	draw_string_outline(Art.FONT, p - Vector2(30, 0), s, HORIZONTAL_ALIGNMENT_CENTER, 60, 12, 3, Color(0, 0, 0, 0.8))
	draw_string(Art.FONT, p - Vector2(30, 0), s, HORIZONTAL_ALIGNMENT_CENTER, 60, 12, c)


func _draw() -> void:
	_speed_lines()
	var g := game
	var t := Time.get_ticks_msec() / 1000.0

	# throwables in flight
	for it in g.items:
		if is_instance_valid(it) and it.flying:
			draw_set_transform(g.iso(it.position) - Vector2(0, it.z), 0.0, Vector2(1.5, 1.5))
			it.draw_item(self, it.spin)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# laser sights
	for e in g.enemies:
		if not is_instance_valid(e) or e.aim_t <= 0.0:
			continue
		var full := 0.8 if e.kind == "B" else 0.6
		var p: float = 1.0 - e.aim_t / full
		var offs := [-0.4, -0.2, 0.0, 0.2, 0.4] if e.kind == "B" else [0.0]
		var from := g.iso(e.position) - Vector2(0, GUN_H * (1.6 if e.kind == "B" else 1.0))
		for o in offs:
			var to := g.iso(g.ray_end(e.position, e.a + o)) - Vector2(0, GUN_H)
			Art.glow_line(self, from, to, Color(1, 0.1, 0.25, 0.3 + p * 0.7), 0.8 + p * 2.0)

	# alarm runners: where they're headed and how close they are to pressing it
	if not g.alarm:
		for e in g.enemies:
			if not is_instance_valid(e) or e.kind != "a" or e.st != Enemy.St.CHASE or e.panel == Vector2.INF:
				continue
			var a0 := g.iso(e.position) - Vector2(0, 20)
			var a1 := g.iso(e.panel)
			var n := int(a0.distance_to(a1) / 12.0)
			for i in n:
				if i % 2 == 0:
					draw_line(a0.lerp(a1, float(i) / n), a0.lerp(a1, float(i + 1) / n), Color("#d8ff3a", 0.7), 2.0, true)
			if e.press_t > 0.0:
				var k: float = e.press_t / Enemy.PRESS_TIME
				draw_arc(a0 - Vector2(0, 32), 10.0, -PI / 2.0, -PI / 2.0 + TAU * k, 24, Color("#ff2442"), 3.0, true)
				_label_at(a0 - Vector2(0, 50), "ALARM", Color("#ff2442"))

	# brute charge lanes: the red runway he's about to take
	for e in g.enemies:
		if not is_instance_valid(e) or e.kind != "b" or e.windup <= 0.0:
			continue
		var k: float = 1.0 - e.windup / Enemy.CHARGE_WINDUP
		var u := Vector2.from_angle(e.a)
		var end := g.ray_end(e.position, e.a)
		end = e.position + u * minf(e.position.distance_to(end), Enemy.CHARGE_SPEED * Enemy.CHARGE_TIME)
		var side: Vector2 = u.orthogonal() * e.r
		var pts := PackedVector2Array([g.iso(e.position + side), g.iso(end + side), g.iso(end - side), g.iso(e.position - side)])
		draw_colored_polygon(pts, Color(1, 0.15, 0.1, 0.08 + 0.2 * k))
		Art.glow_line(self, g.iso(e.position + side), g.iso(end + side), Color(1, 0.3, 0.1, 0.3 + 0.5 * k), 1.0)
		Art.glow_line(self, g.iso(e.position - side), g.iso(end - side), Color(1, 0.3, 0.1, 0.3 + 0.5 * k), 1.0)

	# enemy rounds
	for b in g.ents.get_children():
		if b is EnemyBullet and is_instance_valid(b):
			var s := g.iso(b.position) - Vector2(0, GUN_H)
			var back := g.iso(b.position - b.vel * 0.035) - Vector2(0, GUN_H)
			Art.glow_line(self, back, s, Color("#ff2442"), 2.0)
			Art.glow_dot(self, s, 2.5, Color("#ff6a80"))

	# the bullet in flight
	var bl := g.bullet
	if bl and bl.flying:
		var prev: Vector2 = g.iso(bl.position) - Vector2(0, GUN_H)
		for i in range(bl.trail.size() - 1, -1, -1):
			var q: Vector2 = g.iso(bl.trail[i]) - Vector2(0, GUN_H)
			var al := float(i + 1) / bl.trail.size()
			Art.glow_line(self, q, prev, Color(Art.BULLET, al), 1.0 + al * 2.0)
			prev = q
		Art.glow_dot(self, g.iso(bl.position) - Vector2(0, GUN_H), 2.5, Color.WHITE)

	# beacon over the dropped bullet, visible through walls
	if bl and not bl.flying:
		var base := g.iso(bl.position)
		var pulse := 0.5 + 0.5 * sin(t * 7.0)
		Art.glow_line(self, base, base - Vector2(0, 26 + pulse * 6.0), Color(Art.BULLET, 0.35 + pulse * 0.4), 1.5)
		Art.glow_dot(self, base - Vector2(0, 30 + pulse * 6.0), 2.2, Art.BULLET)

	var pl := g.player
	if pl:
		# dash afterimages
		for gh in pl.ghosts:
			var al: float = gh["t"] * 3.0
			draw_set_transform(g.iso(gh["p"]), 0.0, Vector2.ONE)
			Art.figure(self, g.iso_dir(gh["a"]), 0.0, "p", {"alpha": al * 0.6, "body": Color(Art.CYAN, 0.5), "trim": Art.PINK, "ghost": true})
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if pl.alive and pl.melee_t >= 0.0 and pl.swing != "heavy":
			# the cut through the air: a tapered crescent, swept fast, with a hot
			# leading edge and a tail that thins and fades behind it
			var k := clampf(pl.melee_t / pl.swing_time(), 0.0, 1.0)
			var arc := pl.swing_arc()
			var reach := pl.swing_range() + 6.0
			var back := pl.swing == "back"
			var sgn := -1.0 if back else 1.0
			var a0 := pl.melee_a - arc * sgn
			var head := ease(minf(1.0, k * 1.7), 0.35)          # leading edge, 0..1 of the arc
			var tail := ease(clampf((k - 0.25) * 1.6, 0.0, 1.0), 0.6)
			if pl.swing == "spin":
				a0 = pl.melee_a
				arc = PI
			var fade := 1.0 - smoothstep(0.55, 1.0, k)
			var acc := Color(g.theme.get("accent", "#e8412c"))
			var n := 22
			var outer := PackedVector2Array()
			var inner := PackedVector2Array()
			var co := PackedColorArray()
			var cin := PackedColorArray()
			for i in n + 1:
				var q := lerpf(tail, head, float(i) / n)
				var ang := a0 + arc * 2.0 * q * sgn
				var w := 13.0 * sin(PI * float(i) / n * 0.5 + 0.05) * fade
				var u := Vector2.from_angle(ang)
				outer.append(g.iso(pl.position + u * reach) - Vector2(0, 17))
				inner.append(g.iso(pl.position + u * (reach - w)) - Vector2(0, 17 + w * 0.15))
				var lead := float(i) / n
				co.append(Color(1, 0.97, 0.92, (0.15 + 0.8 * lead * lead) * fade))
				cin.append(Color(acc, 0.0))
			var poly := PackedVector2Array(outer)
			var cols := PackedColorArray(co)
			for i in range(n, -1, -1):
				poly.append(inner[i])
				cols.append(cin[i])
			if poly.size() >= 3 and Geometry2D.triangulate_polygon(poly).size() > 0:
				draw_polygon(poly, cols)
			draw_polyline(outer, Color(1, 1, 1, 0.55 * fade), 1.2, true)
		# muzzle flashes: a hot four-point star at gun height
		for m in g.muzzles:
			var mp: Vector2 = g.iso(m["p"]) - Vector2(0, GUN_H)
			var md: Vector2 = g.iso_dir(m["a"])
			var ms: float = m["s"] * (0.6 + m["t"] / 0.06 * 0.6)
			var mside := Vector2(-md.y, md.x)
			var star := PackedVector2Array([mp + md * 22.0 * ms, mp + mside * 4.0 * ms, mp - md * 5.0 * ms, mp - mside * 4.0 * ms])
			draw_colored_polygon(star, Color("#ffcf8a", 0.85))
			draw_line(mp - mside * 9.0 * ms, mp + mside * 9.0 * ms, Color("#ffe8b8", 0.7), 2.0, true)
			draw_circle(mp, 4.5 * ms, Color(1, 0.97, 0.88, 0.95))
		if pl.alive and pl.charging():
			# heavy charge: a ring that closes, then a hard white when ready
			var ch: float = pl.charge / Player.CHARGE_FULL
			var c0 := g.iso(pl.position)
			var full := ch >= 1.0
			var col := Color(1, 1, 1, 0.9) if full and fmod(t * 12.0, 2.0) < 1.0 else Color("#ffd9a0", 0.7)
			draw_arc(c0, 26.0 - 8.0 * ch, -PI / 2.0, -PI / 2.0 + TAU * ch, 32, col, 2.0 if not full else 3.0, true)
		if pl.alive:
			var ps := g.iso(pl.position)
			# x-ray outline so you never lose yourself behind a wall; only drawn
			# when a wall block actually stands in front of the player
			var cl := g.cell_of(pl.position)
			var hidden := false
			for dc in [-1, 0, 1]:
				var q := Vector2i(cl.x + dc, cl.y + 1)
				if q.y < Game.ROWS and q.x >= 0 and q.x < Game.COLS and g.grid[q.y][q.x] == 1:
					hidden = true
			if hidden:
				var v := pl.view()
				var xo: Dictionary = v[1].duplicate()
				xo["alpha"] = 0.22
				xo["ghost"] = true
				draw_set_transform(ps, 0.0, Vector2.ONE)
				Art.figure(self, v[0], pl.walk, "p", xo)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			# arrow toward the dropped bullet
			var b := g.bullet
			if not pl.has and b and not b.flying and pl.position.distance_to(b.position) > 60.0:
				var u := (g.iso(b.position) - ps).normalized()
				var c := ps + Vector2(0, -16) + u * 34.0
				var sd := u.orthogonal() * 6.0
				draw_colored_polygon(PackedVector2Array([c + u * 8.0, c - u * 4.0 + sd, c - u * 4.0 - sd]), Art.BULLET)

	# alert markers
	for e in g.enemies:
		if not is_instance_valid(e):
			continue
		var top := g.iso(e.position) - Vector2(0, 48.0 * (1.6 if e.kind == "B" else 1.0))
		if e.kind == "d":
			top.y += 22.0
		if e.stun > 0.0:
			for i in 3:
				var ang := t * 6.0 + i * TAU / 3.0
				Art.glow_dot(self, top + Vector2(cos(ang) * 11.0, 8.0 + sin(ang) * 4.0), 1.6, Color("#fff0c8"))
			continue
		if e.kind == "B":
			for i in 3:
				draw_rect(Rect2(top + Vector2(-22 + i * 16, -4), Vector2(12, 5)), Color("#ffd23d") if i < e.hp else Color(1, 1, 1, 0.2))
		elif e.st == Enemy.St.CHASE:
			_mark("!", top, Color("#ff2442"))
		elif e.st == Enemy.St.INVESTIGATE or e.st == Enemy.St.SEARCH:
			_mark("?", top, Color("#ffd23d"))
		elif e.awareness > 0.03:
			draw_arc(top + Vector2(0, -4), 7.0, -PI / 2.0, -PI / 2.0 + TAU * e.awareness, 16, Color("#ffd23d"), 3.0, true)

	if g.stack:
		_stack_fx(g, t)

	# floating text
	for p in g.pops:
		var al: float = 1.0 - p["t"]
		var at: Vector2 = g.iso(p["p"]) - Vector2(60, 40.0 + p["t"] * 30.0)
		var sz: int = p.get("size", 15)
		draw_string_outline(Art.FONT, at, p["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, sz, 5, Color(0, 0, 0, 0.85 * al))
		draw_string(Art.FONT, at, p["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, sz, Color(p["c"], al))


func _mark(s: String, at: Vector2, c: Color) -> void:
	draw_string_outline(Art.FONT, at + Vector2(-10, 0), s, HORIZONTAL_ALIGNMENT_CENTER, 20, 22, 6, Color(0, 0, 0, 0.9))
	draw_string(Art.FONT, at + Vector2(-10, 0), s, HORIZONTAL_ALIGNMENT_CENTER, 20, 22, c)


## Manga-style speed lines bursting out from a kill: thin wedges that shoot
## outward and thin away, the punctuation on a hard hit.
func _speed_lines() -> void:
	var g := game
	if g.lines_t <= 0.0:
		return
	var k := 1.0 - g.lines_t / 0.28
	var c := g.iso(g.lines_p) - Vector2(0, 16)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(g.lines_p.x * 7.0 + g.lines_p.y * 13.0)
	var tb := Tris.new()
	for i in 26:
		var ang := TAU * i / 26.0 + rng.randf_range(-0.1, 0.1)
		var u := Vector2.from_angle(ang)
		var r0 := lerpf(22.0, 70.0, ease(k, 0.4)) + rng.randf_range(0.0, 18.0)
		var r1 := r0 + rng.randf_range(40.0, 120.0) * (1.0 - k * 0.6)
		var w := rng.randf_range(1.0, 3.2) * (1.0 - k)
		var n := u.orthogonal()
		var col := Color(1, 0.96, 0.9, 0.7 * (1.0 - k)) if i % 3 else Color(0.9, 0.08, 0.15, 0.6 * (1.0 - k))
		tb.draw_colored_polygon(PackedVector2Array([c + u * r0 - n * w, c + u * r0 + n * w, c + u * r1]), col)
	tb.commit(self)


## The Stack: red seals over the ways out, violet laser grids, and the
## pedestals with what's on offer floating over them.
func _stack_fx(g: Game, t: float) -> void:
	for s in g.seals:
		_barrier(g, s["p"], Color("#ff2442"), t, 0.75)
	for cell in g.lasers:
		var cp := Vector2(cell.x * Game.T + Game.T / 2.0, cell.y * Game.T + Game.T / 2.0)
		_barrier(g, cp, Color("#c86bff"), t, 0.9)
	for pd in g.pedestals:
		var col := g.pedestal_col(pd)
		var base := g.iso(pd["p"])
		var top := base - Vector2(0, 30.0 + 3.0 * sin(t * 2.5 + pd["p"].x))
		Art.glow_line(self, base, top + Vector2(0, 8), Color(col, 0.25), 3.0)
		match pd["kind"]:
			"key":
				draw_rect(Rect2(top - Vector2(9, 6), Vector2(18, 12)), Color("#1a1a20"))
				draw_rect(Rect2(top - Vector2(9, 6), Vector2(18, 12)), col, false, 1.5)
				draw_rect(Rect2(top + Vector2(-6, -2), Vector2(6, 4)), col)
			"brass":
				for i in 3:
					draw_circle(top + Vector2(-6 + i * 6, 2 - i * 2), 4.0, Color("#e8c25a").darkened(i * 0.12))
					draw_arc(top + Vector2(-6 + i * 6, 2 - i * 2), 4.0, 0, TAU, 12, Color("#5a4410"), 1.0)
			"relic":
				var r := 9.0 + sin(t * 4.0)
				draw_colored_polygon(PackedVector2Array([top + Vector2(0, -r), top + Vector2(r * 0.75, 0), top + Vector2(0, r), top + Vector2(-r * 0.75, 0)]), col)
				draw_arc(top, 15.0 + 2.0 * sin(t * 3.0), 0, TAU, 24, Color(col, 0.5), 1.5, true)
			_:
				# a chrome chip
				draw_colored_polygon(PackedVector2Array([top + Vector2(-8, -5), top + Vector2(8, -5), top + Vector2(10, 0), top + Vector2(8, 5), top + Vector2(-8, 5), top + Vector2(-10, 0)]), Color("#16161c"))
				draw_polyline(PackedVector2Array([top + Vector2(-8, -5), top + Vector2(8, -5), top + Vector2(10, 0), top + Vector2(8, 5), top + Vector2(-8, 5), top + Vector2(-10, 0), top + Vector2(-8, -5)]), col, 1.5)
				draw_rect(Rect2(top - Vector2(3, 2), Vector2(6, 4)), col)
		var near: bool = g.player and g.player.position.distance_to(pd["p"]) < 70.0
		var name := g.pedestal_name(pd)
		_text(top - Vector2(0, 16), name, col if near else Color(col, 0.7), 12)
		var price := int(pd["price"])
		if price > 0:
			var ok: bool = price <= int(g.run["brass"])
			_text(top - Vector2(0, 2) + Vector2(0, 50), "%d BRASS" % price, Color("#e8c25a") if ok else Color("#ff4d5e"), 11)
		elif pd["kind"] == "mod" and pd.get("group", false):
			_text(top + Vector2(0, 48), "FREE · TAKE ONE", Color(1, 1, 1, 0.6), 10)
		if near:
			var desc := ""
			if pd["kind"] == "mod":
				desc = Stack.MODS[pd["id"]]["desc"]
			elif pd["kind"] == "relic":
				desc = Stack.RELICS[pd["id"]]["desc"]
			if desc != "":
				_text(base + Vector2(0, 30), desc, Color(1, 1, 1, 0.85), 11, 300.0)
		var h := float(pd.get("hold", 0.0))
		if h > 0.0:
			draw_arc(top, 16.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(h / 0.7, 0.0, 1.0), 24, Color.WHITE, 3.0, true)


func _barrier(g: Game, p: Vector2, col: Color, t: float, al: float) -> void:
	# beams run across the opening: along x on the north and south walls, along y on the sides
	var cell := g.cell_of(p)
	var along := Vector2(1, 0) if cell.y == 0 or cell.y == Game.ROWS - 1 else Vector2(0, 1)
	var hgt := 26.0
	if along.y != 0.0:
		# a side wall's barrier is seen edge-on: draw it as a lit slab
		var b0 := g.iso(p - along * 15.0)
		var b1 := g.iso(p + along * 15.0)
		var fl0 := 0.7 + 0.3 * sin(t * 11.0 + p.y)
		draw_colored_polygon(PackedVector2Array([b0 + Vector2(-5, -hgt), b0 + Vector2(5, -hgt), b1 + Vector2(5, 0), b1 + Vector2(-5, 0)]), Color(col, 0.22 * al))
		for k in 4:
			var y0 := b0.y + (b1.y - b0.y) * (k + 0.5) / 4.0
			Art.glow_line(self, Vector2(b0.x, y0), Vector2(b0.x, y0 - hgt), Color(col, al * fl0), 1.2)
	for i in 4:
		var a := g.iso(p + along * (-12.0 + i * 8.0))
		var fl := 0.6 + 0.4 * sin(t * 13.0 + i * 1.7 + p.x)
		Art.glow_line(self, a, a - Vector2(0, hgt), Color(col, al * fl), 1.2)
	var a0 := g.iso(p - along * 15.0)
	var a1 := g.iso(p + along * 15.0)
	for k in 3:
		var y := fmod(t * 30.0 + k * hgt / 3.0, hgt)
		draw_line(a0 - Vector2(0, y), a1 - Vector2(0, y), Color(col, 0.35 * al), 1.0, true)


func _text(at: Vector2, s: String, c: Color, size: int, w := 200.0) -> void:
	draw_string_outline(Art.FONT, at - Vector2(w / 2.0, 0), s, HORIZONTAL_ALIGNMENT_CENTER, w, size, 4, Color(0, 0, 0, 0.85))
	draw_string(Art.FONT, at - Vector2(w / 2.0, 0), s, HORIZONTAL_ALIGNMENT_CENTER, w, size, c)
