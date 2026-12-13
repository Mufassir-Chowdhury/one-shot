class_name EnemyBullet
extends Node2D

var game: Game
var vel := Vector2.ZERO
var shooter: Node = null
var friendly := false   # batted back by a parry: now it hunts guards


func _ready() -> void:
	add_to_group("enemy_bullets")


func _physics_process(delta: float) -> void:
	if game.state != Game.S.PLAY:
		return
	var dt := delta * game.ts
	var p := game.player
	for i in 3:
		position += vel * dt / 3.0
		if game.is_wall(position):
			game.burst(position, Color("#ffcf8a") if friendly else Color("#ff7a7a"), 5, 120.0, 0.2, 2.0)
			queue_free()
			return
		if friendly:
			for e in game.enemies:
				if is_instance_valid(e) and position.distance_to(e.position) < e.r + 4.0:
					queue_free()
					game.deflect_hit(e, vel.angle())
					return
		elif p.alive and p.dash_t <= 0.0 and position.distance_to(p.position) < p.r + 3.0:
			queue_free()
			game.player_die()
			return
