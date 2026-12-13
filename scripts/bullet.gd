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
var bounced := false
var ground_t := 0.0


func ground(p: Vector2, gv: Vector2) -> void:
	flying = false
	ground_t = 0.0
	position = p
	gvel = gv
	trail.clear()


func _physics_process(delta: float) -> void:
	if game.state != Game.S.PLAY:
		return
	var dt := delta * game.ts
	spin += dt * 14.0
	if not flying:
		ground_t += dt
		# MAGNET perk: the round flies home on its own
		if game.perk("MAGNET") and ground_t > 0.25 and game.player.alive:
			var to := game.player.position - position
			position += to.normalized() * minf(to.length(), 520.0 * dt)
			return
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
		if game.is_door(np):
			# a round blasts a door clean off and keeps going
			game.kick_door(game.cell_of(np), u)
		if game.is_wall(np):
			game.burst(position, Art.BULLET, 10, 220.0, 0.25, 2.0)
			Sfx.play("clank")
			var impact := position
			# RICOCHET perk: bounce once toward the nearest enemy in sight
			if game.perk("RICOCHET") and not bounced:
				var best: Enemy = null
				var bd := 520.0
				for e in game.enemies:
					if is_instance_valid(e) and not hit.has(e):
						var d := position.distance_to(e.position)
						if d < bd and game.los(position - u * 4.0, e.position):
							bd = d
							best = e
				if best:
					bounced = true
					vel = (best.position - position).normalized() * spd
					position -= u * 4.0
					Sfx.play("ricochet")
					game.noise(impact, Game.IMPACT_TILES, false)
					return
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
			if e.kind == "b" and e.hp > 1 and e.stun <= 0.0:
				# a brute soaks the round: it drops at his feet
				e.brute_hurt(u)
				ground(e.position - u * (e.r + 8.0), -u * 60.0)
				return
			kills += 1
			game.register_kill(e.position, (300 if e.kind == "b" else 100) * kills, "PIERCE" if kills > 1 else "SHOT")
			game.kill(e, u.angle())
