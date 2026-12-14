class_name Body
extends Node2D
## A dropped enemy. Slides, bleeds, and gets noticed by other guards.

var game: Game
var kind := "g"
var style := ""
var a := 0.0
var vel := Vector2.ZERO
var spin := 0.0        # tumble as it goes down
var settled := false
var fall := -1.0       # time since death while the standing figure plays out; < 0 = none
var fall_a := 0.0
var prev_pos := Vector2.ZERO
var stand := 0.0       # how long it stays on its feet before it goes down
var blown := false     # a shot: lifted off its feet, arms flung
const FALL := 0.34


func _ready() -> void:
	z_index = 2
	prev_pos = position


## The death is performed by the standing figure first, then it lies down.
## Shot: blown off its feet. Beheaded: stays up a beat as the knees go.
## Cut in half: the legs stumble on and fold. Stomped or shredded: no body left standing.
func begin_fall(finish := "") -> void:
	match finish:
		"behead":
			if kind == "d":
				return
			stand = 0.55
		"bisect":
			if kind == "d":
				return
			stand = 0.42
		"stomp", "shred":
			return
		_:
			blown = style != "wallsmash"
	fall = 0.0
	fall_a = a
	game.add_view(self)


func performing() -> bool:
	return fall >= 0.0 and fall < stand + FALL


## Height of the open neck or waist, for the blood fountain to follow.
func stump_h() -> float:
	if not performing():
		return 5.0
	var k := clampf((fall - stand) / FALL, 0.0, 1.0)
	var sl := 0.8 * ease(clampf(fall / maxf(stand, 0.01), 0.0, 1.0), 1.6)
	var up := 15.0 - sl * 7.5 + (13.2 if style == "headless" else 0.5)
	return lerpf(up, 5.0, k)


## The toppling figure, drawn by an EntityView in the y-sorted layer.
func draw_view(ci: CanvasItem) -> void:
	if not performing():
		return
	var k := clampf((fall - stand) / FALL, 0.0, 1.0)
	var o := {"fall": k, "fall_dir": game.iso_dir(fall_a), "scale": 1.6 if kind == "B" else (1.3 if kind == "b" else 1.0)}
	if stand > 0.0:
		# on its feet a moment longer: knees buckling, swaying
		var sk := clampf(fall / stand, 0.0, 1.0)
		o["slump"] = 0.8 * ease(sk, 1.6)
		o["recoil"] = game.iso_dir(fall_a) * 0.6 * (1.0 - sk)
		o["headless"] = style == "headless"
		o["legs_only"] = style == "legs"
		if style == "legs" and fall < stand * 0.6:
			o["move"] = game.iso_dir(fall_a) * 0.35       # the legs take a step on their own
	if blown:
		o["flail"] = 1.0 - k * 0.3
		o["lift"] = sin(k * PI) * 7.0
	if fall < 0.05:
		o["body"] = Color(1, 1, 1)                          # the impact frame: a white flash
	if kind == "d":
		Art.hound(ci, game.iso_dir(fall_a + PI), 0.0, o)
	else:
		Art.figure(ci, game.iso_dir(fall_a + PI), fall * 14.0 if style == "legs" else 0.0, kind, o)


func _physics_process(delta: float) -> void:
	prev_pos = position
	if performing():
		fall += delta * game.ts
		if fall >= stand + FALL:
			queue_redraw()
			game.dust(position + Vector2.from_angle(fall_a) * 14.0, Vector2.ZERO, 6)
			Sfx.play("thud", -8.0)
	if vel.length() < 5.0:
		if not settled:
			settled = true
			game.dust(position, Vector2.ZERO, 5)
			queue_redraw()
		return
	var dt := delta * game.ts
	a += spin * dt
	spin *= maxf(0.0, 1.0 - 5.0 * dt)
	queue_redraw()
	var np := position + vel * dt
	if game.is_wall(np):
		vel *= -0.2
	else:
		if randf() < 0.5:
			game.decals.add(position, randf_range(3.0, 6.0), Color("#99102f"))
		position = np
	vel *= maxf(0.0, 1.0 - 6.0 * dt)


func _draw() -> void:
	if performing():
		return
	var tb := Tris.new()
	Art.corpse(tb, Vector2.ZERO, a, kind, style)
	tb.commit(self)
