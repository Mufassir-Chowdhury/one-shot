class_name EntityView
extends Node2D
## Visual stand-in for a simulated character, positioned in isometric screen
## space and depth-sorted by its parent's y-sort. The character draws itself
## through draw_view(). Positions are blended between physics ticks.

var game: Game
var ent: Node2D


func _process(_delta: float) -> void:
	if not is_instance_valid(ent):
		queue_free()
		return
	var f := Engine.get_physics_interpolation_fraction()
	var prev: Vector2 = ent.get("prev_pos")
	position = game.iso(prev.lerp(ent.position, f))
	queue_redraw()


func _draw() -> void:
	if is_instance_valid(ent):
		ent.draw_view(self)
