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


func _hint(g: Game) -> String:
	var h: String = Levels.DATA[g.lvl]["hint"]
	return h.replace("{fire}", g.btn("Click", "RT", "R2")).replace("{dash}", g.btn("Space", "A", "Cross")).replace("{melee}", g.btn("F or right-click", "RB", "R1")).replace("{throw}", g.btn("G", "LB", "L1"))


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
	var kc := g.killcam()
	if kc > 0.0 and g.state == Game.S.PLAY:
		# kill-cam letterbox
		var bh := 34.0 * kc
		draw_rect(Rect2(0, 0, Game.W, bh), Color(0, 0, 0, 0.92))
		draw_rect(Rect2(0, Game.H - bh, Game.W, bh), Color(0, 0, 0, 0.92))
	match g.state:
		Game.S.TITLE:
			_title(g, t)
		Game.S.INTRO:
			_intro(g, t)
		Game.S.DEAD:
			draw_rect(Rect2(0, Game.H / 2.0 - 70, Game.W, 130), Color(0.23, 0, 0.06, 0.66))
			_center("DEAD", Game.H / 2.0 + 10, 64, Art.PINK, Art.TITLE)
			_center(g.btn("Press R or click to retry the room", "Press A or Y to retry the room", "Press Cross or Triangle to retry the room"), Game.H / 2.0 + 44, 18, Color.WHITE)
		Game.S.END:
			_end(g)
		Game.S.PAUSE:
			draw_rect(Rect2(0, 0, Game.W, Game.H), Color(0.05, 0.01, 0.08, 0.75))
			_center("PAUSED", Game.H / 2.0 - 40, 64, Color.WHITE, Art.TITLE)
			_center(g.btn("Esc: resume   ·   R: restart room   ·   Q: quit to title   ·   Tab: aim assist   ·   F11: fullscreen", "Start / A: resume   ·   Y: restart room   ·   B: quit to title   ·   Back: aim assist", "Options / Cross: resume   ·   Triangle: restart room   ·   Circle: quit to title   ·   Share: aim assist"), Game.H / 2.0 + 10, 16, Color(1, 1, 1, 0.85))
			_center("Aim assist " + ("on" if g.aim_assist else "off"), Game.H / 2.0 + 40, 16, Art.CYAN)
	if g.toast_t > 0.0:
		var al := minf(1.0, g.toast_t)
		var tw := Art.FONT.get_string_size(g.toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 28.0
		draw_rect(Rect2(Game.W / 2.0 - tw / 2.0, 64, tw, 26), Color(0, 0, 0, 0.75 * al))
		_txt(g.toast_text, Vector2(0, 82), 15, Color(Art.CYAN, al), HORIZONTAL_ALIGNMENT_CENTER, Game.W)


func _bar(g: Game, t: float) -> void:
	draw_rect(Rect2(0, 0, Game.W, 26), Color(0.02, 0.01, 0.05, 0.8))
	Art.glow_line(self, Vector2(0, 26), Vector2(Game.W, 26), Color(Art.PINK, 0.8), 1.0)
	var name := String(Levels.DATA[g.lvl]["name"]).to_upper()
	_txt("%d/%d  %s" % [g.lvl + 1, Levels.DATA.size(), name], Vector2(10, 19), 15, Color.WHITE)
	_txt("SCORE %d" % g.score, Vector2(0, 19), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W)
	_txt("%s   DEATHS %d" % [fmt(g.run_t), g.deaths], Vector2(0, 19), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, Game.W - 10)
	# par clock: the time bonus drains while this counts down
	var par: float = Levels.DATA[g.lvl]["par"]
	var left := par - g.lvl_t
	var mc := Color(Game.MODES[g.mode]["col"])
	_txt(Game.MODES[g.mode]["name"], Vector2(10, 44), 12, mc)
	var blitz := g.lvl_t < par * Game.BLITZ_FRACTION
	var pc := Art.BULLET if blitz else (Art.CYAN if left > 0.0 else Color(Art.PINK, 0.8))
	var label := ("BLITZ %.1f" % (par * Game.BLITZ_FRACTION - g.lvl_t)) if blitz else ("PAR %.1f" % left if left > 0.0 else "OVER PAR")
	_txt(label, Vector2(80, 44), 12, pc)
	var pw := 120.0
	draw_rect(Rect2(160, 36, pw, 4), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(160, 36, pw * clampf(left / par, 0.0, 1.0), 4), pc)
	draw_line(Vector2(160 + pw * (1.0 - Game.BLITZ_FRACTION), 34), Vector2(160 + pw * (1.0 - Game.BLITZ_FRACTION), 42), Color(1, 1, 1, 0.6), 1.0)
	if not g.spotted and g.state == Game.S.PLAY and not g.alarm:
		_txt("UNSEEN", Vector2(290, 44), 12, Color(1, 1, 1, 0.55))

	var has := g.player.has
	var y := Game.H - 40.0
	var box := Rect2(6, y - 6, 150 if has else 178, 34)
	draw_rect(box, Color(0.02, 0.01, 0.05, 0.8))
	draw_rect(box, Color(Art.BULLET if has else Art.PINK, 0.8), false, 1.5)
	if has:
		draw_rect(Rect2(14, y + 5, 18, 10), Art.BULLET)
		draw_circle(Vector2(32, y + 10), 5, Art.BULLET)
		draw_rect(Rect2(14, y + 5, 6, 10), Color("#c98a1c"))
	else:
		draw_rect(Rect2(14, y + 5, 22, 10), Color(1, 1, 1, 0.45), false, 2.0)
	var blink := Art.PINK if sin(t * 10.0) > 0.0 else Color.WHITE
	_txt("LOADED" if has else "EMPTY · GET IT", Vector2(46, y + 16), 15, Art.BULLET if has else blink)
	# throwable slot
	var it: String = g.player.item
	var ib := Rect2(box.end.x + 8, y - 6, 150, 34)
	draw_rect(ib, Color(0.02, 0.01, 0.05, 0.8))
	if it != "":
		var ic := Color(Throwable.INFO[it]["col"])
		draw_rect(ib, Color(ic, 0.8), false, 1.5)
		_txt(Throwable.INFO[it]["name"] + "  [" + g.btn("G", "LB", "L1") + "]", Vector2(ib.position.x + 10, y + 16), 15, ic)
	else:
		draw_rect(ib, Color(1, 1, 1, 0.2), false, 1.0)
		_txt("HANDS FREE", Vector2(ib.position.x + 10, y + 16), 13, Color(1, 1, 1, 0.35))
	_txt("AIM ASSIST " + ("ON" if g.aim_assist else "OFF") + "  [" + g.btn("TAB", "BACK", "SHARE") + "]   PAUSE [" + g.btn("ESC", "START", "OPTIONS") + "]", Vector2(0, Game.H - 10), 12, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_RIGHT, Game.W - 10)

	var hint := _hint(g)
	if g.state == Game.S.PLAY and g.lvl_t < 7.0 and hint != "":
		var al := minf(1.0, 7.0 - g.lvl_t)
		var w := Art.FONT.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 30.0
		draw_rect(Rect2(Game.W / 2.0 - w / 2.0, Game.H - 82, w, 28), Color(0, 0, 0, 0.7 * al))
		_txt(hint, Vector2(0, Game.H - 63), 15, Color(1, 1, 1, al), HORIZONTAL_ALIGNMENT_CENTER, Game.W)
	_combo(g, t)
	if g.alarm and g.state == Game.S.PLAY:
		var pulse := 0.5 + 0.5 * sin(t * 10.0)
		draw_rect(Rect2(0, 26, Game.W, 4), Color(1, 0.1, 0.15, 0.6 + 0.4 * pulse))
		draw_rect(Rect2(0, Game.H - 4, Game.W, 4), Color(1, 0.1, 0.15, 0.6 + 0.4 * pulse))
		draw_rect(Rect2(0, 0, Game.W, Game.H), Color(1, 0.05, 0.1, 0.06 * pulse))
		_txt("ALARM", Vector2(0, 44), 14, Color(1, 0.2, 0.25, 0.6 + 0.4 * pulse), HORIZONTAL_ALIGNMENT_RIGHT, Game.W - 16)
	if g.cleared and g.state == Game.S.PLAY:
		var c := Art.CYAN if sin(t * 8.0) > 0.0 else Color.WHITE
		_center("ROOM CLEAR · REACH THE EXIT" if has else "ROOM CLEAR · PICK UP YOUR BULLET", 50, 16, c)


func _cross(g: Game) -> void:
	var m: Vector2
	if g.using_pad:
		m = g.iso(g.player.position + Vector2.from_angle(g.player.aim) * 110.0) - Vector2(0, Overlay.GUN_H)
	else:
		m = get_local_mouse_position()
	var c := Art.BULLET if g.player.has else Art.PINK
	if g.assist_target and is_instance_valid(g.assist_target):
		c = Art.CYAN
	draw_arc(m, 9, 0, TAU, 20, c, 2.0)
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(m + d * 5.0, m + d * 15.0, c, 2.0)


func _title(g: Game, t: float) -> void:
	draw_rect(Rect2(0, 0, Game.W, Game.H), Color(0.03, 0.028, 0.03, 0.8))
	for i in 7:
		var y := fmod(i * 80.0 + t * 30.0, Game.H + 40.0) - 20.0
		draw_rect(Rect2(0, y, Game.W, 2), Color(Art.CYAN, 0.08))
	var jit := Vector2(randf_range(-2, 2), 0) if fmod(t, 2.3) < 0.12 else Vector2.ZERO
	var tp := Vector2(0, 176)
	draw_string(Art.TITLE, tp + Vector2(5, 5), "ONE SHOT", HORIZONTAL_ALIGNMENT_CENTER, Game.W, 88, Color(0, 0, 0, 0.6))
	draw_string(Art.TITLE, tp + Vector2(3, 0) - jit, "ONE SHOT", HORIZONTAL_ALIGNMENT_CENTER, Game.W, 88, Color(Art.PINK, 0.85))
	draw_string(Art.TITLE, tp, "ONE SHOT", HORIZONTAL_ALIGNMENT_CENTER, Game.W, 88, Color.WHITE)
	Art.glow_line(self, Vector2(Game.W / 2.0 - 230, 196), Vector2(Game.W / 2.0 + 230, 196), Art.PINK, 2.0)
	_center("They issue you one round. Fire it. Go get it back.   Four chapters, fourteen rooms.", 224, 17, Color("#ece6da"))
	for i in Game.MODES.size():
		var m: Dictionary = Game.MODES[i]
		var sel := i == g.mode
		var r := Rect2(Game.W / 2.0 - 290 + i * 300, 244, 280, 70)
		var c := Color(m["col"])
		draw_rect(r, Color(c, 0.16 if sel else 0.04))
		draw_rect(r, Color(c, 1.0 if sel else 0.3), false, 2.0 if sel else 1.0)
		if sel:
			Art.glow_line(self, r.position + Vector2(0, r.size.y), r.end, c, 2.0)
		_txt(m["name"], r.position + Vector2(14, 26), 22, c if sel else Color(c, 0.55), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TITLE)
		_txt(m["line1"], r.position + Vector2(14, 46), 12, Color(1, 1, 1, 0.85 if sel else 0.45))
		_txt(m["line2"], r.position + Vector2(14, 62), 12, Color(1, 1, 1, 0.85 if sel else 0.45))
	_center(g.btn("A / D or click to choose a style", "Left / right to choose a style", "Left / right to choose a style"), 332, 12, Color(1, 1, 1, 0.55))
	if not g.best.is_empty():
		_center("Best %s: %d pts · %s · %d deaths · chain x%d" % [Game.MODES[g.mode]["name"], int(g.best["score"]), fmt(float(g.best["time"])), int(g.best["deaths"]), int(g.best.get("chain", 0))], 356, 15, Art.CYAN)
	_center("Keyboard + mouse:  WASD move · mouse aim · click fire · F/right-click melee · G/middle-click throw · Space/Shift dash · R restart · Tab aim assist · Esc pause", 384, 12, Color(1, 1, 1, 0.7))
	_center("Controller:  left stick move · right stick aim · RT fire · RB/X melee · LB throw · A/LT dash · Y restart · Start pause · Back aim assist", 402, 12, Color(1, 1, 1, 0.7))
	_center("Beat par for a time bonus, blitz under the line for more, chain kills across rooms.", 424, 13, Color(1, 1, 1, 0.75))
	var items := [["START", Game.TITLE_START]]
	if g.can_quit():
		items.append(["EXIT", Game.TITLE_EXIT])
	else:
		items[0][1] = Rect2(Game.W / 2.0 - 80, 446, 160, 40)
	for i in items.size():
		var r: Rect2 = items[i][1]
		var sel: bool = i == g.title_sel
		var c := Art.BULLET if i == 0 else Art.PINK
		draw_rect(r, Color(c, 0.18 if sel else 0.04))
		draw_rect(r, Color(c, 1.0 if sel else 0.35), false, 2.0 if sel else 1.0)
		var pulse := 1.0 if not sel else 0.75 + 0.25 * sin(t * 6.0)
		_txt(items[i][0], r.position + Vector2(0, 29), 22, Color(c, pulse if sel else 0.5), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, Art.TITLE)
	_center(g.btn("Enter to choose · W / S to switch", "A to choose · up / down to switch", "Cross to choose · up / down to switch") if g.can_quit() else g.btn("Click or press Enter", "Press A", "Press Cross"), 502, 11, Color(1, 1, 1, 0.45))


## Right-side chain meter: grows, shakes and recolours as tiers stack up.
func _combo(g: Game, t: float) -> void:
	if g.announce_t > 0.0:
		var k := g.announce_t / 1.1
		var sz := int(30 + 14 * k)
		var j := Vector2(randf_range(-3, 3), randf_range(-3, 3)) * k
		var c := Color(g.announce_col, minf(1.0, g.announce_t * 2.5))
		draw_rect(Rect2(0, 96 - sz, Game.W, sz + 34), Color(0, 0, 0, 0.35 * k))
		_txt(g.announce.get_slice(" · ", 0), Vector2(0, 96) + j, sz, c, HORIZONTAL_ALIGNMENT_CENTER, Game.W, Art.TITLE)
		_txt(g.announce.get_slice(" · ", 1).to_upper(), Vector2(0, 120), 15, c, HORIZONTAL_ALIGNMENT_CENTER, Game.W)
	if g.combo < 2:
		return
	var tr := g.tier()
	var col := Color.WHITE if tr == 0 else Color(Game.TIERS[tr - 1]["col"])
	if tr >= 6:
		col = Color.from_hsv(fmod(t * 1.5, 1.0), 0.6, 1.0)
	var x := Game.W - 16.0
	var y := 92.0
	var jit := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * tr * 0.6
	var size := 34 + tr * 5
	# the number slams in: big, tilted, then settles; the old count is
	# knocked off upward behind it
	var pk := g.combo_punch
	var slam := 1.0 + 0.7 * pk * pk
	var anchor := Vector2(x - 4.0, y - size * 0.35)
	if pk > 0.0 and g.combo_prev >= 2:
		var gp := anchor + Vector2(-10.0 * (1.0 - pk), -26.0 * (1.0 - pk))
		draw_set_transform(gp, -0.25 * (1.0 - pk), Vector2.ONE * (1.0 + 0.3 * (1.0 - pk)))
		_txt("x%d" % g.combo_prev, Vector2(-x, size * 0.35), size, Color(col, 0.45 * pk), HORIZONTAL_ALIGNMENT_RIGHT, x, Art.TITLE)
	draw_set_transform(anchor + jit, -0.12 * pk, Vector2.ONE * slam)
	_txt("x%d" % g.combo, Vector2(-x, size * 0.35), size, col.lerp(Color.WHITE, pk * 0.6), HORIZONTAL_ALIGNMENT_RIGHT, x, Art.TITLE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var name: String = Game.TIERS[tr - 1]["name"] if tr > 0 else "CHAIN"
	# tier name sweeps in from the right with a hard underline
	var sweep := ease(1.0 - pk, 0.3)
	_txt(name, Vector2(-36.0 * (1.0 - sweep), y + 20), 14, Color(col, sweep), HORIZONTAL_ALIGNMENT_RIGHT, x)
	draw_rect(Rect2(x - 90.0 * sweep, y + 23, 90.0 * sweep, 2), Color(col, 0.8))
	var k := clampf(g.combo_t / Game.COMBO_WINDOW, 0.0, 1.0)
	var w := 130.0
	draw_rect(Rect2(x - w, y + 28, w, 5), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(x - w * k, y + 28, w * k, 5), col if k > 0.3 or sin(t * 20.0) > 0.0 else Art.PINK)
	_txt("%d pts" % g.combo_pts, Vector2(0, y + 48), 13, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, x)
	# next tier preview
	if tr < Game.TIERS.size():
		var nt: Dictionary = Game.TIERS[tr]
		_txt("%d more: %s" % [int(nt["at"]) - g.combo, String(nt["perk"]).to_lower()], Vector2(0, y + 64), 12, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_RIGHT, x)


## Breakdown of the room just cleared, shown under the next room's intro.
## Room card: chapter title when one opens, the room, the tip, last room's
## report, and the radio traffic that sets up the job.
func _intro(g: Game, t: float) -> void:
	var data: Dictionary = Levels.DATA[g.lvl]
	var ch: Dictionary = data.get("chapter", {})
	var name := String(data["name"]).to_upper()
	if not ch.is_empty():
		draw_rect(Rect2(0, 48, Game.W, 164), Color(0, 0, 0, 0.72))
		draw_line(Vector2(Game.W / 2.0 - 120, 88), Vector2(Game.W / 2.0 + 120, 88), Color(Art.PINK, 0.8), 2.0)
		_center(String(ch["num"]), 80, 15, Art.PINK)
		_center(String(ch["title"]), 128, 44, Color.WHITE, Art.TITLE)
		_center(String(ch["sub"]), 148, 14, Color(1, 1, 1, 0.7))
		_center("ROOM %d OF %d  ·  %s" % [g.lvl + 1, Levels.DATA.size(), name], 174, 15, Art.CYAN)
		_center(_hint(g), 200, 14, Art.BULLET)
	else:
		draw_rect(Rect2(0, 58, Game.W, 150), Color(0, 0, 0, 0.66))
		_center("ROOM %d OF %d" % [g.lvl + 1, Levels.DATA.size()], 90, 16, Art.CYAN)
		_center(name, 142, 48, Color.WHITE, Art.TITLE)
		_center(_hint(g), 180, 14, Art.BULLET)
	if not g.report.is_empty() and g.lvl > 0:
		_report(g, 244.0)
	if g.radio_i < g.radio.size():
		_radio(g, t)


## Radio box: who's talking, and the line typing out.
func _radio(g: Game, t: float) -> void:
	var who: String = g.radio[g.radio_i][0]
	var line: String = g.radio[g.radio_i][1]
	var shown := line.substr(0, int(g.radio_c))
	var r := Rect2(Game.W / 2.0 - 330, Game.H - 146, 660, 80)
	draw_rect(r, Color(0.03, 0.03, 0.035, 0.88))
	var col := Color(Levels.SPEAKERS.get(who, "#ffffff"))
	draw_rect(Rect2(r.position, Vector2(3, r.size.y)), col)
	# a little signal meter that twitches while the line is coming in
	for i in 5:
		var hh := 3.0 + (absf(sin(t * 17.0 + i * 1.7)) * 9.0 if g.radio_c < line.length() else 2.0)
		draw_rect(Rect2(r.position + Vector2(r.size.x - 50 + i * 7, 22 - hh), Vector2(4, hh)), Color(col, 0.7))
	_txt(who, r.position + Vector2(16, 22), 14, col)
	draw_multiline_string(Art.FONT, r.position + Vector2(16, 44), shown, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 32, 16, 3, Color(1, 1, 1, 0.92))
	var hint := g.btn("Click: next   ·   Esc: skip", "A: next   ·   Start: skip", "Cross: next   ·   Options: skip")
	_txt(hint, r.position + Vector2(0, r.size.y + 14), 11, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x)


func _report(g: Game, y0 := -1.0) -> void:
	var lines: Array = g.report["lines"]
	var y := y0 if y0 >= 0.0 else Game.H / 2.0 + 98.0
	var h := 26.0 + lines.size() * 18.0
	var x0 := Game.W / 2.0 - 170.0
	draw_rect(Rect2(x0, y - 18, 340, h + 8), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(x0, y - 18, 340, h + 8), Color(Art.CYAN, 0.4), false, 1.0)
	_txt(String(g.report["name"]) + " CLEARED", Vector2(x0 + 12, y), 13, Art.CYAN)
	_txt("+%d" % int(g.report["total"]), Vector2(x0, y), 13, Art.BULLET, HORIZONTAL_ALIGNMENT_RIGHT, 328)
	for i in lines.size():
		var ln: Array = lines[i]
		var ly := y + 20 + i * 18
		var lbl := String(ln[0])
		var hot: bool = lbl == "BLITZ" or lbl == "UNSEEN" or lbl.begins_with("CHAIN")
		_txt(ln[0], Vector2(x0 + 12, ly), 13, Art.BULLET if hot else Color(1, 1, 1, 0.8))
		if int(ln[1]) >= 0:
			_txt("+%d" % int(ln[1]), Vector2(x0, ly), 13, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, 328)


func _end(g: Game) -> void:
	var e := g.end_info
	draw_rect(Rect2(0, 0, Game.W, Game.H), Color(0.035, 0.03, 0.03, 0.94))
	# epilogue types out first, one line after another
	var typed := g.st * 42.0
	for i in Levels.ENDING.size():
		var ln: String = Levels.ENDING[i]
		var n := clampi(int(typed), 0, ln.length())
		typed -= ln.length() + 12.0
		if n > 0:
			_center(ln.substr(0, n), 52 + i * 22, 16, Color(1, 1, 1, 0.8))
	_center("CLEAN", 150, 60, Art.CYAN, Art.TITLE)
	_center(Game.MODES[g.mode]["name"] + " RUN", 174, 15, Color(Game.MODES[g.mode]["col"]))
	var grade: String = e["grade"]
	_center(grade, 268, 100, Color("#e8c25a") if grade == "S" else Art.PINK, Art.TITLE)
	_center("Score %d   ·   Time %s   ·   Deaths %d   ·   Best chain x%d   ·   Parries %d" % [int(e["score"]), fmt(float(e["time"])), int(e["deaths"]), g.best_combo, g.parries], 312, 20, Color.WHITE)
	var prev: Dictionary = e["prev"]
	if e["is_best"]:
		_center("New best run", 336, 18, Art.BULLET)
	elif not prev.is_empty():
		_center("Best run: %d pts · %s" % [int(prev["score"]), fmt(float(prev["time"]))], 336, 18, Art.BULLET)
	_center("S: under 7:30 with 5 deaths or fewer · A: under 10:00 with 12 or fewer", 372, 15, Color(1, 1, 1, 0.55))
	if g.st > 1.2:
		_center(g.btn("Click or press Enter to run it again", "Press A or Start to run it again", "Press Cross or Options to run it again"), 430, 20, Color.WHITE)
