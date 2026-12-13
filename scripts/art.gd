class_name Art
## Shared palettes, fonts and procedural sprite drawing.

const FONT := preload("res://fonts/ChakraPetch-Bold.ttf")
const TITLE := preload("res://fonts/Bungee-Regular.ttf")

const PALETTES := [
	["#3a1747", "#441b53", "#ff4f9a", "#9e2259"],
	["#0f3a3f", "#13464c", "#ff9f1c", "#a35a00"],
	["#3b2412", "#472c16", "#2de2e6", "#147478"],
	["#1d1f4a", "#25285c", "#f5e663", "#968a18"],
]
const BOSS_PALETTE := ["#3d0d12", "#4b1117", "#ff3b3b", "#8a1717"]

const BULLET := Color("#ffe27a")
const CYAN := Color("#2de2e6")
const PINK := Color("#ff3f8e")
const BLOOD := Color("#c3123f")
const SKIN := Color("#e8b48a")


static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 18:
		var t := TAU * i / 18.0
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry))
	ci.draw_colored_polygon(pts, col)


static func man(ci: CanvasItem, pos: Vector2, a: float, suit: Color, head: Color, walk: float, opts := {}) -> void:
	var s: float = opts.get("scale", 1.0)
	ci.draw_set_transform(pos, a, Vector2(s, s))
	ellipse(ci, Vector2(3, 4), 13, 15, Color(0, 0, 0, 0.3 * suit.a))
	var sw := sin(walk) * 5.0
	var legs := Color(0.1, 0.1, 0.13, suit.a)
	ci.draw_rect(Rect2(-3 + sw, -8, 8, 5), legs)
	ci.draw_rect(Rect2(-3 - sw, 3, 8, 5), legs)
	if opts.get("gun", false):
		ci.draw_rect(Rect2(6, 1, 16, 4), Color(0.13, 0.13, 0.13, suit.a))
		ci.draw_rect(Rect2(2, 0, 8, 6), suit)
	ellipse(ci, Vector2.ZERO, 8, 13, suit)
	ellipse(ci, Vector2(-2, 0), 5, 11, Color(0, 0, 0, 0.19 * suit.a))
	ci.draw_circle(Vector2(2, 0), 7, head)
	if opts.has("visor"):
		ci.draw_rect(Rect2(5, -5, 4, 10), opts["visor"])
	else:
		var hair := PackedVector2Array()
		for i in 10:
			var t := PI * 0.5 + PI * i / 9.0
			hair.append(Vector2(cos(t), sin(t)) * 6.5)
		ci.draw_colored_polygon(hair, Color(0.16, 0.1, 0.07, suit.a))
	if opts.get("shield", false):
		ci.draw_rect(Rect2(13, -15, 5, 30), Color("#bfe3ff"))
		ci.draw_rect(Rect2(14, -13, 3, 26), Color("#4aa8ff"))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func dog(ci: CanvasItem, pos: Vector2, a: float, walk: float) -> void:
	ci.draw_set_transform(pos, a, Vector2.ONE)
	ellipse(ci, Vector2(3, 4), 15, 8, Color(0, 0, 0, 0.3))
	var sw := sin(walk * 1.6) * 4.0
	var leg := Color("#5a3a1c")
	ci.draw_rect(Rect2(4 + sw, -8, 4, 16), leg)
	ci.draw_rect(Rect2(-8 - sw, -8, 4, 16), leg)
	var fur := Color("#b77a3e")
	ellipse(ci, Vector2.ZERO, 13, 6, fur)
	ellipse(ci, Vector2(13, 0), 6, 5, fur)
	var dark := Color("#3a2410")
	ci.draw_rect(Rect2(17, -2, 4, 4), dark)
	ci.draw_rect(Rect2(9, -6, 4, 3), dark)
	ci.draw_rect(Rect2(9, 3, 4, 3), dark)
	ci.draw_line(Vector2(-12, 0), Vector2(-19, sin(walk * 3.0) * 4.0), fur, 3.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func corpse(ci: CanvasItem, pos: Vector2, a: float, kind: String, suit: Color) -> void:
	var s := 1.75 if kind == "B" else 1.0
	ci.draw_set_transform(pos, a, Vector2(s, s))
	if kind == "d":
		ellipse(ci, Vector2.ZERO, 13, 6, Color("#7a5028"))
		ellipse(ci, Vector2(13, 2), 5, 4, Color("#7a5028"))
	else:
		ellipse(ci, Vector2(-2, 0), 9, 14, suit.darkened(0.25))
		ci.draw_rect(Rect2(-2, -18, 12, 4), suit.darkened(0.35))
		ci.draw_circle(Vector2(12, 3), 6, SKIN.darkened(0.2))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
