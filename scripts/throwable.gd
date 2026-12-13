class_name Throwable
extends Node2D
## Something you can pick up and throw: a second weapon for when your round
## is on the floor across the room.
##   bat    knocks a guard down (execute them while they're stunned)
##   bottle shatters: stuns a guard it hits, or makes a noise that lures
##          guards when it hits a wall
##   knife  kills outright, quietly

const SPEED := 820.0
const RANGE := 430.0
const INFO := {
	"bat": {"name": "BAT", "col": "#c89a64"},
	"bottle": {"name": "BOTTLE", "col": "#5fe0a8"},
	"knife": {"name": "KNIFE", "col": "#e8f0ff"},
}

var game: Game
var kind := "bat"
var flying := false
var vel := Vector2.ZERO
var travelled := 0.0
var spin := 0.0
var z := 0.0
var prev_pos := Vector2.ZERO
var rest_rot := 0.0


func _ready() -> void:
	prev_pos = position


func launch(from: Vector2, dir: Vector2) -> void:
	position = from
	prev_pos = from
	vel = dir.normalized() * SPEED
	flying = true
	travelled = 0.0
	z = 16.0


func _physics_process(delta: float) -> void:
	prev_pos = position
	if game.state != Game.S.PLAY or not flying:
		return
	var dt := delta * game.ts
	if dt <= 0.0:
		return
	spin += dt * 22.0
	var spd := vel.length()
	var u := vel / spd
	var steps := int(ceil(spd * dt / 4.0))
	for i in steps:
		var np := position + u * 4.0
		if game.is_wall(np):
			_hit_wall()
			return
		position = np
		travelled += 4.0
		for e in game.enemies:
			if is_instance_valid(e) and position.distance_to(e.position) < e.r + 7.0:
				_hit_enemy(e, u)
				return
		if travelled > RANGE:
			_land(position)
			return
	z = 16.0 * (1.0 - travelled / RANGE) + 4.0


func _hit_wall() -> void:
	if kind == "bottle":
		_shatter(position)
		# a bottle breaking is the best distraction you have
		game.noise(position, 5.0, false)
		return
	Sfx.play("clank", -4.0)
	game.burst(position, Color.WHITE, 6, 160.0, 0.2, 1.5)
	game.noise(position, 2.0, false)
	_land(position - vel.normalized() * 8.0)


func _hit_enemy(e: Enemy, u: Vector2) -> void:
	var from_front := Vector2.from_angle(e.a).dot(-u) > 0.3
	if (e.kind == "h" and e.stun <= 0.0 and from_front) or e.kind == "B" and kind != "knife":
		Sfx.play("clank")
		game.pop(e.position + Vector2(0, -16), "BLOCKED", Color("#9fd2ff"))
		game.burst(position, Color("#bfe3ff"), 8, 180.0, 0.25, 2.0)
		if kind == "bottle":
			_shatter(position)
		else:
			_land(position - u * 14.0)
		return
	match kind:
		"knife":
			if e.kind == "B":
				game._boss_damage(e, u)
			elif e.kind == "b" and e.hp > 1 and e.stun <= 0.0:
				e.brute_hurt(u)
			else:
				Sfx.play("slash")
				game.register_kill(e.position, 200, "KNIFE")
				game.kill(e, u.angle(), true, "behead")
			_land(position + u * 10.0)
		"bat":
			_stun(e, u, 1.8, 300.0)
			_land(position - u * 10.0)
		"bottle":
			_stun(e, u, 1.2, 160.0)
			_shatter(position)


func _stun(e: Enemy, u: Vector2, dur: float, push: float) -> void:
	if e.kind == "b":
		dur *= 0.45
		push *= 0.3
	e.stun = dur
	e.knock = u * push
	e.aim_t = 0.0
	game.on_knockdown(e)
	game.pop(e.position + Vector2(0, -34), "STUNNED", Color(INFO[kind]["col"]))


func _shatter(p: Vector2) -> void:
	Sfx.play("glass")
	game.burst(p, Color(INFO["bottle"]["col"]), 14, 220.0, 0.35, 2.0)
	for i in 6:
		game.decals.add(p + Vector2.from_angle(randf() * TAU) * randf_range(2.0, 14.0), randf_range(1.0, 2.0), Color(INFO["bottle"]["col"], 0.7))
	game.items.erase(self)
	queue_free()


func _land(p: Vector2) -> void:
	flying = false
	z = 0.0
	position = p if not game.is_wall(p) else game.free_near(p, 4.0, 20.0)
	prev_pos = position
	rest_rot = spin


## Drawn by FloorFX when resting and by Overlay in flight; origin at centre.
func draw_item(ci: CanvasItem, rot: float) -> void:
	match kind:
		"bat":
			var d := Vector2.from_angle(rot)
			ci.draw_line(-d * 10.0, d * 10.0, Color("#5a3d24"), 4.5, true)
			ci.draw_line(-d * 10.0, -d * 4.0, Color("#1b1b22"), 3.5, true)
			ci.draw_line(d * 2.0, d * 10.0, Color("#c89a64"), 2.0, true)
		"bottle":
			var d := Vector2.from_angle(rot)
			ci.draw_line(-d * 6.0, d * 3.0, Color("#2f8f6a"), 6.0, true)
			ci.draw_line(d * 3.0, d * 8.0, Color("#2f8f6a"), 3.0, true)
			ci.draw_line(-d * 4.0, d * 2.0, Color("#9fffd8", 0.8), 1.5, true)
		"knife":
			var d := Vector2.from_angle(rot)
			ci.draw_line(-d * 7.0, -d * 1.0, Color("#1b1b22"), 3.0, true)
			ci.draw_line(-d * 1.0, d * 9.0, Color("#e8f0ff"), 2.4, true)
			ci.draw_line(-d * 1.0, d * 7.0, Color(Art.CYAN, 0.6), 1.0, true)
