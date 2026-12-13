class_name Player
extends CharacterBody2D

const SPEED := 235.0
const DASH_SPEED := 760.0
const PICKUP_RADIUS := 44.0      # how close you must get to grab the round
const MELEE_RANGE := 40.0       # reach beyond the target's own radius
const MELEE_ARC := 1.05         # half-angle of the swing, radians (~60°)
const MELEE_WINDUP := 0.05
const MELEE_TIME := 0.2
const MELEE_CD := 0.38

var game: Game
var r := 11.0
var aim := 0.0
var has := true
var item := ""          # throwable in the off hand: "", "bat", "bottle", "knife"
var alive := true
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.RIGHT
var inv := 0.0
var walk := 0.0
var move_vel := Vector2.ZERO
var ghosts: Array = []
var prev_pos := Vector2.ZERO
var melee_t := -1.0    # time since the swing started; < 0 means idle
var melee_cd := 0.0
var melee_a := 0.0
var melee_hit := {}


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = r
	cs.shape = shape
	add_child(cs)
	prev_pos = position
	game.add_view(self)


func _physics_process(delta: float) -> void:
	for g in ghosts:
		g["t"] -= delta
	ghosts = ghosts.filter(func(g): return g["t"] > 0.0)
	prev_pos = position
	if game.state != Game.S.PLAY or not alive:
		return
	var dt := delta * game.ts
	# inputs are screen directions; turn them into world directions
	var mv := game.screen_vec_to_world(Input.get_vector("move_left", "move_right", "move_up", "move_down"))
	var stick := game.screen_vec_to_world(Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down"))
	if stick.length() > 0.35:
		aim = stick.angle()
		game.using_pad = true
	elif game.using_pad:
		if mv.length() > 0.4:
			aim = rotate_toward(aim, mv.angle(), 8.0 * dt)
	else:
		aim = (game.screen_to_world(get_global_mouse_position(), Overlay.GUN_H) - position).angle()
	# stick aim magnetism: bend the aim a few degrees toward the locked target
	var tgt := game.assist_target
	if stick.length() > 0.35 and game.aim_assist and has and tgt and is_instance_valid(tgt):
		var off := angle_difference(aim, (tgt.position - position).angle())
		aim += clampf(off, -0.12, 0.12) * 0.6

	var overdrive := game.perk("OVERDRIVE")
	if dash_t > 0.0:
		var dd := game.door_ahead(position, dash_dir.angle(), r + 12.0)
		if dd.x >= 0:
			game.kick_door(dd, dash_dir)
		dash_t -= dt
		velocity = dash_dir * DASH_SPEED * game.ts
		if dt > 0.0:
			ghosts.append({"p": position, "a": aim, "t": 0.18})
	else:
		if overdrive and dt > 0.0 and move_vel.length() > 60.0 and Engine.get_physics_frames() % 3 == 0:
			ghosts.append({"p": position, "a": aim, "t": 0.14})
		move_vel = move_vel.lerp(mv * SPEED * (1.15 if overdrive else 1.0), minf(1.0, dt * 16.0))
		velocity = move_vel * game.ts
	move_and_slide()
	dash_cd -= dt
	inv -= dt
	melee_cd -= dt
	if melee_t >= 0.0:
		melee_t += dt
		if melee_t >= MELEE_WINDUP and melee_t <= MELEE_TIME:
			_melee_hits()
		if melee_t > MELEE_TIME:
			melee_t = -1.0
	walk += move_vel.length() * dt * 0.09

	if Input.is_action_just_pressed("fire") and game.st > 0.12:
		if has:
			game.fire()
		elif item != "":
			game.throw_item()
	if Input.is_action_just_pressed("throw") and game.st > 0.12:
		game.throw_item()
	if Input.is_action_just_pressed("dash") and dash_t <= 0.0 and dash_cd <= 0.0:
		dash_dir = mv.normalized() if mv.length() > 0.2 else Vector2.from_angle(aim)
		dash_t = 0.15
		dash_cd = 0.3 if overdrive else 0.55
		Sfx.play("dash")
	if Input.is_action_just_pressed("melee") and melee_cd <= 0.0 and game.st > 0.12:
		start_melee()
	var b := game.bullet
	if not has and b and not b.flying and position.distance_to(b.position) < pickup_radius():
		game.pickup()
	if item == "":
		for it in game.items:
			if is_instance_valid(it) and not it.flying and position.distance_to(it.position) < 26.0:
				item = it.kind
				game.items.erase(it)
				it.queue_free()
				Sfx.play("pick", -6.0)
				game.pop(position + Vector2(0, -30), Throwable.INFO[item]["name"], Color(Throwable.INFO[item]["col"]))
				break


func start_melee() -> void:
	# a closed door in front gets kicked off its hinges instead
	var dc := game.door_ahead(position, aim, 44.0)
	if dc.x >= 0:
		game.kick_door(dc, Vector2.from_angle(aim))
		melee_t = 0.0
		melee_cd = MELEE_CD
		melee_hit = {}
		Sfx.play("swing")
		return
	melee_a = aim
	# melee assist: swing at the closest enemy in a generous cone
	var best := 1e9
	for e in game.enemies:
		if not is_instance_valid(e):
			continue
		var to: Vector2 = e.position - position
		var reach: float = MELEE_RANGE + e.r + 14.0
		if to.length() < reach and absf(angle_difference(aim, to.angle())) < 1.4 and to.length() < best:
			best = to.length()
			melee_a = to.angle()
	aim = melee_a
	melee_t = 0.0
	melee_cd = MELEE_CD
	melee_hit = {}
	move_vel += Vector2.from_angle(melee_a) * 170.0
	Sfx.play("swing")


func _melee_hits() -> void:
	for e in game.enemies.duplicate():
		if not is_instance_valid(e) or melee_hit.has(e):
			continue
		var to: Vector2 = e.position - position
		if to.length() > MELEE_RANGE + e.r or absf(angle_difference(melee_a, to.angle())) > MELEE_ARC:
			continue
		melee_hit[e] = true
		game.melee_strike(e, melee_a)


## Pushed back after a blocked strike.
func recoil(dir: float) -> void:
	move_vel = -Vector2.from_angle(dir) * 260.0
	melee_t = -1.0


func on_dash_hit() -> void:
	dash_t = 0.0
	inv = 0.3
	move_vel *= 0.2


func draw_view(ci: CanvasItem) -> void:
	if not alive:
		return
	var al := 0.75 if (dash_t > 0.0 or inv > 0.0) else 1.0
	var o := {"gun": melee_t < 0.0, "alpha": al, "move": game.iso_t.basis_xform(move_vel) / SPEED}
	if melee_t >= 0.0:
		o["swing"] = melee_t / MELEE_TIME
	Art.figure(ci, game.iso_dir(aim), walk, "p", o)


func pickup_radius() -> float:
	return PICKUP_RADIUS + (20.0 if game.perk("DOUBLE") else 0.0)
