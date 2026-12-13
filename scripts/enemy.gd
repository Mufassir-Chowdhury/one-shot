class_name Enemy
extends CharacterBody2D
## Guard AI.
##   IDLE        stand watch or patrol; vision cone fills an awareness meter
##   INVESTIGATE walk to a sound / sighting / body, look around, give up
##   CHASE       knows where you are: hunt, shoot, call out to nearby guards
##   SEARCH      lost you: sweep the area around where you were last seen
##   RETURN      walk back to post

enum St { IDLE, INVESTIGATE, CHASE, SEARCH, RETURN }

const INFO := {
	"g": {"r": 12.0, "sp": 165.0, "col": "#ff6a3d", "hear": 1.0},
	"d": {"r": 10.0, "sp": 270.0, "col": "#b77a3e", "hear": 1.5},
	"s": {"r": 12.0, "sp": 115.0, "col": "#3ddc84", "hear": 1.0},
	"h": {"r": 13.0, "sp": 120.0, "col": "#4aa8ff", "hear": 1.0},
	"B": {"r": 22.0, "sp": 90.0, "col": "#ffd23d", "hear": 1.0},
}
const VIEW := 330.0
const VIEW_CHASE := 440.0
const CONE := 0.85         # half-angle, radians (~49°)
const CONE_CHASE := 1.3
const NEAR_SENSE := 52.0   # notices anything this close, any direction

var game: Game
var kind := "g"
var r := 12.0
var sp := 160.0
var hear_mult := 1.0
var col := Color.WHITE
var st: int = St.IDLE
var a := 0.0
var home := Vector2.ZERO
var home_a := 0.0
var has_patrol := false
var patrol := Vector2.ZERO
var patrol_leg := 1
var wait_t := 0.0
var look_t := 0.0
var look_a := 0.0
var awareness := 0.0
var last_seen := Vector2.ZERO
var inv_pos := Vector2.ZERO
var arrived := false
var phase_t := 0.0
var wander := Vector2.ZERO
var lose_t := 0.0
var react := 0.0
var aim_t := 0.0
var cd := 0.8
var hp := 1
var stun := 0.0
var knock := Vector2.ZERO
var walk := 0.0
var hurt := 0.0
var sees := false
var path := PackedVector2Array()
var path_i := 0
var path_t := 0.0
var path_goal := Vector2.INF
var seen_bodies := {}


func _ready() -> void:
	var info: Dictionary = INFO[kind]
	r = info["r"]
	sp = info["sp"]
	hear_mult = info["hear"]
	col = Color(info["col"])
	collision_layer = 4
	collision_mask = 1 | 4
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = r
	cs.shape = shape
	add_child(cs)
	z_index = 9
	home = position
	cd = randf_range(0.6, 1.2)
	look_t = randf_range(1.0, 3.0)
	if kind == "B":
		hp = 3
		st = St.CHASE
		awareness = 1.0
		react = 1.0


# ---------------------------------------------------------------- perception hooks

func hear(pos: Vector2, radius_tiles: float, gunshot: bool) -> void:
	if st == St.CHASE or stun > 0.0 or kind == "B":
		return
	var dist := position.distance_to(pos)
	# close enough to see the muzzle flash: they know exactly where you are
	if gunshot and dist < 230.0 and game.los(position, pos):
		last_seen = game.player.position
		enter_chase(true)
		return
	var rad := radius_tiles * hear_mult
	if dist > rad * Game.T * 1.5:
		return
	if game.path_len(position, pos) <= rad:
		investigate(pos)


func investigate(pos: Vector2) -> void:
	if st == St.CHASE or kind == "B":
		return
	if st != St.INVESTIGATE:
		Sfx.play("huh", -4.0)
		react = 0.35
	st = St.INVESTIGATE
	inv_pos = pos
	arrived = false
	phase_t = 0.0
	path_goal = Vector2.INF


func enter_chase(call_out: bool) -> void:
	if st == St.CHASE and kind != "B":
		return
	st = St.CHASE
	awareness = 1.0
	react = 0.15 if kind == "d" else 0.3
	lose_t = 0.0
	path_goal = Vector2.INF
	Sfx.play("alert", -3.0)
	if call_out:
		game.shout(self)


func struck_shield() -> void:
	last_seen = game.player.position
	enter_chase(true)


# ---------------------------------------------------------------- main update

func _physics_process(delta: float) -> void:
	queue_redraw()
	if game.state != Game.S.PLAY:
		return
	var dt := delta * game.ts
	if dt <= 0.0:
		return
	hurt -= dt
	var p := game.player
	var to_p := p.position - position
	var d := to_p.length()
	var ang_p := to_p.angle()

	# dash knockdown
	if p.alive and p.dash_t > 0.0 and stun <= 0.0 and d < r + p.r + 4.0:
		stun = 0.6 if kind == "B" else 1.5
		knock = p.dash_dir * (150.0 if kind == "B" else 430.0)
		aim_t = 0.0
		p.on_dash_hit()
		game.on_knockdown(self)
		return
	if stun > 0.0:
		stun -= dt
		a += dt * 8.0
		velocity = knock * game.ts
		move_and_slide()
		knock *= maxf(0.0, 1.0 - 7.0 * dt)
		if stun <= 0.0:
			last_seen = p.position
			enter_chase(false)
		return

	sees = p.alive and _can_see(p.position, d, ang_p)
	_perceive(dt, d)
	match st:
		St.IDLE:
			_idle(dt)
		St.INVESTIGATE:
			_investigate(dt)
		St.CHASE:
			_chase(dt, d, ang_p)
		St.SEARCH:
			_search(dt)
		St.RETURN:
			_return(dt)

	if not p.alive:
		return
	if st == St.CHASE:
		if kind != "s" and react <= 0.0 and p.dash_t <= 0.0 and p.inv <= 0.0 and d < r + p.r - 3.0:
			game.player_die()
	elif d < r + p.r + 2.0:
		# bumped into an unaware guard
		last_seen = p.position
		enter_chase(true)


func _can_see(target: Vector2, d: float, ang: float) -> bool:
	if kind == "B":
		return game.los(position, target)
	var view := VIEW_CHASE if st == St.CHASE else VIEW
	if d > view:
		return false
	var cone := CONE_CHASE if st == St.CHASE else CONE
	if d > NEAR_SENSE and absf(angle_difference(a, ang)) > cone:
		return false
	return game.los(position, target)


func _perceive(dt: float, d: float) -> void:
	if sees:
		last_seen = game.player.position
		if st != St.CHASE:
			var rate := lerpf(2.8, 0.6, clampf(d / VIEW, 0.0, 1.0))
			if st == St.INVESTIGATE or st == St.SEARCH:
				rate *= 1.8
			awareness += rate * dt
			a = rotate_toward(a, (last_seen - position).angle(), 2.5 * dt)
			if awareness >= 1.0:
				enter_chase(true)
	elif st != St.CHASE:
		if awareness > 0.3 and (st == St.IDLE or st == St.RETURN):
			investigate(last_seen)
		awareness = maxf(0.0, awareness - 0.3 * dt)

	if st == St.IDLE or st == St.RETURN or st == St.INVESTIGATE:
		for b in game.bodies:
			if not is_instance_valid(b):
				continue
			var id: int = b.get_instance_id()
			if seen_bodies.has(id):
				continue
			var bp: Vector2 = b.position
			if position.distance_to(bp) < 270.0 and absf(angle_difference(a, (bp - position).angle())) < CONE and game.los(position, bp):
				seen_bodies[id] = true
				awareness = maxf(awareness, 0.4)
				investigate(bp)
				break


# ---------------------------------------------------------------- states

func _idle(dt: float) -> void:
	if awareness > 0.05:
		return
	if has_patrol:
		if wait_t > 0.0:
			wait_t -= dt
			_look_around(dt, 1.2)
			return
		var tgt := patrol if patrol_leg == 1 else home
		if _go(tgt, sp * 0.42, dt):
			patrol_leg = 1 - patrol_leg
			wait_t = randf_range(1.2, 2.4)
	else:
		look_t -= dt
		if look_t <= 0.0:
			look_a = home_a + randf_range(-0.7, 0.7)
			look_t = randf_range(1.5, 3.5)
		a = rotate_toward(a, look_a, 1.8 * dt)


func _investigate(dt: float) -> void:
	if react > 0.0:
		react -= dt
		a = rotate_toward(a, (inv_pos - position).angle(), 6.0 * dt)
		return
	if not arrived:
		arrived = _go(inv_pos, sp * 0.7, dt)
		phase_t = 0.0
	else:
		phase_t += dt
		_look_around(dt, 1.6)
		if phase_t > 2.6:
			st = St.RETURN
			awareness = 0.0
			path_goal = Vector2.INF


func _chase(dt: float, d: float, ang_p: float) -> void:
	var p := game.player
	if react > 0.0:
		react -= dt
		a = rotate_toward(a, ang_p if sees else (last_seen - position).angle(), 10.0 * dt)
		return
	if sees:
		lose_t = 0.0
	else:
		lose_t += dt
	var target := p.position if (sees or kind == "B") else last_seen
	var moving := true

	if kind == "s" or kind == "B":
		cd -= dt
		if aim_t > 0.0:
			moving = false
			aim_t -= dt
			if aim_t > 0.18:
				a = rotate_toward(a, ang_p, 12.0 * dt)
			if not sees:
				aim_t = 0.0
				cd = 0.3
			elif aim_t <= 0.0:
				_shoot()
		elif sees and cd <= 0.0 and d < 650.0:
			aim_t = 0.8 if kind == "B" else 0.6
		if kind == "s" and sees and d < 380.0:
			moving = false

	if kind == "h":
		a = rotate_toward(a, ang_p if sees else (target - position).angle(), 3.2 * dt)

	if moving:
		var spd := sp
		if kind == "B":
			spd += (3 - hp) * 35.0
		var got := _go(target, spd, dt, kind != "h")
		if got and not sees and kind != "B":
			_begin_search()
	elif aim_t <= 0.0 and sees:
		a = rotate_toward(a, ang_p, 8.0 * dt)

	if not sees and lose_t > 6.0 and kind != "B":
		_begin_search()


func _begin_search() -> void:
	st = St.SEARCH
	phase_t = 0.0
	wander = last_seen
	path_goal = Vector2.INF


func _search(dt: float) -> void:
	phase_t += dt
	if _go(wander, sp * 0.6, dt):
		_look_around(dt, 2.0)
		if randf() < dt * 0.8:
			wander = game.random_near(last_seen, 4)
	if phase_t > 6.0:
		st = St.RETURN
		awareness = 0.0
		path_goal = Vector2.INF


func _return(dt: float) -> void:
	if _go(home, sp * 0.5, dt):
		st = St.IDLE
		look_a = home_a
		look_t = 2.0
		patrol_leg = 1


func _look_around(dt: float, speed: float) -> void:
	look_t -= dt
	if look_t <= 0.0:
		look_a = a + randf_range(-1.6, 1.6)
		look_t = randf_range(0.5, 1.0)
	a = rotate_toward(a, look_a, speed * 2.2 * dt)


## Walk toward target (straight when the way is clear, A* otherwise). True on arrival.
func _go(target: Vector2, spd: float, dt: float, face := true) -> bool:
	var to := target - position
	if to.length() < 12.0:
		velocity = Vector2.ZERO
		return true
	var dir: Vector2
	if game.los_wide(position, target, r * 0.8):
		dir = to.normalized()
	else:
		path_t -= dt
		if path_t <= 0.0 or path.is_empty() or path_goal.distance_to(target) > 24.0:
			path = game.path_to(position, target)
			path_i = 1
			path_t = 0.4
			path_goal = target
		while path_i < path.size() and position.distance_to(path[path_i]) < 10.0:
			path_i += 1
		if path_i < path.size():
			dir = (path[path_i] - position).normalized()
		else:
			dir = to.normalized()
	velocity = dir * spd * game.ts
	move_and_slide()
	walk += spd * dt * 0.09
	if face:
		a = rotate_toward(a, dir.angle(), 10.0 * dt)
	return false


func _shoot() -> void:
	var n := 5 if kind == "B" else 1
	for i in n:
		var ang := a + (i - (n - 1) / 2.0) * 0.2
		var b := EnemyBullet.new()
		b.game = game
		b.position = position + Vector2.from_angle(ang) * r
		b.vel = Vector2.from_angle(ang) * (430.0 if kind == "B" else 600.0)
		game.ents.add_child(b)
	Sfx.play("eshot")
	cd = 1.5 if kind == "B" else 1.1
	game.burst(position + Vector2.from_angle(a) * r, Color("#ff7a7a"), 5, 120.0, 0.15, 2.0)


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if aim_t > 0.0:
		var full := 0.8 if kind == "B" else 0.6
		var p := 1.0 - aim_t / full
		var offs := [-0.4, -0.2, 0.0, 0.2, 0.4] if kind == "B" else [0.0]
		for o in offs:
			var end := game.ray_end(position, a + o) - position
			draw_line(Vector2.ZERO, end, Color(1, 0.16, 0.27, 0.25 + p * 0.6), 1.0 + p * 3.0)

	if (st == St.IDLE or st == St.RETURN) and stun <= 0.0 and kind != "B":
		var pts := PackedVector2Array([Vector2.ZERO])
		for i in 9:
			pts.append(Vector2.from_angle(a - CONE + CONE * 2.0 * i / 8.0) * 64.0)
		var cc := Color(1, 1, 1, 0.07).lerp(Color(1, 0.85, 0.2, 0.3), clampf(awareness, 0.0, 1.0))
		draw_colored_polygon(pts, cc)

	var suit := Color.WHITE if hurt > 0.0 else col
	if kind == "d":
		Art.dog(self, Vector2.ZERO, a, walk)
	else:
		Art.man(self, Vector2.ZERO, a, suit, Art.SKIN, walk, {"gun": kind == "s" or kind == "B", "shield": kind == "h" and stun <= 0.0, "scale": 1.75 if kind == "B" else 1.0})

	if stun > 0.0:
		var t := Time.get_ticks_msec() / 1000.0
		for i in 3:
			var ang := t * 6.0 + i * TAU / 3.0
			draw_rect(Rect2(Vector2(cos(ang) * 14.0 - 2.0, -r - 8.0 + sin(ang) * 4.0 - 2.0), Vector2(4, 4)), Art.CYAN)
		return

	var top := Vector2(-10, -r - 10.0)
	if kind == "B":
		for i in 3:
			draw_rect(Rect2(-22 + i * 16, -44, 12, 6), Color("#ffd23d") if i < hp else Color(1, 1, 1, 0.2))
	elif st == St.CHASE:
		_mark("!", top, Color("#ff2e55"))
	elif st == St.INVESTIGATE or st == St.SEARCH:
		_mark("?", top, Color("#ffd23d"))
	elif awareness > 0.03:
		draw_arc(Vector2(0, -r - 14.0), 7.0, -PI / 2.0, -PI / 2.0 + TAU * awareness, 16, Color("#ffd23d"), 3.0)


func _mark(s: String, at: Vector2, c: Color) -> void:
	draw_string_outline(Art.FONT, at, s, HORIZONTAL_ALIGNMENT_CENTER, 20, 20, 5, Color(0, 0, 0, 0.9))
	draw_string(Art.FONT, at, s, HORIZONTAL_ALIGNMENT_CENTER, 20, 20, c)
