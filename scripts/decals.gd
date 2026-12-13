class_name Decals
extends Node2D
## Blood that stays on the floor for the rest of the room.

var marks: Array = []


func _ready() -> void:
	z_index = -5


func add(p: Vector2, rad: float, c: Color) -> void:
	marks.append([p, rad, c])
	queue_redraw()


func splat(p: Vector2, dir: float, n: int) -> void:
	add(p, randf_range(13.0, 18.0), Color("#7a0b26"))
	for i in n:
		var ang := dir + randf_range(-0.7, 0.7)
		var d := randf_range(6.0, 58.0)
		var c := Art.BLOOD if randf() < 0.5 else Color("#99102f")
		add(p + Vector2.from_angle(ang) * d, randf_range(2.0, 7.0) * (1.0 - d / 90.0), c)


func _draw() -> void:
	for m in marks:
		draw_circle(m[0], m[1], m[2])
