class_name EnemyBullet
extends Node2D

var game: Game
var vel := Vector2.ZERO


func _ready() -> void:
	z_index = 12


func _physics_process(delta: float) -> void:
	queue_redraw()
	if game.state != Game.S.PLAY:
		return
	var dt := delta * game.ts
	var p := game.player
	for i in 3:
		position += vel * dt / 3.0
		if game.is_wall(position):
			game.burst(position, Color("#ff7a7a"), 5, 120.0, 0.2, 2.0)
			queue_free()
			return
		if p.alive and p.dash_t <= 0.0 and position.distance_to(p.position) < p.r + 3.0:
			queue_free()
			game.player_die()
			return


func _draw() -> void:
	draw_line(Vector2.ZERO, -vel * 0.03, Color(1, 0.18, 0.33, 0.4), 3.0)
	draw_circle(Vector2.ZERO, 4.0, Color("#ff2e55"))
