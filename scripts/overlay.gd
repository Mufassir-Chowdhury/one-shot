class_name Overlay
extends Node2D
## World-space UI: exit marker, aim-assist bracket, floating score text.

var game: Game


func _ready() -> void:
	z_index = 40


func _draw() -> void:
	var g := game
	var t := Time.get_ticks_msec() / 1000.0
	if g.cleared:
		var p := 0.5 + 0.5 * sin(t * 6.0)
		var ready := g.player.has
		var rect := Rect2(g.exit_pos - Vector2(16, 16), Vector2(32, 32))
		draw_rect(rect, Color(Art.CYAN, 0.35 + p * 0.4) if ready else Color(1, 1, 1, 0.15))
		draw_rect(rect, Art.CYAN if ready else Color(1, 1, 1, 0.35), false, 2.0)
		draw_string(Art.FONT, g.exit_pos + Vector2(-16, 4), "EXIT", HORIZONTAL_ALIGNMENT_CENTER, 32, 11, Color.WHITE if ready else Color(1, 1, 1, 0.55))

	var tgt := g.assist_target
	if tgt and is_instance_valid(tgt) and g.state == Game.S.PLAY:
		var c := tgt.position
		var s := tgt.r + 8.0 + sin(t * 10.0) * 1.5
		var L := 7.0
		var col := Color(Art.CYAN, 0.9)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var k := c + Vector2(sx * s, sy * s)
				draw_line(k, k - Vector2(sx * L, 0), col, 2.0)
				draw_line(k, k - Vector2(0, sy * L), col, 2.0)

	for p in g.pops:
		var al: float = 1.0 - p["t"]
		var at: Vector2 = p["p"] - Vector2(60, p["t"] * 28.0)
		draw_string_outline(Art.FONT, at, p["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, 15, 4, Color(0, 0, 0, 0.8 * al))
		draw_string(Art.FONT, at, p["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, 15, Color(p["c"], al))
