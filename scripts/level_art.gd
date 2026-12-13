class_name LevelArt
extends Node2D
## Floor checkerboard and extruded walls, drawn once per room.

var grid: Array = []
var pal: Array = []


func _ready() -> void:
	z_index = -10


func setup(g: Array, p: Array) -> void:
	grid = g
	pal = p
	queue_redraw()


func _wall(r: int, c: int) -> bool:
	return grid[r][c] == 1


func _draw() -> void:
	if grid.is_empty():
		return
	var T := Game.T
	var fa := Color(pal[0])
	var fb := Color(pal[1])
	var top := Color(pal[2])
	var side := Color(pal[3])
	draw_rect(Rect2(0, 0, Game.W, Game.H), Color.BLACK)
	for r in Game.ROWS:
		for c in Game.COLS:
			if _wall(r, c):
				continue
			draw_rect(Rect2(c * T, r * T, T, T), fa if (r + c) % 2 else fb)
			draw_rect(Rect2(c * T, r * T, T, 1), Color(0, 0, 0, 0.13))
			draw_rect(Rect2(c * T, r * T, 1, T), Color(0, 0, 0, 0.13))
	for r in Game.ROWS:
		for c in Game.COLS:
			if _wall(r, c):
				draw_rect(Rect2(c * T + 7, r * T + 7, T, T), Color(0, 0, 0, 0.42))
	for r in Game.ROWS:
		for c in Game.COLS:
			if _wall(r, c):
				draw_rect(Rect2(c * T, r * T, T, T), side)
	for r in Game.ROWS:
		for c in Game.COLS:
			if _wall(r, c):
				draw_rect(Rect2(c * T, r * T - 6, T, T), top)
				if not (r > 0 and _wall(r - 1, c)):
					draw_rect(Rect2(c * T, r * T - 6, T, 3), Color(1, 1, 1, 0.19))
