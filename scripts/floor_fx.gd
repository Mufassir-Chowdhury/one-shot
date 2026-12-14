class_name FloorFX
extends Node2D
## Things painted on the floor (world coordinates, isometric layer):
## exit pad, vision cones, sound ripples, the dropped bullet, aim-assist lock.

var game: Game


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var g := game
	var t := Time.get_ticks_msec() / 1000.0
	var p := 0.5 + 0.5 * sin(t * 6.0)

	if g.stack:
		for s in g.seals:
			draw_rect(Rect2(s["p"] - Vector2(16, 16), Vector2(32, 32)), Color(1, 0.1, 0.2, 0.1 + 0.08 * p))
		for cell in g.lasers:
			var lp := Vector2(cell.x * Game.T, cell.y * Game.T)
			draw_rect(Rect2(lp, Vector2(32, 32)), Color(0.78, 0.42, 1.0, 0.12 + 0.1 * p))
			draw_rect(Rect2(lp + Vector2(3, 3), Vector2(26, 26)), Color(0.78, 0.42, 1.0, 0.5), false, 1.0)
		for pd in g.pedestals:
			var pc := g.pedestal_col(pd)
			draw_circle(pd["p"], 17.0, Color("#121216"))
			draw_arc(pd["p"], 17.0, 0, TAU, 28, Color(pc, 0.8), 2.0, true)
			draw_arc(pd["p"], 22.0 + p * 4.0, 0, TAU, 28, Color(pc, 0.25), 1.5, true)
	# exit pad
	if g.exit_pos.x >= 0.0:
		_exit_pad(g, p)
	_rest(g, t, p)


func _exit_pad(g: Game, p: float) -> void:
	var er := Rect2(g.exit_pos - Vector2(15, 15), Vector2(30, 30))
	var open := g.cleared and g.player.has
	var ec := Color(g.theme.get("accent", "#e8412c")).lightened(0.15) if open else (Color("#ffb000") if g.cleared else Color("#ff2442"))
	draw_rect(er, Color(ec, (0.25 + p * 0.35) if open else 0.12))
	draw_rect(er, Color(ec, 0.9 if open else 0.45), false, 2.0)
	draw_rect(er.grow(-6), Color(ec, 0.5 if open else 0.2), false, 1.0)
	draw_string(Art.FONT, g.exit_pos + Vector2(-15, 4), "LIFT" if g.stack and g.cur_room().get("type", "") == "elite" else "EXIT", HORIZONTAL_ALIGNMENT_CENTER, 30, 10, Color(ec, 0.95 if open else 0.5))


func _rest(g: Game, t: float, p: float) -> void:

	# sound ripples
	for n in g.ripples:
		var k: float = n["t"]
		var rad: float = n["r"] * (0.25 + 0.75 * k)
		draw_arc(n["p"], rad, 0, TAU, 40, Color(n["c"], 0.55 * (1.0 - k)), 2.0, true)

	# vision cones
	for e in g.enemies:
		if not is_instance_valid(e) or e.kind == "B" or e.stun > 0.0:
			continue
		if e.st == Enemy.St.CHASE:
			continue
		var cc := Color(1, 1, 1, 0.09).lerp(Color(1, 0.8, 0.15, 0.35), clampf(e.awareness, 0.0, 1.0))
		if e.st == Enemy.St.INVESTIGATE or e.st == Enemy.St.SEARCH:
			cc = Color(1, 0.8, 0.15, 0.12 + 0.2 * clampf(e.awareness, 0.0, 1.0))
		var pts := PackedVector2Array([e.position])
		for i in 11:
			pts.append(e.position + Vector2.from_angle(e.a - Enemy.CONE + Enemy.CONE * 2.0 * i / 10.0) * 92.0)
		draw_colored_polygon(pts, cc)
		draw_arc(e.position, 92.0, e.a - Enemy.CONE, e.a + Enemy.CONE, 12, Color(cc, minf(1.0, cc.a * 3.0)), 1.5, true)

	# alarm panels: a console on the wall, red and strobing once triggered
	for q in g.panels:
		var w: Vector2 = g.panel_wall(q)
		var u: Vector2 = (w - q).normalized()
		var c: Vector2 = q + u * 9.0
		var side := u.orthogonal()
		var col := Color("#ff2442") if g.alarm else Color("#d8ff3a")
		var lit := g.alarm and fmod(t * 6.0, 1.0) < 0.5
		draw_colored_polygon(PackedVector2Array([c + side * 9 - u * 5, c - side * 9 - u * 5, c - side * 9 + u * 6, c + side * 9 + u * 6]), Color("#1a1620"))
		draw_rect(Rect2(c - Vector2(9, 9), Vector2(18, 18)), Color(col, 0.0), false)
		draw_line(c + side * 9 - u * 5, c - side * 9 - u * 5, col, 2.0, true)
		draw_circle(c, 3.2, col if (lit or not g.alarm) else Color(col, 0.4))
		draw_circle(c, 6.0 + p * 4.0, Color(col, 0.12 if not g.alarm else 0.3))
		if g.alarm:
			draw_circle(q, 28.0 + 10.0 * sin(t * 12.0), Color(1, 0.1, 0.15, 0.08))

	# doors knocked off their hinges
	for s in g.slabs:
		draw_set_transform(s["p"], s["rot"], Vector2.ONE)
		draw_rect(Rect2(-15, -4, 30, 8), Color("#3a3040"))
		draw_rect(Rect2(-15, -4, 30, 8), Color(Art.PINK, 0.5), false, 1.0)
		for i in 4:
			draw_line(Vector2(-11 + i * 7, -4), Vector2(-14 + i * 7, 4), Color("#ffb000", 0.45), 1.0)
		draw_circle(Vector2(10, 0), 1.6, Art.CYAN)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# throwables lying on the floor
	for it in g.items:
		if is_instance_valid(it) and not it.flying:
			draw_circle(it.position, 11.0, Color(Throwable.INFO[it.kind]["col"], 0.08 + 0.06 * p))
			draw_set_transform(it.position, 0.0, Vector2(1.5, 1.5))
			it.draw_item(self, it.rest_rot)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# dropped bullet
	var b := g.bullet
	if b and not b.flying:
		# pickup zone: walk anywhere inside this ring to reload
		var pr: float = g.player.pickup_radius() if g.player else Player.PICKUP_RADIUS
		draw_circle(b.position, pr, Color(Art.BULLET, 0.06))
		draw_arc(b.position, pr, 0, TAU, 40, Color(Art.BULLET, 0.35), 1.0, true)
		draw_arc(b.position, 10.0 + p * 9.0, 0, TAU, 24, Color(Art.BULLET, 0.3 + p * 0.5), 2.0, true)
		draw_circle(b.position, 8.0, Color(Art.BULLET, 0.18))
		draw_set_transform(b.position, b.spin * 0.2, Vector2.ONE)
		draw_rect(Rect2(-6, -2.5, 12, 5), Art.BULLET)
		draw_rect(Rect2(-6, -2.5, 4, 5), Color("#c98a1c"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# aim-assist lock: corner brackets on the floor around the target
	var tgt := g.assist_target
	if tgt and is_instance_valid(tgt) and g.state == Game.S.PLAY:
		var s := tgt.r + 9.0 + sin(t * 10.0) * 1.5
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var k := tgt.position + Vector2(sx * s, sy * s)
				draw_line(k, k - Vector2(sx * 8.0, 0), Color("#ffd98a"), 2.5, true)
				draw_line(k, k - Vector2(0, sy * 8.0), Color("#ffd98a"), 2.5, true)
