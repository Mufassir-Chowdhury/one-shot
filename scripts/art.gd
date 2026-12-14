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


## Upright humanoid, painted by Rig (scripts/rig.gd). dir = screen-space
## facing (unit). Origin = feet. Options: scale, alpha, body, trim, ghost,
## gun, shield, held ("bat"/"pipe"), move (screen-space velocity, length 0..1
## = share of top speed), swing (0..1), swing_kind, charge, throw, kick,
## dash, recoil, stun (seconds left).
static func figure(ci: CanvasItem, dir: Vector2, walk: float, kind: String, o := {}) -> void:
	Rig.human(ci, dir, walk, kind, o)


## Attack dog. Origin = feet.
static func hound(ci: CanvasItem, dir: Vector2, walk: float, o := {}) -> void:
	Rig.dog(ci, dir, walk, o)


## Corpse lying on the floor, drawn in world space inside the floor layer,
## seen from above. Head points along +x (the way the body was thrown).
## style: "" whole, "headless", "legs" (cut in half), "pulp" (head crushed).
static func corpse(ci: CanvasItem, pos: Vector2, a: float, kind: String, style := "") -> void:
	var s := 1.6 if kind == "B" else (1.3 if kind == "b" else 1.0)
	ci.draw_set_transform(pos, a, Vector2(s, s))
	var st: Dictionary = Rig.style(kind)
	var coat := Color(st["coat"])
	var pants := Color(st["pants"])
	var skin := Color(st["skin"])
	var hair := Color(st["hair"])
	var boot := Color(st["boot"])
	var gore := Color("#6e0a1a")
	if kind == "d":
		for k in [-1.0, 1.0]:
			Rig.flat_limb(ci, Vector2(-7, 2 * k), Vector2(-12, 9 * k), 1.8, 1.1, coat.darkened(0.15))
			Rig.flat_limb(ci, Vector2(5, 2 * k), Vector2(10, 8 * k), 1.8, 1.1, coat.darkened(0.15))
		Rig.flat_limb(ci, Vector2(-10, 0), Vector2(-17, 4), 1.1, 0.5, coat)
		Rig.flat_limb(ci, Vector2(-8, 0), Vector2(5, 0), 3.8, 4.6, coat)
		Rig.flat_ball(ci, Vector2(11, 1), 3.2, 3.0, coat)
		Rig.flat_limb(ci, Vector2(12, 1.5), Vector2(16, 2.5), 1.8, 1.1, coat.darkened(0.12))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var w := 1.3 if kind == "b" else 1.0
	# legs, one bent
	Rig.flat_limb(ci, Vector2(-5, -2.4 * w), Vector2(-12, -3.6 * w), 2.5 * w, 1.9 * w, pants)
	Rig.flat_limb(ci, Vector2(-12, -3.6 * w), Vector2(-19, -3.0 * w), 1.9 * w, 1.4 * w, pants)
	Rig.flat_limb(ci, Vector2(-19, -3.0 * w), Vector2(-21.5, -4.2 * w), 1.5 * w, 1.3 * w, boot)
	Rig.flat_limb(ci, Vector2(-5, 2.4 * w), Vector2(-10, 7.5 * w), 2.5 * w, 1.9 * w, pants)
	Rig.flat_limb(ci, Vector2(-10, 7.5 * w), Vector2(-17, 5.5 * w), 1.9 * w, 1.4 * w, pants)
	Rig.flat_limb(ci, Vector2(-17, 5.5 * w), Vector2(-19.5, 7.0 * w), 1.5 * w, 1.3 * w, boot)
	if style == "legs":
		Art.ellipse(ci, Vector2(-4, 0), 4.0 * w, 5.5 * w, gore)
		Art.ellipse(ci, Vector2(-3.5, 0), 2.2 * w, 3.5 * w, Color("#a3162a"))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if float(st["hem"]) < 10.0:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-3, -6 * w), Vector2(-3, 6 * w), Vector2(-14, 9 * w), Vector2(-15, -8 * w)]), coat.darkened(0.15))
	# arms flung out
	Rig.flat_limb(ci, Vector2(5, -5.2 * w), Vector2(9, -10 * w), 2.0 * w, 1.7 * w, coat.darkened(0.05))
	Rig.flat_limb(ci, Vector2(9, -10 * w), Vector2(15, -12 * w), 1.7 * w, 1.3 * w, coat.darkened(0.05))
	Rig.flat_ball(ci, Vector2(16, -12.5 * w), 1.5, 1.4, skin)
	Rig.flat_limb(ci, Vector2(4, 5.2 * w), Vector2(-1, 10 * w), 2.0 * w, 1.7 * w, coat.darkened(0.05))
	Rig.flat_limb(ci, Vector2(-1, 10 * w), Vector2(-6, 13 * w), 1.7 * w, 1.3 * w, coat.darkened(0.05))
	Rig.flat_ball(ci, Vector2(-7, 13.5 * w), 1.5, 1.4, skin)
	# torso
	Rig.flat_limb(ci, Vector2(-4, 0), Vector2(5, 0), 4.4 * w, 5.4 * w, coat)
	match kind:
		"a":
			ci.draw_line(Vector2(-2, -4.5), Vector2(-2, 4.5), Color("#c2c62e"), 3.0)
			ci.draw_line(Vector2(2, -5.0), Vector2(2, 5.0), Color("#e6eadc"), 1.2)
		"b":
			Art.ellipse(ci, Vector2(0, 0), 5.0, 3.6, Color("#cfc6b3"))
			Art.ellipse(ci, Vector2(1, 1), 2.0, 1.6, Color("#6e1712"))
		"p":
			ci.draw_line(Vector2(-4, 0), Vector2(6, 0), Color(st["shirt"]), 2.2)
			Art.ellipse(ci, Vector2(6.5, 0), 2.2, 4.2, Color(st["accent"]))
	match style:
		"headless":
			Art.ellipse(ci, Vector2(9, 0), 2.6, 3.4, gore)
			ci.draw_circle(Vector2(9.5, 0), 1.4, Color("#e8d6c8"))
		"pulp":
			Art.ellipse(ci, Vector2(13, 0), 8.0, 6.5, gore)
			Art.ellipse(ci, Vector2(12, -1), 4.0, 3.0, Color("#a3162a"))
			for i in 5:
				ci.draw_circle(Vector2(13, 0) + Vector2.from_angle(i * 1.3) * 6.0, 1.2, Color("#e8d6c8"))
		_:
			_flat_head(ci, Vector2(11.5, 0), kind, skin, hair)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A head seen from above, face toward +x, with the kind's hair or headgear.
static func _flat_head(ci: CanvasItem, c: Vector2, kind: String, skin: Color, hair: Color) -> void:
	Rig.flat_ball(ci, c, 4.0, 3.7, skin)
	match kind:
		"p", "B":
			Rig.flat_ball(ci, c + Vector2(-1.2, 0), 3.4, 3.6, hair)
			if kind == "B":
				Rig.flat_ball(ci, c + Vector2(-4.2, 0), 1.9, 1.8, hair)
		"g":
			Rig.flat_ball(ci, c + Vector2(-1.0, 0), 3.5, 3.8, Color("#3f3a35"))
		"s":
			Rig.flat_ball(ci, c + Vector2(-0.6, 0), 4.3, 4.1, Color("#2c3a2c"))
		"h":
			Rig.flat_ball(ci, c + Vector2(-0.4, 0), 4.7, 4.4, Color("#2e3846"))
		"a":
			Rig.flat_ball(ci, c + Vector2(-0.2, 0), 4.9, 4.5, Color("#f0c419"))
		"b":
			Rig.flat_ball(ci, c + Vector2(2.6, 0), 2.4, 2.4, Color("#26262b"))
		_:
			Rig.flat_ball(ci, c + Vector2(-1.2, 0), 3.2, 3.4, hair)


## A severed piece, centred on the origin (used in the air and on the floor).
static func part(ci: CanvasItem, what: String, kind: String) -> void:
	var st: Dictionary = Rig.style(kind) if kind != "" else Rig.style("g")
	var coat := Color(st["coat"])
	var pants := Color(st["pants"])
	var skin := Color(st["skin"])
	var gore := Color("#8e0f22")
	match what:
		"head":
			Art.ellipse(ci, Vector2(-4.2, 0), 1.8, 2.4, gore)
			_flat_head(ci, Vector2.ZERO, kind, skin, Color(st["hair"]))
		"torso":
			Rig.flat_limb(ci, Vector2(-4, 0), Vector2(4, 0), 4.2, 5.0, coat)
			Art.ellipse(ci, Vector2(-4.5, 0), 2.2, 4.0, gore)
			Rig.flat_ball(ci, Vector2(7, 0), 3.4, 3.2, skin)
		"legs":
			Rig.flat_limb(ci, Vector2(0, -2.5), Vector2(-10, -3.5), 2.4, 1.5, pants)
			Rig.flat_limb(ci, Vector2(0, 2.5), Vector2(-9, 5.0), 2.4, 1.5, pants)
			Art.ellipse(ci, Vector2(0.5, 0), 2.4, 4.4, gore)
		"casing":
			ci.draw_line(Vector2(-2.2, 0), Vector2(2.2, 0), Color("#c9a24a"), 2.2, true)
			ci.draw_line(Vector2(-2.2, -0.5), Vector2(1.5, -0.5), Color("#f3dc94"), 0.8, true)
		"arm":
			Rig.flat_limb(ci, Vector2(-5, 0), Vector2(4, 0), 1.9, 1.4, coat.darkened(0.05))
			Rig.flat_ball(ci, Vector2(5.5, 0), 1.5, 1.4, skin)
			ci.draw_circle(Vector2(-5.5, 0), 1.6, gore)
		_:
			Art.ellipse(ci, Vector2.ZERO, 3.5, 2.5, gore)
			ci.draw_circle(Vector2(1, -0.5), 1.2, Color("#e8d6c8"))
