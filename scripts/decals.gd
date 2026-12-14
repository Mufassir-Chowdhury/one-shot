class_name Decals
extends Node2D
## Blood that stays on the floor for the rest of the room.

## Everything that ever landed, kept as one growing triangle mesh: a new
## splat is appended once instead of the whole floor of blood being redrawn,
## and it all goes to the GPU as a single draw call however much piles up.
var mesh := Tris.new()
const SOFT_CAP := 30000


func _ready() -> void:
	z_index = 1
	mesh.cache_idx = false


func add(p: Vector2, rad: float, c: Color) -> void:
	# a floor already soaked doesn't need every new droplet
	if mesh.pts.size() > SOFT_CAP and rad < 3.5 and randf() < 0.8:
		return
	# blood isn't a disc: a ragged, slightly stretched blot, darker and more
	# viscous than the spray in the air, with a wet sheen on the bigger pools
	var n := clampi(int(rad * 1.6), 7, 18)
	var stretch := randf_range(1.0, 1.45)
	var rot := randf() * TAU
	var pts := PackedVector2Array()
	var ph := randf() * TAU
	for i in n:
		var t := TAU * i / n
		var rr := rad * (0.82 + 0.22 * sin(t * 3.0 + ph) + randf_range(-0.08, 0.12))
		pts.append(p + Vector2(cos(t) * rr * stretch, sin(t) * rr).rotated(rot))
	var deep := c.darkened(0.28)
	deep.s = minf(1.0, deep.s * 1.05)
	mesh.draw_colored_polygon(pts, deep)
	if rad > 5.0:
		mesh.fan(Tris.ellipse(p + Vector2(-0.25, -0.3) * rad, rad * 0.32, rad * 0.16, 8), Color(1, 0.75, 0.75, 0.12))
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
	mesh.draw_set_transform(b["p"], b["rot"])
	Art.part(mesh, b["part"], b["kind"])
	mesh.draw_set_transform(Vector2.ZERO)
	queue_redraw()


func _draw() -> void:
	if not mesh.idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), mesh.idx, mesh.pts, mesh.cols)
