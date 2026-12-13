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
	draw_colored_polygon(PackedVector2Array([A + U, B + U, C + U, D + U]), body.lightened(0.16))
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
