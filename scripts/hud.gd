class_name Hud
extends Control
## Screen-space UI: top bar, ammo, hints, crosshair, title / intro / death / results.

var game: Game


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _txt(s: String, pos: Vector2, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, f: Font = Art.FONT) -> void:
	draw_string_outline(f, pos, s, align, width, size, maxi(4, size / 5), Color(0, 0, 0, 0.85))
	draw_string(f, pos, s, align, width, size, col)


func _center(s: String, y: float, size: int, col: Color, f: Font = Art.FONT) -> void:
	_txt(s, Vector2(0, y), size, col, HORIZONTAL_ALIGNMENT_CENTER, Game.W, f)


static func fmt(t: float) -> String:
	var m := int(t / 60.0)
	return "%d:%04.1f" % [m, t - m * 60.0]


func _draw() -> void:
	var g := game
	var t := Time.get_ticks_msec() / 1000.0
	if g.state != Game.S.TITLE:
		_bar(g, t)
	if g.state == Game.S.PLAY or g.state == Game.S.INTRO or g.state == Game.S.DEAD:
		_cross(g)
	if g.flash > 0.0:
		draw_rect(Rect2(0, 0, Game.W, Game.H), Color(1, 0.16, 0.31, g.flash * 0.35))
	match g.state:
		Game.S.TITLE:
			_title(g, t)
		Game.S.INTRO:
			draw_rect(Rect2(0, Game.H / 2.0 - 90, Game.W, 170), Color(0, 0, 0, 0.66))
			_center("ROOM %d OF %d" % [g.lvl + 1, Levels.DATA.size()], Game.H / 2.0 - 52, 18, Art.CYAN)
			_center(String(Levels.DATA[g.lvl]["name"]).to_upper(), Game.H / 2.0 + 10, 52, Color.WHITE, Art.TITLE)
			_center(Levels.DATA[g.lvl]["hint"], Game.H / 2.0 + 52, 17, Art.BULLET)
		Game.S.DEAD:
			draw_rect(Rect2(0, Game.H / 2.0 - 70, Game.W, 130), Color(0.23, 0, 0.06, 0.66))
			_center("DEAD", Game.H / 2.0 + 10, 64, Art.PINK, Art.TITLE)
			_center("R, click or (Y) to retry the room", Game.H / 2.0 + 44, 18, Color.WHITE)
		Game.S.END:
			_end(g)


func _bar(g: Game, t: float) -> void:
	draw_rect(Rect2(0, 0, Game.W, 26), Color(0, 0, 0, 0.63))
	var name := String(Levels.DATA[g.lvl]["name"]).to_upper()
	_txt("%d/%d  %s" % [g.lvl + 1, Levels.DATA.size(), name], Vector2(10, 19), 15, Color.WHITE)
	_txt("SCORE %d" % g.score, Vector2(0, 19), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W)
	_txt("%s   DEATHS %d" % [fmt(g.run_t), g.deaths], Vector2(0, 19), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, Game.W - 10)

	var has := g.player.has
	var y := Game.H - 40.0
	draw_rect(Rect2(6, y - 6, 150 if has else 178, 34), Color(0, 0, 0, 0.63))
	if has:
		draw_rect(Rect2(14, y + 5, 18, 10), Art.BULLET)
		draw_circle(Vector2(32, y + 10), 5, Art.BULLET)
		draw_rect(Rect2(14, y + 5, 6, 10), Color("#c98a1c"))
	else:
		draw_rect(Rect2(14, y + 5, 22, 10), Color(1, 1, 1, 0.45), false, 2.0)
	var blink := Art.PINK if sin(t * 10.0) > 0.0 else Color.WHITE
	_txt("LOADED" if has else "EMPTY · GET IT", Vector2(46, y + 16), 15, Art.BULLET if has else blink)
	_txt("AIM ASSIST " + ("ON" if g.aim_assist else "OFF") + "  [TAB]", Vector2(0, Game.H - 10), 12, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_RIGHT, Game.W - 10)

	var hint: String = Levels.DATA[g.lvl]["hint"]
	if g.state == Game.S.PLAY and g.lvl_t < 7.0 and hint != "":
		var al := minf(1.0, 7.0 - g.lvl_t)
		var w := Art.FONT.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 30.0
		draw_rect(Rect2(Game.W / 2.0 - w / 2.0, Game.H - 82, w, 28), Color(0, 0, 0, 0.7 * al))
		_txt(hint, Vector2(0, Game.H - 63), 15, Color(1, 1, 1, al), HORIZONTAL_ALIGNMENT_CENTER, Game.W)
	if g.cleared and g.state == Game.S.PLAY:
		var c := Art.CYAN if sin(t * 8.0) > 0.0 else Color.WHITE
		_center("ROOM CLEAR · REACH THE EXIT" if has else "ROOM CLEAR · PICK UP YOUR BULLET", 50, 16, c)


func _cross(g: Game) -> void:
	var m: Vector2
	if g.using_pad:
		m = g.player.position + Vector2.from_angle(g.player.aim) * 110.0
	else:
		m = get_local_mouse_position()
	var c := Art.BULLET if g.player.has else Art.PINK
	if g.assist_target and is_instance_valid(g.assist_target):
		c = Art.CYAN
	draw_arc(m, 9, 0, TAU, 20, c, 2.0)
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(m + d * 5.0, m + d * 15.0, c, 2.0)


func _title(g: Game, t: float) -> void:
	draw_rect(Rect2(0, 0, Game.W, Game.H), Color(0.08, 0.02, 0.11, 0.82))
	for i in 9:
		var y := fmod(i * 60.0 + t * 40.0, Game.H + 60.0) - 60.0
		draw_rect(Rect2(0, y, Game.W, 30), Color(1, 0.25, 0.56, 0.13) if i % 2 else Color(0.18, 0.89, 0.9, 0.1))
	_center("ONE SHOT", 170, 84, Art.PINK, Art.TITLE)
	_center("One round. Fire it. Go get it back. Eight rooms, about five minutes.", 214, 19, Color("#fbe9ff"))
	if not g.best.is_empty():
		_center("Best: %d pts · %s · %d deaths" % [int(g.best["score"]), fmt(float(g.best["time"])), int(g.best["deaths"])], 246, 16, Art.CYAN)
	_center("Keyboard + mouse:  WASD move · aim with mouse · click fire · Space/Shift/right-click dash · R restart · Tab aim assist · M music", 300, 13, Color(1, 1, 1, 0.75))
	_center("Gamepad:  left stick move · right stick aim · RT/RB fire · A/LB dash · Y restart · Back aim assist", 322, 13, Color(1, 1, 1, 0.75))
	_center("Guards only hear what's close. Stay out of their sight cones.", 350, 14, Color(1, 1, 1, 0.75))
	if sin(t * 5.0) > -0.3:
		_center("CLICK OR PRESS START", 420, 24, Art.BULLET, Art.TITLE)


func _end(g: Game) -> void:
	var e := g.end_info
	draw_rect(Rect2(0, 0, Game.W, Game.H), Color(0.08, 0.02, 0.11, 0.92))
	_center("CLEAN", 120, 72, Art.CYAN, Art.TITLE)
	var grade: String = e["grade"]
	_center(grade, 250, 110, Color("#ffd23d") if grade == "S" else Art.PINK, Art.TITLE)
	_center("Score %d   ·   Time %s   ·   Deaths %d" % [int(e["score"]), fmt(float(e["time"])), int(e["deaths"])], 300, 22, Color.WHITE)
	var prev: Dictionary = e["prev"]
	if e["is_best"]:
		_center("New best run", 336, 18, Art.BULLET)
	elif not prev.is_empty():
		_center("Best run: %d pts · %s" % [int(prev["score"]), fmt(float(prev["time"]))], 336, 18, Art.BULLET)
	_center("S: under 4:00 with 3 deaths or fewer · A: under 5:30 with 8 or fewer", 372, 15, Color("#c9a9d4"))
	if g.st > 1.2:
		_center("Click or press Start to run it again", 430, 20, Color.WHITE)
