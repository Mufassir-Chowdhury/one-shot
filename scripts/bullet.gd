class_name Bullet
extends Node2D
## The one round. Pierces bodies, stops at walls, then waits on the floor.

var game: Game
var vel := Vector2.ZERO
var flying := true
var kills := 0
var hit := {}
var trail: Array = []
var spin := 0.0
var gvel := Vector2.ZERO


func _ready() -> void:
	z_index = 12


func ground(p: Vector2, gv: Vector2) -> void:
	flying = false
	position = p
	gvel = gv
	trail.clear()


func _physics_process(delta: float) -> void:
	queue_redraw()
	if game.state != Game.S.PLAY:
		return
	var dt := delta * game.ts
	spin += dt * 14.0
	if not flying:
		if gvel.length() > 3.0:
			var np := position + gvel * dt
			if game.is_wall(np):
				gvel *= -0.4
			else:
				position = np
			gvel *= maxf(0.0, 1.0 - 5.0 * dt)
		return
	if dt <= 0.0:
		return
	var spd := vel.length()
	var u := vel / spd
	var steps := int(ceil(spd * dt / 4.0))
	trail.append(position)
	if trail.size() > 6:
		trail.pop_front()
	for i in steps:
		var np := position + u * 4.0
		if game.is_wall(np):
			game.burst(position, Art.BULLET, 10, 220.0, 0.25, 2.0)
			Sfx.play("clank")
			var impact := position
			var rest := position - u * 8.0
			if game.is_wall(rest):
				rest = position
			ground(rest, -u * 90.0 + Vector2(randf_range(-40, 40), randf_range(-40, 40)))
			game.noise(impact, Game.IMPACT_TILES, false)
			return
		position = np
		for e in game.enemies.duplicate():
			if not is_instance_valid(e) or hit.has(e) or e.position.distance_to(position) > e.r + 3.0:
				continue
			hit[e] = true
			if e.kind == "h" and e.stun <= 0.0 and u.dot(Vector2.from_angle(e.a)) < -0.3:
				Sfx.play("clank")
				game.burst(position, Color("#bfe3ff"), 14, 260.0, 0.3, 2.0)
				game.shake = maxf(game.shake, 5.0)
				game.pop(e.position + Vector2(0, -26), "BLOCKED", Color("#9fd2ff"))
				ground(position - u * 14.0, -u * 160.0)
				e.struck_shield()
				return
			if e.kind == "B":
				game.boss_hit(e, u, self)
				return
			kills += 1
			var pts := 100 * int(pow(2, kills - 1))
			game.score += pts
			game.pop(e.position + Vector2(0, -20), ("+%d  x%d" % [pts, kills]) if kills > 1 else "+%d" % pts, Art.CYAN if kills > 1 else Color.WHITE)
			game.kill(e, u.angle())


func _draw() -> void:
	if flying:
		for i in trail.size():
			var p1: Vector2 = trail[i] - position
			var p2: Vector2 = (trail[i + 1] - position) if i + 1 < trail.size() else Vector2.ZERO
			draw_line(p1, p2, Color(Art.BULLET, float(i + 1) / trail.size()), 1.0 + i * 0.6)
		draw_circle(Vector2.ZERO, 3.0, Color.WHITE)
	else:
		var p := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 7.0)
		draw_arc(Vector2.ZERO, 10.0 + p * 8.0, 0, TAU, 24, Color(Art.BULLET, 0.3 + p * 0.5), 2.0)
		draw_set_transform(Vector2.ZERO, spin * 0.2, Vector2.ONE)
		draw_rect(Rect2(-5, -2, 10, 4), Art.BULLET)
		draw_rect(Rect2(-5, -2, 4, 4), Color("#c98a1c"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
