class_name Decals
extends Node2D
## Blood that stays on the floor for the rest of the room.

var marks: Array = []
var parts: Array = []      # severed pieces that came to rest: [pos, part, kind, rot]


func _ready() -> void:
	z_index = 1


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


func splat_small(p: Vector2) -> void:
	add(p, randf_range(5.0, 8.0), Color("#7a0b26"))
	for i in 5:
		add(p + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 14.0), randf_range(1.5, 3.5), Art.BLOOD)


func add_part(b: Dictionary) -> void:
	add(b["p"], randf_range(5.0, 8.0), Color("#7a0b26"))
	parts.append([b["p"], b["part"], b["kind"], b["rot"]])
	queue_redraw()


func _draw() -> void:
	for m in marks:
		draw_circle(m[0], m[1], m[2])
	for pt in parts:
		draw_set_transform(pt[0], pt[3], Vector2.ONE)
		Art.part(self, pt[1], pt[2])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
