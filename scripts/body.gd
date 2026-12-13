class_name Body
extends Node2D
## A dropped enemy. Slides, bleeds, and gets noticed by other guards.

var game: Game
var kind := "g"
var a := 0.0
var suit := Color.WHITE
var vel := Vector2.ZERO


func _ready() -> void:
	z_index = -1


func _physics_process(delta: float) -> void:
	if vel.length() < 5.0:
		return
	var dt := delta * game.ts
	var np := position + vel * dt
	if game.is_wall(np):
		vel *= -0.2
	else:
		if randf() < 0.5:
			game.decals.add(position, randf_range(3.0, 6.0), Color("#99102f"))
		position = np
	vel *= maxf(0.0, 1.0 - 6.0 * dt)


func _draw() -> void:
	Art.corpse(self, Vector2.ZERO, a, kind, suit)
