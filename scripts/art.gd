class_name Art
## Neon-punk look: palettes, fonts, glow helpers and isometric figures.
## Figures are drawn in screen space with their feet at the origin.

const FONT := preload("res://fonts/ChakraPetch-Bold.ttf")
const TITLE := preload("res://fonts/Audiowide-Regular.ttf")

## Per room: floor A, floor B, primary neon, secondary neon, wall body
const PALETTES := [
	["#0d0a1a", "#120e22", "#ff2e88", "#00f0ff", "#1a1030"],
	["#081318", "#0b1a20", "#00ffc8", "#ff8a00", "#0d2229"],
	["#120a14", "#180d1b", "#c04dff", "#39ff88", "#211030"],
	["#0a0f1f", "#0e1428", "#ffd23d", "#ff2e88", "#151b38"],
]
const BOSS_PALETTE := ["#160608", "#1e080b", "#ff2442", "#ffb000", "#2a0b10"]

const BULLET := Color("#ffe27a")
const CYAN := Color("#d6cdb6")      # UI bone white (name kept from the neon days)
const PINK := Color("#e0463c")      # the one bold red
const BLOOD := Color("#b8141f")
const INK := Color("#05030a")

## Wardrobe per kind: coat, accent, trousers, skin ("p" is the player).
## Real clothes in muted colours; the player's red scarf is the one bold note.
const LOOK := {
	"p": ["#26262c", "#d42a2a", "#18181c", "#e2bfa4"],
	"g": ["#5b3a26", "#b89470", "#2c3a52", "#c99673"],
	"d": ["#2a211c", "#b0412c", "#2a211c", "#2a211c"],
	"s": ["#1e293a", "#d9b23a", "#151b26", "#b98a6a"],
	"h": ["#41464e", "#d6d6d0", "#25282d", "#c99a7a"],
	"B": ["#e6e0d2", "#c9a24a", "#d6cfbf", "#d2a888"],
	"b": ["#8a8274", "#7a1d16", "#2b2522", "#b58566"],
	"a": ["#b7bb2a", "#e8ec5a", "#22252b", "#c79a78"],
}


static func body_of(kind: String) -> Color:
	return Color(LOOK[kind][0])


static func trim_of(kind: String) -> Color:
	return Color(LOOK[kind][1])


static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 18:
		var t := TAU * i / 18.0
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry))
	ci.draw_colored_polygon(pts, col)


## A line with a soft neon halo.
static func glow_line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w := 1.5) -> void:
	ci.draw_line(a, b, Color(col, col.a * 0.10), w * 5.0, true)
	ci.draw_line(a, b, Color(col, col.a * 0.28), w * 2.4, true)
	ci.draw_line(a, b, col, w, true)


static func glow_dot(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c, r * 3.0, Color(col, col.a * 0.10))
	ci.draw_circle(c, r * 1.8, Color(col, col.a * 0.30))
	ci.draw_circle(c, r, col)


## Upright humanoid. dir = screen-space facing (unit). Origin = feet.
## Options: scale, alpha, body, trim, ghost, gun, shield, held ("bat"/"pipe"),
## move (screen-space velocity, length 0..1 = share of top speed),
## swing (0..1 melee progress), stun (seconds left).
static func figure(ci: CanvasItem, dir: Vector2, walk: float, kind: String, o := {}) -> void:
	var s: float = o.get("scale", 1.0)
	var a: float = o.get("alpha", 1.0)
	var body: Color = o.get("body", body_of(kind))
	var trim: Color = o.get("trim", trim_of(kind))
	body.a *= a
	trim.a *= a
	var dark := Color(INK, 0.9 * a)
	var look: Array = LOOK.get(kind, LOOK["g"])
	var pants := Color(Color(look[2]), a) if not o.has("body") else Color(body.darkened(0.45), a)
	var boot := Color("#0b0a0c", a)
	var skin := Color(Color(look[3]), a)
	var mv: Vector2 = o.get("move", Vector2.ZERO)
	var spd := clampf(mv.length(), 0.0, 1.0)
	var md := mv / mv.length() if spd > 0.05 else dir
	var swing: float = o.get("swing", -1.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	if not o.get("ghost", false):
		ellipse(ci, Vector2.ZERO, 12, 5, Color(0, 0, 0, 0.5 * a))
	var side := Vector2(-dir.y, dir.x)
	var bob := -absf(sin(walk)) * 1.8 * spd
	var lean := md * 2.2 * spd + (dir * 2.5 if swing >= 0.0 else Vector2.ZERO)
	var recoil: Vector2 = o.get("recoil", Vector2.ZERO)
	lean += recoil * 6.0
	if o.has("charge"):
		lean -= dir * 2.0 * float(o["charge"])
	var dashing: bool = o.get("dash", false)
	if dashing:
		lean += md * 5.0
		bob += 2.0
	var kick: float = o.get("kick", -1.0)
	var hip := Vector2(0, -13 + bob)
	# legs: feet step along the movement direction, lift on the forward swing
	for k in [-1.0, 1.0]:
		var ph: float = walk + (0.0 if k < 0.0 else PI)
		var foot := Vector2(k * 3.6, 0) + md * sin(ph) * 6.5 * spd
		foot.y -= maxf(0.0, cos(ph)) * 3.2 * spd
		if dashing:
			foot = Vector2(k * 3.6, 0) + md * k * 7.0
		if kick >= 0.0 and k > 0.0:
			# front kick: the leg drives out and snaps back
			var ext := sin(clampf(kick, 0.0, 1.0) * PI)
			foot = Vector2(k * 2.0, 0) + dir * 18.0 * ext + Vector2(0, -9.0 * ext)
		var h := hip + Vector2(k * 3.0, 0)
		var knee := (h + foot) * 0.5 + md * (1.5 + 1.5 * spd) + Vector2(k * 0.6, -1.0)
		ci.draw_line(h, knee, pants, 4.4, true)
		ci.draw_line(knee, foot + Vector2(0, -2), pants, 3.8, true)
		var toe := foot + Vector2(0, -1.2) + Vector2(md.x * 3.0, md.y * 1.5)
		ci.draw_line(foot + Vector2(-md.x, -1.2), toe, boot, 4.0, true)
	var behind := dir.y < -0.15
	if behind:
		_arms(ci, dir, side, md, spd, walk, lean, bob, kind, body, skin, trim, dark, o)
	# coat tails flap behind against the movement
	if kind == "p" or kind == "B" or kind == "b":
		var tail := -md * (3.0 + 4.0 * spd) + Vector2(0, 2)
		var cl := 8.0 if kind != "b" else 6.0
		var coat := PackedVector2Array([hip + Vector2(-6, -1), hip + Vector2(6, -1), hip + Vector2(7, cl) + tail, hip + Vector2(-7, cl) + tail])
		ci.draw_colored_polygon(coat, body.darkened(0.15))
		ci.draw_line(coat[2], coat[3], Color(0, 0, 0, 0.4 * a), 1.0, true)
	# torso: tapered jacket, shaded on the side facing away from the light
	var t0 := hip + Vector2(0, 1)
	var t1 := Vector2(0, -26 + bob) + lean
	var w0 := 6.5 if kind != "b" else 9.0
	var w1 := 9.5 if kind != "b" else 14.0
	var torso := PackedVector2Array([t0 + Vector2(-w0, 0), t0 + Vector2(w0, 0), t1 + Vector2(w1, 0), t1 + Vector2(-w1, 0)])
	ci.draw_colored_polygon(torso, body)
	var shade := PackedVector2Array([t0 + Vector2(-w0, 0), t0 + Vector2(-1, 0), t1 + Vector2(-2, 0), t1 + Vector2(-w1, 0)])
	ci.draw_colored_polygon(shade, Color(0, 0, 0, 0.22 * a))
	ci.draw_polyline(PackedVector2Array([torso[0], torso[1], torso[2], torso[3], torso[0]]), dark, 1.2, true)
	# belt and buckle
	var belt := t0.lerp(t1, 0.12)
	ci.draw_line(belt + Vector2(-w0 - 0.5, 0), belt + Vector2(w0 + 0.5, 0), dark, 2.2, true)
	if not behind:
		ci.draw_rect(Rect2(belt + Vector2(dir.x * 2.0 - 1.5, -1.2), Vector2(3, 2.4)), Color("#a89060", a))
		# jacket opening and lapels
		ci.draw_line(t0.lerp(t1, 0.2) + Vector2(dir.x * 3.0, 0), t1 + Vector2(dir.x * 4.0, 1.5), Color(0, 0, 0, 0.45 * a), 1.2, true)
		if kind == "B" or kind == "s":
			ci.draw_line(t1 + Vector2(dir.x * 4.0 - 1.0, 2.0), t1 + Vector2(dir.x * 4.0, 8.0), Color(trim, 0.9 * trim.a), 1.6, true)
		ci.draw_line(t1 + Vector2(-3.5, 0), t1 + Vector2(0, 3) + Vector2(dir.x, 0), Color(body.lightened(0.25), a), 1.5, true)
		ci.draw_line(t1 + Vector2(3.5, 0), t1 + Vector2(0, 3) + Vector2(dir.x, 0), Color(body.lightened(0.25), a), 1.5, true)
	else:
		ci.draw_line(t0.lerp(t1, 0.3), t1 + Vector2(0, 2), Color(0, 0, 0, 0.3 * a), 1.2, true)
	ci.draw_line(t1 + Vector2(-w1, 0), t1 + Vector2(w1, 0), Color(body.lightened(0.18), a), 1.2, true)
	if kind == "b":
		# butcher's apron, stained
		var ap := PackedVector2Array([t0 + Vector2(-w0 + 1, 3), t0 + Vector2(w0 - 1, 3), t1 + Vector2(w1 * 0.6, 4), t1 + Vector2(-w1 * 0.6, 4)])
		ci.draw_colored_polygon(ap, Color("#c9c0ae", a))
		ellipse(ci, t0.lerp(t1, 0.45) + Vector2(2, 0), 4.0, 3.0, Color("#7a1d16", 0.8 * a))
	if kind == "a":
		for yy in [0.45, 0.7]:
			var y0 := t0.lerp(t1, yy)
			ci.draw_line(y0 + Vector2(-w1 * 0.85, 0), y0 + Vector2(w1 * 0.85, 0), Color("#d8ff3a", a), 2.0, true)
	if kind == "h" or kind == "b":
		for k in [-1.0, 1.0]:
			ellipse(ci, t1 + Vector2(k * (w1 - 1.0), 0.5), 4.5, 3.0, Color(body.lightened(0.15), a))
			ci.draw_arc(t1 + Vector2(k * (w1 - 1.0), 0.5), 4.0, PI, TAU, 8, Color(0, 0, 0, 0.4 * a), 1.0, true)
	_head(ci, t1 + Vector2(0, -6) + lean * 0.3, dir, kind, skin, trim, dark, body, a)
	if kind == "p":
		_scarf(ci, t1 + Vector2(0, -1) + lean * 0.3, md, spd, walk, Color(trim, a))
	if not behind:
		_arms(ci, dir, side, md, spd, walk, lean, bob, kind, body, skin, trim, dark, o)
	var stun: float = o.get("stun", 0.0)
	if stun > 0.0:
		var hp := t1 + Vector2(0, -16)
		var tt := Time.get_ticks_msec() / 1000.0
		for i in 3:
			var ang := tt * 5.0 + i * TAU / 3.0
			glow_dot(ci, hp + Vector2(cos(ang) * 8.0, sin(ang) * 3.0), 1.4, Color(BULLET, a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _head(ci: CanvasItem, head: Vector2, dir: Vector2, kind: String, skin: Color, trim: Color, dark: Color, body: Color, a: float) -> void:
	ci.draw_line(head + Vector2(0, 3), head + Vector2(0, 6), Color(skin.darkened(0.2), a), 3.0, true)
	var r := 5.6 if kind != "b" else 6.2
	ci.draw_circle(head, r, skin)
	ci.draw_arc(head, r, 0, TAU, 18, dark, 1.0, true)
	var front := dir.y > -0.35
	var fx := dir.x * 2.4
	var hair := Color(INK, 0.95 * a)
	match kind:
		"p":
			# swept-back black hair
			ci.draw_colored_polygon(_cap(head, r + 0.6, 0.3), Color("#121014", a))
			ci.draw_line(head + Vector2(-r, -2), head + Vector2(r, -3) - Vector2(dir.x * 3.0, 0), Color("#2a2630", a), 1.2, true)
		"g":
			# beanie
			ci.draw_colored_polygon(_cap(head, r, 0.15), Color(body.lightened(0.1), a))
			ci.draw_line(head + Vector2(-r, -1.5), head + Vector2(r, -1.5), trim, 1.6, true)
		"s":
			# tactical helmet with a brim toward the facing side
			ci.draw_colored_polygon(_cap(head, r + 1.0, 0.0), Color("#1c2b22", a))
			ci.draw_line(head + Vector2(-r - 1, -1), head + Vector2(r + 1, -1) + Vector2(dir.x * 3.0, 0), Color("#0b130e", a), 2.0, true)
		"h":
			ci.draw_colored_polygon(_cap(head, r + 1.4, 0.2), Color("#16243f", a))
			ci.draw_arc(head, r + 1.4, PI, TAU, 12, trim, 1.2, true)
		"a":
			# hard hat and radio antenna
			ci.draw_colored_polygon(_cap(head, r + 0.8, 0.1), Color("#ffcc00", a))
			ci.draw_line(head + Vector2(-r - 2.0, 0), head + Vector2(r + 2.0, 0), Color("#c99a00", a), 1.6, true)
			ci.draw_line(head + Vector2(5, 2), head + Vector2(7, -12), Color(INK, a), 1.2, true)
			glow_dot(ci, head + Vector2(7, -12), 1.2, Color(1, 0.2, 0.2, a))
		"b":
			# shaved head, scar, gas mask
			ci.draw_line(head + Vector2(-2, -5), head + Vector2(1, -1), Color("#8a4a3a", a), 1.2, true)
		"B":
			ci.draw_line(head + Vector2(-7, -5), head + Vector2(7, -5), trim, 2.5, true)
			ci.draw_line(head + Vector2(-5, -5), head + Vector2(-3, -9), trim, 2.0, true)
			ci.draw_line(head + Vector2(0, -5), head + Vector2(0, -10), trim, 2.0, true)
			ci.draw_line(head + Vector2(5, -5), head + Vector2(3, -9), trim, 2.0, true)
	if front:
		var v := head + Vector2(fx, 0.5)
		if kind == "b":
			ellipse(ci, v + Vector2(0, 2), 4.5, 3.2, Color("#202024", a))
			glow_dot(ci, v + Vector2(-2, 1.5), 0.9, trim)
			glow_dot(ci, v + Vector2(2, 1.5), 0.9, trim)
		elif kind == "h":
			ci.draw_rect(Rect2(v + Vector2(-5, -2), Vector2(10, 6)), Color(trim, 0.35 * trim.a))
			ci.draw_line(v + Vector2(-5, 0), v + Vector2(5, 0), trim, 1.2, true)
		elif kind == "p":
			# dark glasses
			ci.draw_line(v - Vector2(4.2, 0), v + Vector2(4.2, 0), Color(INK, a), 2.6, true)
			ci.draw_line(v + Vector2(-3.5, -0.8), v + Vector2(-1.5, -0.8), Color(1, 1, 1, 0.35 * a), 0.8, true)
		else:
			# eyes and brow: faces, not visors
			ci.draw_circle(v + Vector2(-2.0, 0.2), 0.9, Color(INK, a))
			ci.draw_circle(v + Vector2(2.0, 0.2), 0.9, Color(INK, a))
			ci.draw_line(v + Vector2(-3.2, -1.6), v + Vector2(3.2, -1.6), Color(0, 0, 0, 0.35 * a), 1.0, true)
			ci.draw_line(v + Vector2(-1.5, 3.2), v + Vector2(1.5, 3.2), Color(0, 0, 0, 0.4 * a), 1.0, true)
	elif kind != "b" and kind != "s" and kind != "h":
		ci.draw_circle(head + Vector2(0, -1), 4.8, Color(INK, 0.9 * a))


## The red scarf: a wrap at the neck and two tails that stream behind.
static func _scarf(ci: CanvasItem, neck: Vector2, md: Vector2, spd: float, walk: float, col: Color) -> void:
	ci.draw_line(neck + Vector2(-5, 0), neck + Vector2(5, 0), col, 3.5, true)
	var back := -md * (6.0 + 10.0 * spd)
	for k in 2:
		var pts := PackedVector2Array()
		for i in 5:
			var f := i / 4.0
			var wave := sin(walk * 1.3 + f * 4.0 + k) * 2.0 * f * (0.4 + spd)
			pts.append(neck + Vector2(2.0 - k * 3.0, 1.0) + back * f + Vector2(0, f * (6.0 - 4.0 * spd)) + md.orthogonal() * wave)
		ci.draw_polyline(pts, col.darkened(0.12 * k), 2.6 - k * 0.6, true)


static func _cap(head: Vector2, r: float, low: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 11:
		var t := PI + PI * i / 10.0
		pts.append(head + Vector2(cos(t) * r, sin(t) * r))
	pts.append(head + Vector2(r, r * low))
	pts.append(head + Vector2(-r, r * low))
	return pts


static func _arms(ci: CanvasItem, dir: Vector2, side: Vector2, md: Vector2, spd: float, walk: float, lean: Vector2, bob: float, kind: String, body: Color, skin: Color, trim: Color, dark: Color, o: Dictionary) -> void:
	var w := 9.0 if kind != "b" else 13.5
	var sh_l := Vector2(-w, -24 + bob) + lean
	var sh_r := Vector2(w, -24 + bob) + lean
	var sleeve := Color(body.darkened(0.1), body.a)
	var swing: float = o.get("swing", -1.0)
	var held: String = o.get("held", "")
	if swing >= 0.0 or o.has("charge"):
		# blade arm: slash sweeps across, backhand returns, spin goes all
		# the way round, heavy comes from far back; charging holds it cocked
		var k := ease(clampf(swing, 0.0, 1.0), 0.4)
		var sk: String = o.get("swing_kind", "slash")
		var ang := dir.angle() + lerpf(-1.9, 1.5, k)
		var reach := 13.0
		if o.has("charge"):
			var ch: float = o["charge"]
			ang = dir.angle() + lerpf(-1.9, -2.6, ch)
			reach = 11.0
		elif sk == "back":
			ang = dir.angle() + lerpf(1.6, -1.8, k)
		elif sk == "spin":
			ang = dir.angle() + 1.1
			reach = 15.0
		elif sk == "heavy":
			ang = dir.angle() + lerpf(-2.4, 0.6, ease(clampf(swing, 0.0, 1.0), 0.25))
			reach = 16.0
		var c := Vector2(0, -21 + bob) + lean
		var hand := c + Vector2.from_angle(ang) * reach
		_limb(ci, sh_r if dir.x >= 0.0 else sh_l, hand, sleeve, skin)
		_limb(ci, sh_l if dir.x >= 0.0 else sh_r, c + dir * 6.0 + Vector2(0, 3), sleeve, skin)
		var tip := hand + Vector2.from_angle(ang) * 20.0
		ci.draw_line(hand, tip, Color("#c9ced6", body.a), 2.2, true)
		ci.draw_line(hand, tip, Color(1, 1, 1, 0.8 * body.a), 0.8, true)
		ci.draw_line(hand - Vector2.from_angle(ang) * 3.0, hand + Vector2.from_angle(ang) * 1.0, dark, 3.0, true)
		return
	if o.has("throw"):
		# throwing arm whips through, off hand points the way
		var tk: float = clampf(o["throw"], 0.0, 1.0)
		var c3 := Vector2(0, -21 + bob) + lean
		var ta := dir.angle() + lerpf(-2.6, 0.2, ease(tk, 0.3))
		_limb(ci, sh_r if dir.x >= 0.0 else sh_l, c3 + Vector2.from_angle(ta) * 14.0, sleeve, skin)
		_limb(ci, sh_l if dir.x >= 0.0 else sh_r, c3 + dir * 12.0 + Vector2(0, 2), sleeve, skin)
		return
	if o.get("gun", false):
		var grip := Vector2(0, -19 + bob) + lean + dir * 10.0 + side * 1.5
		_limb(ci, sh_r, grip, sleeve, skin)
		_limb(ci, sh_l, grip + dir * 2.0, sleeve, skin)
		var tip := grip + dir * (14.0 if kind != "B" else 18.0)
		ci.draw_line(grip - dir * 2.0, tip, dark, 4.0, true)
		ci.draw_line(grip + dir * 2.0 + Vector2(0, -1.5), tip + Vector2(0, -1.5), Color(1, 1, 1, 0.22 * body.a), 1.0, true)
		ci.draw_line(grip, grip + Vector2(0, 3.5), dark, 2.5, true)
	else:
		# arms swing against the legs; a held weapon rests in the leading hand
		for kk in [-1.0, 1.0]:
			var sh: Vector2 = sh_l if kk < 0.0 else sh_r
			var sw: float = sin(walk + (PI if kk < 0.0 else 0.0)) * 4.5 * spd
			var hand: Vector2 = sh + Vector2(kk * 1.5, 11.0) + md * sw
			_limb(ci, sh, hand, sleeve, skin)
			if kk > 0.0 and held != "":
				var hd := (dir + Vector2(0, 0.6)).normalized()
				var end := hand + hd * (16.0 if held == "bat" else 13.0)
				ci.draw_line(hand - hd * 2.0, end, Color("#3a2a20", body.a) if held == "bat" else Color("#6c7380", body.a), 3.4 if held == "bat" else 2.6, true)
				ci.draw_line(hand + hd * 6.0, end, Color(1, 1, 1, 0.12 * body.a), 1.0, true)
	if o.get("shield", false):
		var c2 := Vector2(0, -17 + bob) + dir * 14.0
		var p := PackedVector2Array([c2 + side * 12 + Vector2(0, -12), c2 - side * 12 + Vector2(0, -12), c2 - side * 12 + Vector2(0, 11), c2 + side * 12 + Vector2(0, 11)])
		ci.draw_colored_polygon(p, Color("#9fb0c0", 0.45 * trim.a))
		ci.draw_polyline(PackedVector2Array([p[0], p[1], p[2], p[3], p[0]]), Color("#30363e", trim.a), 2.0, true)
		ci.draw_line(c2 + Vector2(0, -6), c2 + Vector2(0, 5), Color(trim, 0.6 * trim.a), 1.0, true)
		ci.draw_line(c2 + side * 8 + Vector2(0, -8), c2 + side * 4 + Vector2(0, -8), Color(1, 1, 1, 0.5 * trim.a), 1.0, true)


## Two-segment arm with an elbow that bends outward and a bare hand.
static func _limb(ci: CanvasItem, sh: Vector2, hand: Vector2, sleeve: Color, skin: Color) -> void:
	var mid := (sh + hand) * 0.5
	var out := Vector2(sign(sh.x) * 2.0, 1.5)
	var elbow := mid + out
	ci.draw_line(sh, elbow, sleeve, 3.6, true)
	ci.draw_line(elbow, hand, sleeve, 3.2, true)
	ci.draw_circle(hand, 1.9, skin)


## Cyber hound. Origin = feet.
static func hound(ci: CanvasItem, dir: Vector2, walk: float, o := {}) -> void:
	var a: float = o.get("alpha", 1.0)
	var body: Color = o.get("body", body_of("d"))
	body.a *= a
	var trim := Color(trim_of("d"), a)
	var dark := Color(INK, 0.85 * a)
	ellipse(ci, Vector2.ZERO, 15, 6, Color(0, 0, 0, 0.5 * a))
	var side := Vector2(-dir.y, dir.x)
	var mv: Vector2 = o.get("move", Vector2.ZERO)
	var spd := clampf(mv.length(), 0.0, 1.0)
	var sw := sin(walk * 1.6) * 5.0 * spd
	for k in [-1.0, 1.0]:
		for j in [-1.0, 1.0]:
			var hip: Vector2 = Vector2(0, -10) + dir * (7.0 * k) + side * (3.0 * j)
			var ph: float = sw * (j if k > 0.0 else -j)
			var foot: Vector2 = dir * (7.0 * k + ph) + side * (3.0 * j) + Vector2(0, -maxf(0.0, ph) * 0.5)
			var knee: Vector2 = (hip + foot) * 0.5 + dir * (2.0 * -k)
			ci.draw_line(hip, knee, dark, 2.8, true)
			ci.draw_line(knee, foot, dark, 2.2, true)
	var b0 := Vector2(0, -11)
	var wv := side * 4.5    # body width, always visible from above
	var spine := PackedVector2Array([b0 - dir * 11 + wv, b0 + dir * 9 + wv * 1.1, b0 + dir * 9 - wv * 1.1, b0 - dir * 11 - wv])
	ci.draw_colored_polygon(spine, body)
	for i in 3:
		var q := b0 - dir * (5.0 - i * 4.0)
		ci.draw_line(q + wv * 0.8, q - wv * 0.8, Color(0, 0, 0, 0.35 * a), 1.0, true)
	ci.draw_line(b0 - dir * 10 + Vector2(0, -3), b0 + dir * 8 + Vector2(0, -4), trim, 1.5, true)
	var head := b0 + dir * 13 + Vector2(0, -4)
	ci.draw_circle(head, 5.0, body)
	ci.draw_line(head, head + dir * 6 + Vector2(0, 1), body, 4.0, true)
	glow_dot(ci, head + dir * 3 + Vector2(0, -1), 1.6, trim)
	ci.draw_line(b0 - dir * 11, b0 - dir * 17 + Vector2(0, -6 + sin(walk * 3.0) * 2.0), trim, 1.5, true)


## Corpse lying on the floor, drawn in world space inside the floor layer.
## style: "" whole, "headless", "legs" (cut in half), "pulp" (head crushed).
static func corpse(ci: CanvasItem, pos: Vector2, a: float, kind: String, style := "") -> void:
	var s := 1.6 if kind == "B" else (1.3 if kind == "b" else 1.0)
	ci.draw_set_transform(pos, a, Vector2(s, s))
	var body := body_of(kind) if LOOK.has(kind) else body_of("g")
	var trim := trim_of(kind) if LOOK.has(kind) else trim_of("g")
	var pants := body.darkened(0.45)
	var skin := Color("#c99a7c")
	var gore := Color("#7a0b26")
	if kind == "d":
		ellipse(ci, Vector2.ZERO, 14, 6, body)
		for k in [-1.0, 1.0]:
			ci.draw_line(Vector2(-8, 3 * k), Vector2(-14, 9 * k), INK, 2.0, true)
			ci.draw_line(Vector2(7, 3 * k), Vector2(13, 8 * k), INK, 2.0, true)
		ci.draw_line(Vector2(-12, 0), Vector2(10, 0), Color(trim, 0.6), 1.5)
		ci.draw_circle(Vector2(15, 0), 4.5, body)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# head points along +x (the direction the body was thrown)
	# legs
	for k in [-1.0, 1.0]:
		ci.draw_line(Vector2(-6, 3 * k), Vector2(-20, 6 * k + k * 2.0), pants, 4.5, true)
		ci.draw_line(Vector2(-20, 6 * k + k * 2.0), Vector2(-23, 7 * k + k * 2.0), INK, 4.5, true)
	if style == "legs":
		ellipse(ci, Vector2(-5, 0), 5, 7, gore)
		ci.draw_line(Vector2(-6, -6), Vector2(-6, 6), body, 3.0, true)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# torso and splayed arms
	var tor := PackedVector2Array([Vector2(-7, -7), Vector2(8, -9), Vector2(8, 9), Vector2(-7, 7)])
	ci.draw_colored_polygon(tor, body)
	ci.draw_line(Vector2(-6, 0), Vector2(8, 0), Color(trim, 0.7), 1.6, true)
	ci.draw_line(Vector2(-5, -7), Vector2(-5, 7), INK, 1.8, true)
	ci.draw_line(Vector2(6, -9), Vector2(14, -17), body.darkened(0.1), 3.4, true)
	ci.draw_circle(Vector2(15, -18), 2.0, skin)
	ci.draw_line(Vector2(6, 9), Vector2(-1, 16), body.darkened(0.1), 3.4, true)
	ci.draw_circle(Vector2(-2, 17), 2.0, skin)
	match style:
		"headless":
			ellipse(ci, Vector2(10, 0), 3.0, 4.0, gore)
			ci.draw_circle(Vector2(11, 0), 2.0, Color("#e8d6c8"))
		"pulp":
			ellipse(ci, Vector2(15, 0), 9.0, 7.0, gore)
			ellipse(ci, Vector2(14, -1), 4.0, 3.0, Color("#b0173d"))
			for i in 5:
				ci.draw_circle(Vector2(15, 0) + Vector2.from_angle(i * 1.3) * 7.0, 1.4, Color("#e8d6c8"))
		_:
			ci.draw_circle(Vector2(14, 0), 5.5, skin)
			ci.draw_arc(Vector2(14, 0), 5.5, -PI * 0.5, PI * 0.5, 8, INK, 2.5, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A severed piece, centred on the origin (used in the air and on the floor).
static func part(ci: CanvasItem, what: String, kind: String) -> void:
	var body := body_of(kind) if LOOK.has(kind) else body_of("g")
	var trim := trim_of(kind) if LOOK.has(kind) else trim_of("g")
	var skin := Color("#e2b493") if kind != "p" else Color("#f3d6c6")
	var gore := Color("#b0173d")
	match what:
		"head":
			ci.draw_circle(Vector2.ZERO, 5.5, skin)
			ci.draw_arc(Vector2.ZERO, 5.5, PI, TAU, 10, INK, 3.0, true)
			ci.draw_line(Vector2(-4, 0.5), Vector2(4, 0.5), trim, 2.0, true)
			ellipse(ci, Vector2(0, 5), 3.5, 1.8, gore)
		"torso":
			var p := PackedVector2Array([Vector2(-8, -6), Vector2(8, -6), Vector2(7, 6), Vector2(-7, 6)])
			ci.draw_colored_polygon(p, body)
			ci.draw_line(Vector2(-8, -6), Vector2(8, -6), trim, 1.5, true)
			ci.draw_line(Vector2(-6, -6), Vector2(-11, 2), body.darkened(0.1), 3.0, true)
			ci.draw_line(Vector2(6, -6), Vector2(11, 2), body.darkened(0.1), 3.0, true)
			ellipse(ci, Vector2(0, 6), 7.0, 2.5, gore)
			ci.draw_circle(Vector2(0, -10), 5.0, skin)
		"legs":
			ci.draw_line(Vector2(-3, -4), Vector2(-4, 9), body.darkened(0.45), 4.0, true)
			ci.draw_line(Vector2(3, -4), Vector2(4, 9), body.darkened(0.45), 4.0, true)
			ellipse(ci, Vector2(0, -5), 6.0, 2.5, gore)
		"casing":
			ci.draw_line(Vector2(-2.2, 0), Vector2(2.2, 0), Color("#c9a24a"), 2.2, true)
			ci.draw_line(Vector2(-2.2, -0.5), Vector2(1.5, -0.5), Color("#f3dc94"), 0.8, true)
		"arm":
			ci.draw_line(Vector2(-6, 0), Vector2(5, 0), body.darkened(0.1), 3.2, true)
			ci.draw_circle(Vector2(6.5, 0), 2.0, skin)
			ci.draw_circle(Vector2(-6, 0), 1.8, gore)
		_:
			ellipse(ci, Vector2.ZERO, 3.5, 2.5, gore)
			ci.draw_circle(Vector2(1, -0.5), 1.2, Color("#e8d6c8"))
