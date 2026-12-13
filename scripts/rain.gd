class_name Rain
extends Node2D
## Light screen-space rain.

var drops: Array = []


func _ready() -> void:
	z_index = 25
	for i in 90:
		drops.append(Vector3(randf() * Game.W, randf() * Game.H, randf_range(0.5, 1.0)))


func _process(delta: float) -> void:
	for i in drops.size():
		var d: Vector3 = drops[i]
		d.y += 520.0 * d.z * delta
		d.x -= 90.0 * d.z * delta
		if d.y > Game.H:
			d = Vector3(randf() * (Game.W + 100), -10, randf_range(0.5, 1.0))
		drops[i] = d
	queue_redraw()


func _draw() -> void:
	for d in drops:
		draw_line(Vector2(d.x, d.y), Vector2(d.x + 4.0 * d.z, d.y - 14.0 * d.z), Color(0.7, 0.85, 1.0, 0.12 * d.z), 1.0)
