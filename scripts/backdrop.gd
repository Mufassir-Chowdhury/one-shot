class_name Backdrop
extends Node2D
## What's outside the room: wet rooftop and the dark city below, lit only by
## a few distant windows. Kept quiet so the room is the subject.

var th: Dictionary = {}


func _ready() -> void:
	z_index = -30
	light_mask = 0     # outside the room: lamps needn't be shaded here


func setup(theme: Dictionary) -> void:
	th = theme
	queue_redraw()


func _draw() -> void:
	if th.is_empty():
		return
	var W := float(Game.W)
	var H := float(Game.H)
	var base := Color(th["exterior"])
	draw_rect(Rect2(-60, -60, W + 120, H + 120), base)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(th["accent"])
	# roof gravel speckle
	for i in 900:
		var p := Vector2(rng.randf_range(-40, W + 40), rng.randf_range(-40, H + 40))
		draw_rect(Rect2(p, Vector2(2, 2)), Color(1, 1, 1, rng.randf_range(0.01, 0.04)))
	# puddles catching the light
	for i in 10:
		var p := Vector2(rng.randf_range(0, W), rng.randf_range(0, H))
		Art.ellipse(self, p, rng.randf_range(14, 40), rng.randf_range(4, 10), Color(Color(th["light"][0]), 0.035))
	# distant lit windows along the screen edges
	var lc := Color(th["light"][0])
	for i in 50:
		var edge := rng.randi() % 4
		var p: Vector2
		match edge:
			0: p = Vector2(rng.randf_range(0, W), rng.randf_range(-20, 20))
			1: p = Vector2(rng.randf_range(0, W), rng.randf_range(H - 20, H + 20))
			2: p = Vector2(rng.randf_range(-20, 24), rng.randf_range(0, H))
			_: p = Vector2(rng.randf_range(W - 24, W + 20), rng.randf_range(0, H))
		draw_rect(Rect2(p, Vector2(3, 4)), Color(lc, rng.randf_range(0.08, 0.3)))
