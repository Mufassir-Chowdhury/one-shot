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
var fall := -1.0       # 0..FALL while the standing figure topples; < 0 = no fall
var fall_a := 0.0
var prev_pos := Vector2.ZERO
const FALL := 0.32


func _ready() -> void:
	z_index = 2
	prev_pos = position


## Whole bodies topple over as a standing figure first, then lie down.
func begin_fall() -> void:
	if style == "" or style == "blowback" or style == "wallsmash":
		fall = 0.0
		fall_a = a
		game.add_view(self)


## The toppling figure, drawn by an EntityView in the y-sorted layer.
func draw_view(ci: CanvasItem) -> void:
	if fall < 0.0 or fall >= FALL:
		return
	var o := {"fall": fall / FALL, "fall_dir": game.iso_dir(fall_a), "scale": 1.6 if kind == "B" else (1.3 if kind == "b" else 1.0)}
	if kind == "d":
		Art.hound(ci, game.iso_dir(fall_a + PI), 0.0, o)
	else:
		Art.figure(ci, game.iso_dir(fall_a + PI), 0.0, kind, o)


func _physics_process(delta: float) -> void:
	prev_pos = position
	if fall >= 0.0 and fall < FALL:
		fall += delta * game.ts
		if fall >= FALL:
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
	if fall >= 0.0 and fall < FALL:
		return
	var tb := Tris.new()
	Art.corpse(tb, Vector2.ZERO, a, kind, style)
	tb.commit(self)
