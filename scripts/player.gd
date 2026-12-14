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
const CHAIN_WINDOW := 0.32      # press again this soon after a swing to continue the string
const CHARGE_START := 0.24      # hold melee this long to start charging a heavy
const CHARGE_FULL := 0.5        # charge needed for the heavy to fire on release
const PARRY_RANGE := 62.0       # enemy rounds this close to a live swing get batted back
## The melee string: slash, backhand, spin; then the charged heavy.
const SWINGS := {
	"slash": {"arc": 1.05, "range": 40.0, "time": 0.2, "lunge": 170.0},
	"back": {"arc": 1.05, "range": 40.0, "time": 0.2, "lunge": 150.0},
	"spin": {"arc": PI, "range": 48.0, "time": 0.28, "lunge": 90.0},
	"heavy": {"arc": 0.8, "range": 54.0, "time": 0.26, "lunge": 520.0},
}
const STRING := ["slash", "back", "spin"]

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
var swing := "slash"    # which move of the string is playing
var string_i := 0       # position in the string of the next swing
var chain_t := 0.0      # time left to continue the string
var queued := false     # a press during a swing, played when it ends
var hold_t := -1.0      # how long melee has been held; < 0 when released
var charge := 0.0       # heavy charge, 0..CHARGE_FULL
var lunge_t := 0.0
var kick_t := -1.0      # door kick pose, counts up to KICK_TIME
var throw_t := -1.0     # throw pose
var vis_t := -1.0       # the drawn blow: runs past the hit window into a follow-through
var vis_kind := "slash"
var accel := Vector2.ZERO
const VIS_STRETCH := 1.5
const KICK_TIME := 0.22
const THROW_TIME := 0.2


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 8 | 16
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
			kick_t = 0.0
		dash_t -= dt
		velocity = dash_dir * DASH_SPEED * game.ts
		if dt > 0.0:
			ghosts.append({"p": position, "a": aim, "t": 0.18})
	elif lunge_t > 0.0:
		# heavy lunge: committed, straight at the target; doors give way
		var ld := game.door_ahead(position, melee_a, r + 12.0)
		if ld.x >= 0:
			game.kick_door(ld, Vector2.from_angle(melee_a), true)
		velocity = Vector2.from_angle(melee_a) * 470.0 * game.ts
		if dt > 0.0 and Engine.get_physics_frames() % 2 == 0:
			ghosts.append({"p": position, "a": aim, "t": 0.12})
	else:
		if overdrive and dt > 0.0 and move_vel.length() > 60.0 and Engine.get_physics_frames() % 3 == 0:
			ghosts.append({"p": position, "a": aim, "t": 0.14})
		var mv_prev := move_vel
		move_vel = move_vel.lerp(mv * SPEED * (1.15 if overdrive else 1.0), minf(1.0, dt * 16.0))
		if dt > 0.0:
			accel = accel.lerp((move_vel - mv_prev) / dt / 2600.0, minf(1.0, dt * 12.0))
		velocity = move_vel * game.ts
	# layer 8 laser grids: a phase dash goes straight through; 16 room seals never give
	collision_mask = 1 | 16 | (0 if dash_t > 0.0 and game.has_relic("phase") and game.stack else 8)
	move_and_slide()
	dash_cd -= dt
	inv -= dt
	melee_cd -= dt
	chain_t -= dt
	if kick_t >= 0.0:
		kick_t += dt
		if kick_t > KICK_TIME:
			kick_t = -1.0
	if throw_t >= 0.0:
		throw_t += dt
		if throw_t > THROW_TIME:
			throw_t = -1.0
	if lunge_t > 0.0:
		lunge_t -= dt
		if lunge_t <= 0.0:
			move_vel = Vector2.from_angle(melee_a) * 120.0
	if melee_t >= 0.0:
		melee_t += dt
		if melee_t >= MELEE_WINDUP and melee_t <= swing_time():
			_melee_hits()
		if melee_t > swing_time():
			melee_t = -1.0
			chain_t = CHAIN_WINDOW
			if swing == "spin" or swing == "heavy":
				string_i = 0
				melee_cd = MELEE_CD
			if queued and alive:
				queued = false
				start_melee()
	if vis_t >= 0.0:
		vis_t += dt
		if vis_t > SWINGS[vis_kind]["time"] * VIS_STRETCH:
			vis_t = -1.0
	walk += move_vel.length() * dt * Rig.gait_rate(move_vel.length() / SPEED)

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
		game.dust(position, -dash_dir, 8)
	if game.st > 0.12:
		if Input.is_action_just_pressed("melee"):
			press_melee()
		if Input.is_action_pressed("melee"):
			hold_melee(dt)
		elif hold_t >= 0.0:
			release_melee()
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


## Melee button down: swing now, continue the string, or queue the next blow.
func press_melee() -> void:
	hold_t = 0.0
	charge = 0.0
	if melee_t >= 0.0:
		if swing != "spin" and swing != "heavy":
			queued = true   # buffered: plays the moment this blow ends
		return
	if melee_cd <= 0.0:
		start_melee()


## Held: once the opening swing is done, build up a heavy.
func hold_melee(dt: float) -> void:
	if hold_t < 0.0:
		return
	hold_t += dt
	if hold_t >= CHARGE_START and melee_t < 0.0:
		if charge <= 0.0:
			Sfx.play("pick", -10.0)
		charge = minf(CHARGE_FULL, charge + dt)
		queued = false


## Released: a full charge lets the heavy go.
func release_melee() -> void:
	hold_t = -1.0
	if charge >= CHARGE_FULL and alive:
		_swing("heavy", aim)
		game.on_heavy(self)
	charge = 0.0


func charging() -> bool:
	return charge > 0.0


func swing_time() -> float:
	return SWINGS[swing]["time"]


func swing_arc() -> float:
	return SWINGS[swing]["arc"]


func swing_range() -> float:
	return SWINGS[swing]["range"]


func start_melee() -> void:
	# a closed door in front gets kicked off its hinges instead
	var dc := game.door_ahead(position, aim, 44.0)
	if dc.x >= 0:
		game.kick_door(dc, Vector2.from_angle(aim))
		melee_cd = MELEE_CD
		melee_hit = {}
		kick_t = 0.0
		Sfx.play("swing")
		game.dust(position + Vector2.from_angle(aim) * 20.0, Vector2.from_angle(aim), 10)
		return
	if chain_t <= 0.0:
		string_i = 0
	var kind: String = STRING[string_i]
	string_i = (string_i + 1) % STRING.size()
	_swing(kind, aim)


func _swing(kind: String, toward: float) -> void:
	swing = kind
	melee_a = toward
	# melee assist: swing at the closest enemy in a generous cone
	var best := 1e9
	var reach_extra := 14.0 if kind != "heavy" else 70.0
	for e in game.enemies:
		if not is_instance_valid(e):
			continue
		var to: Vector2 = e.position - position
		var reach: float = swing_range() + e.r + reach_extra
		if to.length() < reach and absf(angle_difference(toward, to.angle())) < 1.4 and to.length() < best:
			best = to.length()
			melee_a = to.angle()
	aim = melee_a
	melee_t = 0.0
	vis_t = 0.0
	vis_kind = kind
	melee_cd = 0.06
	melee_hit = {}
	queued = false
	if kind != "heavy":
		move_vel += Vector2.from_angle(melee_a) * float(SWINGS[kind]["lunge"])
	else:
		lunge_t = 0.14
		inv = maxf(inv, 0.12)
	Sfx.play("swing", 2.0 if kind == "heavy" else (0.0 if kind != "spin" else 1.0))
	_parry()


func _melee_hits() -> void:
	_parry()
	for e in game.enemies.duplicate():
		if not is_instance_valid(e) or melee_hit.has(e):
			continue
		var to: Vector2 = e.position - position
		if to.length() > swing_range() + e.r or absf(angle_difference(melee_a, to.angle())) > swing_arc():
			continue
		melee_hit[e] = true
		game.melee_strike(e, to.angle() if swing == "spin" else melee_a, swing)


## A live blade bats incoming rounds back at whoever is in front.
func _parry() -> void:
	for nb in game.get_tree().get_nodes_in_group("enemy_bullets"):
		var eb := nb as EnemyBullet
		if eb == null or eb.friendly or eb.is_queued_for_deletion():
			continue
		var to: Vector2 = eb.position - position
		if to.length() > PARRY_RANGE:
			continue
		if swing != "spin" and absf(angle_difference(melee_a, to.angle())) > swing_arc() + 0.5:
			continue
		game.deflect(eb, self)


## Pushed back after a blocked strike.
func recoil(dir: float) -> void:
	move_vel = -Vector2.from_angle(dir) * 260.0
	melee_t = -1.0
	lunge_t = 0.0
	queued = false
	string_i = 0


func on_dash_hit() -> void:
	dash_t = 0.0
	inv = 0.3
	move_vel *= 0.2


func draw_view(ci: CanvasItem) -> void:
	if not alive:
		return
	var v := view()
	Art.figure(ci, v[0], walk, "p", v[1])


## Facing (screen) and pose options for the figure, shared by the x-ray outline.
func view() -> Array:
	var al := 0.75 if (dash_t > 0.0 or inv > 0.0) else 1.0
	var o := {"gun": vis_t < 0.0 and charge <= 0.0, "alpha": al, "move": game.iso_t.basis_xform(move_vel) / SPEED,
		"accel": game.iso_t.basis_xform(accel).limit_length(1.0)}
	if dash_t > 0.0 or lunge_t > 0.0:
		o["dash"] = true
	if kick_t >= 0.0:
		o["kick"] = kick_t / KICK_TIME
	if throw_t >= 0.0 and vis_t < 0.0:
		o["throw"] = throw_t / THROW_TIME
		o["gun"] = false
	if vis_t >= 0.0:
		o["swing"] = vis_t / (SWINGS[vis_kind]["time"] * VIS_STRETCH)
		o["swing_kind"] = vis_kind
	elif charge > 0.0:
		o["charge"] = charge / CHARGE_FULL
	var face := aim
	if vis_t >= 0.0 and vis_kind == "spin":
		face = melee_a + TAU * ease(clampf(vis_t / SWINGS["spin"]["time"], 0.0, 1.0), 0.6)
	elif vis_t >= 0.0:
		face = melee_a
	return [game.iso_dir(face), o]


func pickup_radius() -> float:
	return PICKUP_RADIUS + (20.0 if game.perk("DOUBLE") else 0.0)
