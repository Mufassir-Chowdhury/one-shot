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
const CYAN := Color("#00f0ff")
const PINK := Color("#ff2e88")
const BLOOD := Color("#e0143c")
const INK := Color("#05030a")

## Body / neon trim per kind ("p" is the player)
const LOOK := {
	"p": ["#14121c", "#00f0ff"],
	"g": ["#2b1220", "#ff5a36"],
	"d": ["#24242e", "#ff3355"],
	"s": ["#0f2418", "#39ff88"],
	"h": ["#0e1a33", "#3da5ff"],
	"B": ["#2a2208", "#ffd23d"],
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
static func figure(ci: CanvasItem, dir: Vector2, walk: float, kind: String, o := {}) -> void:
	var s: float = o.get("scale", 1.0)
	var a: float = o.get("alpha", 1.0)
	var body: Color = o.get("body", body_of(kind))
	var trim: Color = o.get("trim", trim_of(kind))
	body.a *= a
	trim.a *= a
	var dark := Color(INK, 0.85 * a)
	var skin := Color("#e9c3a6", a) if kind != "p" else Color("#f3d6c6", a)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	if not o.get("ghost", false):
		ellipse(ci, Vector2.ZERO, 12, 5, Color(0, 0, 0, 0.5 * a))
	var side := Vector2(-dir.y, dir.x)
	var sw := sin(walk) * 3.2
	var hip := Vector2(0, -12)
	ci.draw_line(hip + Vector2(-3, 0), Vector2(-4, -1) + dir * sw, dark, 4.0, true)
	ci.draw_line(hip + Vector2(3, 0), Vector2(4, -1) - dir * sw, dark, 4.0, true)
	var behind := dir.y < -0.15
	if behind:
		_held(ci, dir, side, kind, trim, dark, o)
	var torso := PackedVector2Array([Vector2(-7, -11), Vector2(7, -11), Vector2(9, -25), Vector2(-9, -25)])
	ci.draw_colored_polygon(torso, body)
	ci.draw_polyline(PackedVector2Array([torso[0], torso[1], torso[2], torso[3], torso[0]]), dark, 1.2, true)
	# neon trim down the jacket, shifted toward the facing side
	ci.draw_line(Vector2(dir.x * 4.0, -12), Vector2(dir.x * 5.0, -24), trim, 2.0, true)
	ci.draw_line(Vector2(-9, -25), Vector2(9, -25), trim, 1.5, true)
	var head := Vector2(0, -31)
	ci.draw_circle(head, 6.0, skin)
	ci.draw_arc(head, 6.0, 0, TAU, 16, dark, 1.0, true)
	if dir.y > -0.35:
		var v := head + Vector2(dir.x * 2.5, 0.5)
		ci.draw_line(v - Vector2(4.5, 0), v + Vector2(4.5, 0), Color(trim, trim.a * 0.35), 6.0, true)
		ci.draw_line(v - Vector2(4.5, 0), v + Vector2(4.5, 0), trim, 2.5, true)
	else:
		ci.draw_circle(head + Vector2(0, -1), 5.0, Color(INK, 0.9 * a))
	if kind == "p":
		var m := Color(PINK, a)
		for i in 5:
			var x := -4.0 + i * 2.0
			ci.draw_line(head + Vector2(x, -4), head + Vector2(x + dir.x, -11 + absf(x) * 0.6), m, 2.2, true)
	elif kind == "B":
		ci.draw_line(head + Vector2(-7, -5), head + Vector2(7, -5), trim, 2.5, true)
	if not behind:
		_held(ci, dir, side, kind, trim, dark, o)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _held(ci: CanvasItem, dir: Vector2, side: Vector2, kind: String, trim: Color, dark: Color, o: Dictionary) -> void:
	var sh := Vector2(0, -20) + side * 5.0
	if o.get("gun", false):
		var tip := sh + dir * 17.0
		ci.draw_line(sh, tip, dark, 4.0, true)
		ci.draw_circle(tip, 1.6, trim)
	else:
		ci.draw_line(sh, sh + dir * 9.0 + Vector2(0, 4), dark, 3.5, true)
	if o.get("shield", false):
		var c := Vector2(0, -17) + dir * 14.0
		var p := PackedVector2Array([c + side * 12 + Vector2(0, -11), c - side * 12 + Vector2(0, -11), c - side * 12 + Vector2(0, 10), c + side * 12 + Vector2(0, 10)])
		ci.draw_colored_polygon(p, Color(trim, 0.28 * trim.a))
		ci.draw_polyline(PackedVector2Array([p[0], p[1], p[2], p[3], p[0]]), trim, 2.0, true)


## Cyber hound. Origin = feet.
static func hound(ci: CanvasItem, dir: Vector2, walk: float, o := {}) -> void:
	var a: float = o.get("alpha", 1.0)
	var body: Color = o.get("body", body_of("d"))
	body.a *= a
	var trim := Color(trim_of("d"), a)
	var dark := Color(INK, 0.85 * a)
	ellipse(ci, Vector2.ZERO, 15, 6, Color(0, 0, 0, 0.5 * a))
	var side := Vector2(-dir.y, dir.x)
	var sw := sin(walk * 1.6) * 4.0
	for k in [-1.0, 1.0]:
		for j in [-1.0, 1.0]:
			var hip: Vector2 = Vector2(0, -10) + dir * (7.0 * k) + side * (3.0 * j)
			ci.draw_line(hip, Vector2(0, 0) + dir * (7.0 * k + sw * j * k) + side * (3.0 * j), dark, 2.5, true)
	var b0 := Vector2(0, -11)
	var spine := PackedVector2Array([b0 - dir * 11 + Vector2(0, -3), b0 + dir * 9 + Vector2(0, -4), b0 + dir * 9 + Vector2(0, 3), b0 - dir * 11 + Vector2(0, 3)])
	ci.draw_colored_polygon(spine, body)
	ci.draw_line(b0 - dir * 10 + Vector2(0, -3), b0 + dir * 8 + Vector2(0, -4), trim, 1.5, true)
	var head := b0 + dir * 13 + Vector2(0, -4)
	ci.draw_circle(head, 5.0, body)
	ci.draw_line(head, head + dir * 6 + Vector2(0, 1), body, 4.0, true)
	glow_dot(ci, head + dir * 3 + Vector2(0, -1), 1.6, trim)
	ci.draw_line(b0 - dir * 11, b0 - dir * 17 + Vector2(0, -6 + sin(walk * 3.0) * 2.0), trim, 1.5, true)


## Flat corpse, drawn in world space inside the isometric floor layer.
static func corpse(ci: CanvasItem, pos: Vector2, a: float, kind: String) -> void:
	var s := 1.6 if kind == "B" else 1.0
	ci.draw_set_transform(pos, a, Vector2(s, s))
	var body := body_of(kind) if LOOK.has(kind) else body_of("g")
	var trim := trim_of(kind) if LOOK.has(kind) else trim_of("g")
	if kind == "d":
		ellipse(ci, Vector2.ZERO, 14, 6, body)
		ci.draw_line(Vector2(-12, 0), Vector2(10, 0), Color(trim, 0.6), 1.5)
	else:
		ellipse(ci, Vector2(-2, 0), 9, 14, body)
		ci.draw_line(Vector2(-10, -2), Vector2(6, -2), Color(trim, 0.7), 2.0)
		ci.draw_rect(Rect2(-2, -19, 12, 4), body.lightened(0.1))
		ci.draw_circle(Vector2(12, 3), 6, Color("#b98f78"))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
