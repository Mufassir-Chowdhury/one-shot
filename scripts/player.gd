class_name Player
extends CharacterBody2D

const SPEED := 235.0
const DASH_SPEED := 760.0

var game: Game
var r := 11.0
var aim := 0.0
var has := true
var alive := true
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.RIGHT
var inv := 0.0
var walk := 0.0
var move_vel := Vector2.ZERO
var ghosts: Array = []


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = r
	cs.shape = shape
	add_child(cs)
	z_index = 10


func _physics_process(delta: float) -> void:
	for g in ghosts:
		g["t"] -= delta
	ghosts = ghosts.filter(func(g): return g["t"] > 0.0)
	queue_redraw()
	if game.state != Game.S.PLAY or not alive:
		return
	var dt := delta * game.ts
	var mv := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick.length() > 0.35:
		aim = stick.angle()
		game.using_pad = true
	elif game.using_pad:
		if mv.length() > 0.4:
			aim = rotate_toward(aim, mv.angle(), 8.0 * dt)
	else:
		aim = (get_global_mouse_position() - global_position).angle()
	# stick aim magnetism: bend the aim a few degrees toward the locked target
	var tgt := game.assist_target
	if stick.length() > 0.35 and game.aim_assist and has and tgt and is_instance_valid(tgt):
		var off := angle_difference(aim, (tgt.position - position).angle())
		aim += clampf(off, -0.12, 0.12) * 0.6

	if dash_t > 0.0:
		dash_t -= dt
		velocity = dash_dir * DASH_SPEED * game.ts
		if dt > 0.0:
			ghosts.append({"p": position, "a": aim, "t": 0.18})
	else:
		move_vel = move_vel.lerp(mv * SPEED, minf(1.0, dt * 16.0))
		velocity = move_vel * game.ts
	move_and_slide()
	dash_cd -= dt
	inv -= dt
	walk += move_vel.length() * dt * 0.09

	if Input.is_action_just_pressed("fire") and game.st > 0.12:
		game.fire()
	if Input.is_action_just_pressed("dash") and dash_t <= 0.0 and dash_cd <= 0.0:
		dash_dir = mv.normalized() if mv.length() > 0.2 else Vector2.from_angle(aim)
		dash_t = 0.15
		dash_cd = 0.55
		Sfx.play("dash")
	var b := game.bullet
	if not has and b and not b.flying and position.distance_to(b.position) < 24.0:
		game.pickup()


func on_dash_hit() -> void:
	dash_t = 0.0
	inv = 0.3
	move_vel *= 0.2


func _draw() -> void:
	for g in ghosts:
		var al: float = g["t"] * 3.0
		Art.man(self, g["p"] - position, g["a"], Color(Art.CYAN, al), Color(Art.CYAN, al), 0.0, {"visor": Color(Art.CYAN, al)})
	if not alive:
		Art.corpse(self, Vector2.ZERO, aim, "p", Color("#f4efe6"))
		return
	var al2 := 0.7 if (dash_t > 0.0 or inv > 0.0) else 1.0
	Art.man(self, Vector2.ZERO, aim, Color(Color("#f4efe6"), al2), Color(Color("#18181c"), al2), walk, {"gun": true, "visor": Art.CYAN})
	var b := game.bullet
	if not has and b and not b.flying:
		var to := b.position - position
		if to.length() > 60.0:
			var u := to.normalized()
			var tip := u * 38.0
			var side := u.orthogonal() * 6.0
			draw_colored_polygon(PackedVector2Array([tip, tip - u * 12.0 + side, tip - u * 12.0 - side]), Art.BULLET)
