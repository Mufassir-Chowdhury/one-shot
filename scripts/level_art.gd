class_name LevelArt
extends Node2D
## Floor of the room. Lives inside the isometric layer, so it draws in world
## coordinates and the layer's transform turns squares into diamonds.

var grid: Array = []
var pal: Array = []


func setup(g: Array, p: Array) -> void:
	grid = g
	pal = p
	queue_redraw()


func _draw() -> void:
	if grid.is_empty():
		return
	var T := Game.T
	var fa := Color(pal[0])
	var fb := Color(pal[1])
	var n1 := Color(pal[2])
	var n2 := Color(pal[3])
	for r in Game.ROWS:
		for c in Game.COLS:
			if grid[r][c] == 1:
				continue
			var rect := Rect2(c * T, r * T, T, T)
			draw_rect(rect, fa if (r + c) % 2 else fb)
			var h := (c * 73856093) ^ (r * 19349663)
			if h % 11 == 0:
				draw_rect(rect.grow(-5), Color(n2, 0.07))
				draw_rect(rect.grow(-5), Color(n2, 0.35), false, 1.5)
			elif h % 17 == 3:
				for k in 4:
					var x0 := c * T + k * 8.0
					draw_line(Vector2(x0, r * T + T), Vector2(x0 + 8, r * T), Color(n1, 0.12), 3.0)
	for r in Game.ROWS + 1:
		draw_line(Vector2(0, r * T), Vector2(Game.W, r * T), Color(n1, 0.13), 1.2)
	for c in Game.COLS + 1:
		draw_line(Vector2(c * T, 0), Vector2(c * T, Game.H), Color(n1, 0.13), 1.2)
