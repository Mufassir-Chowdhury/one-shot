class_name Backdrop
extends Node2D
## Night city behind the room: gradient sky, skyline with lit windows, haze.

var pal: Array = []


func _ready() -> void:
	z_index = -30


func setup(p: Array) -> void:
	pal = p
	queue_redraw()


func _draw() -> void:
	if pal.is_empty():
		return
	var n1 := Color(pal[2])
	var n2 := Color(pal[3])
	var W := float(Game.W)
	var H := float(Game.H)
	var top := Color("#07040e")
	var bottom := Color(pal[4]).darkened(0.35)
	var bands := 24
	for i in bands:
		var k := float(i) / bands
		draw_rect(Rect2(-40, -40 + k * (H + 80), W + 80, (H + 80) / bands + 1), top.lerp(bottom, k))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(pal[2])
	# two rows of towers, far (dim) then near
	for layer in 2:
		var x := -40.0
		var base := H * (0.62 if layer == 0 else 0.78)
		var shade := Color("#100a1c") if layer == 0 else Color("#0a0612")
		while x < W + 40:
			var w := rng.randf_range(26, 70)
			var ht := rng.randf_range(80, 260) * (0.8 if layer == 0 else 1.0)
			var r := Rect2(x, base - ht, w, ht + H)
			draw_rect(r, shade)
			var lit := n1 if rng.randf() < 0.5 else n2
			for wy in range(int(base - ht + 8), int(base), 9):
				for wx in range(int(x + 4), int(x + w - 4), 7):
					if rng.randf() < 0.18:
						draw_rect(Rect2(wx, wy, 3, 4), Color(lit, rng.randf_range(0.15, 0.55) * (0.6 if layer == 0 else 1.0)))
			if rng.randf() < 0.25:
				Art.glow_line(self, Vector2(x + 3, base - ht + 4), Vector2(x + w - 3, base - ht + 4), Color(lit, 0.7), 1.2)
			x += w + rng.randf_range(2, 14)
	draw_rect(Rect2(-40, H * 0.5, W + 80, H), Color(n1, 0.05))
