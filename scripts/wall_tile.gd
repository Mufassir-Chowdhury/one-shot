class_name WallTile
extends Node2D
## One wall block, extruded in isometric space. Lives in the y-sorted layer so
## characters walk in front of and behind it correctly.

var game: Game
var c := 0
var r := 0
var h := 22.0
var pal: Array = []
var open_n := false
var open_e := false
var open_s := false
var open_w := false
var lights := false
var door := false      # a closed door: kick it in
var horiz := true      # door lies along x (blocks a north-south passage)


func _draw() -> void:
	var T := Game.T
	var o := position
	var A := game.iso(Vector2(c * T, r * T)) - o
	var B := game.iso(Vector2((c + 1) * T, r * T)) - o
	var C := game.iso(Vector2((c + 1) * T, (r + 1) * T)) - o
	var D := game.iso(Vector2(c * T, (r + 1) * T)) - o
	var U := Vector2(0, -h)
	var body := Color(pal[4])
	var n1 := Color(pal[2])
	var n2 := Color(pal[3])
	if door:
		_draw_door(A, B, C, D, U, n1, n2)
		return
	if open_e:
		draw_colored_polygon(PackedVector2Array([B, C, C + U, B + U]), body.lightened(0.06))
		Art.glow_line(self, B, C, Color(n1, 0.45), 1.0)
		if lights:
			Art.glow_line(self, B.lerp(C, 0.2) + U * 0.5, B.lerp(C, 0.8) + U * 0.5, Color(n2, 0.8), 1.2)
	if open_s:
		draw_colored_polygon(PackedVector2Array([D, C, C + U, D + U]), body.darkened(0.25))
		Art.glow_line(self, D, C, Color(n1, 0.45), 1.0)
		if lights:
			Art.glow_line(self, D.lerp(C, 0.2) + U * 0.5, D.lerp(C, 0.8) + U * 0.5, Color(n2, 0.8), 1.2)
	draw_colored_polygon(PackedVector2Array([A + U, B + U, C + U, D + U]), body.darkened(0.15))
	if open_n:
		Art.glow_line(self, A + U, B + U, n1, 1.4)
	if open_e:
		Art.glow_line(self, B + U, C + U, n1, 1.4)
	if open_s:
		Art.glow_line(self, C + U, D + U, n1, 1.4)
	if open_w:
		Art.glow_line(self, D + U, A + U, n1, 1.4)
	if open_e and open_s:
		Art.glow_line(self, C, C + U, Color(n1, 0.8), 1.2)


## A heavy metal door, shorter than the walls, with a lit frame and handle.
func _draw_door(A: Vector2, B: Vector2, C: Vector2, D: Vector2, U: Vector2, n1: Color, n2: Color) -> void:
	var slab := Color("#2a2230")
	var inset := 0.46
	# the door is a thin slab across the middle of the tile
	var p0: Vector2
	var p1: Vector2
	var q0: Vector2
	var q1: Vector2
	if horiz:
		p0 = A.lerp(D, 0.5 - inset * 0.5)
		p1 = B.lerp(C, 0.5 - inset * 0.5)
		q0 = A.lerp(D, 0.5 + inset * 0.5)
		q1 = B.lerp(C, 0.5 + inset * 0.5)
	else:
		p0 = A.lerp(B, 0.5 - inset * 0.5)
		p1 = D.lerp(C, 0.5 - inset * 0.5)
		q0 = A.lerp(B, 0.5 + inset * 0.5)
		q1 = D.lerp(C, 0.5 + inset * 0.5)
	if horiz:
		draw_colored_polygon(PackedVector2Array([q0, q1, q1 + U, q0 + U]), slab.lightened(0.05))
		Art.glow_line(self, q0 + U * 0.5, q1 + U * 0.5, Color(n2, 0.7), 1.0)
		var hd := q0.lerp(q1, 0.8) + U * 0.45
		Art.glow_dot(self, hd, 1.6, n2)
	draw_colored_polygon(PackedVector2Array([p0 + U, p1 + U, q1 + U, q0 + U]), slab.lightened(0.2))
	Art.glow_line(self, p0 + U, p1 + U, n1, 1.2)
	Art.glow_line(self, q0 + U, q1 + U, n1, 1.2)
	if not horiz:
		Art.glow_dot(self, (p0 + q1) * 0.5 + U, 1.6, n2)
	# hazard stripes on top
	for i in 4:
		var k := (i + 0.5) / 4.0
		var a0 := p0.lerp(p1, k) + U
		var a1 := q0.lerp(q1, k) + U
		draw_line(a0, a1, Color("#ffb000", 0.5), 1.0, true)
