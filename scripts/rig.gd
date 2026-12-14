class_name Rig
extends RefCounted
## Painted characters. Each frame a small 3D skeleton is posed (walk cycle,
## two-bone IK for arms and legs, hip sway, shoulder counter-twist, breathing,
## cloth that trails) and projected through the game camera's tilt. Body parts
## are tapered, shaded forms with ink outlines, drawn back to front.
##
## Local space: ground plane in screen-aligned units (x right, y toward the
## viewer) plus height z. Facing f and side s are unit vectors on the ground.

const SQ := 0.72                       # how much the camera tilt squashes ground depth
const LIGHT := Vector2(-0.62, -0.78)   # screen direction the light comes from (upper left)
const GROUND_LIGHT := Vector2(-0.85, 0.3)
const INK := Color("#0b090a")

## Wardrobe: coat (jacket/top), shirt (under layer), pants, skin, hair, boot,
## accent, and how low the coat hangs (z of the hem; 12 = jacket at the waist).
const STYLE := {
	"p": {"coat": "#2c2c33", "shirt": "#141418", "pants": "#1d1d22", "skin": "#d6b096", "hair": "#141216", "boot": "#0f0e11", "accent": "#c8242a", "hem": 4.0},
	"g": {"coat": "#5f3d28", "shirt": "#857b6c", "pants": "#34465f", "skin": "#c48f6c", "hair": "#2a1c13", "boot": "#2b2019", "accent": "#3f3a35", "hem": 11.5},
	"s": {"coat": "#25303f", "shirt": "#3a4636", "pants": "#1b222d", "skin": "#b5856a", "hair": "#1c1712", "boot": "#121418", "accent": "#d9b23a", "hem": 11.5},
	"h": {"coat": "#4a5059", "shirt": "#2b2f35", "pants": "#2a2d33", "skin": "#c4977a", "hair": "#20232a", "boot": "#16181c", "accent": "#d6d6d0", "hem": 12.0},
	"b": {"coat": "#7c7468", "shirt": "#5d564c", "pants": "#2c2622", "skin": "#b07d61", "hair": "#b07d61", "boot": "#1d1815", "accent": "#7a1d16", "hem": 12.0},
	"a": {"coat": "#3a3f47", "shirt": "#c2c62e", "pants": "#262a31", "skin": "#c79a78", "hair": "#2c2219", "boot": "#1a1a1d", "accent": "#e8ec5a", "hem": 11.5},
	"B": {"coat": "#e9e3d6", "shirt": "#2a2522", "pants": "#ddd6c6", "skin": "#d6ad8e", "hair": "#cfccc6", "boot": "#3a2f28", "accent": "#c9a24a", "hem": 5.0},
	"d": {"coat": "#33271f", "shirt": "#4d3b2e", "pants": "#33271f", "skin": "#33271f", "hair": "#1d1612", "boot": "#1d1612", "accent": "#b0412c", "hem": 0.0},
}

var ci: CanvasItem
var f := Vector2(0, 1)
var s := Vector2(-1, 0)
var sc := 1.0
var alpha := 1.0
var outline := true
var items: Array = []
var fall_k := 0.0        # 0..1 toppling over along fall_g
var fall_g := Vector2.RIGHT
var psc := 1.0           # projection scale (sc also scales radii and strokes)
var pivot := Vector3.ZERO
var hk := 1.0            # local scale around pivot: the head is drawn smaller than it's modelled
var lift := 0.0          # whole figure airborne (thrown by a shot)


static var _styles := {}


## The wardrobe with its colours parsed once.
static func style(kind: String) -> Dictionary:
	if not _styles.has(kind):
		var src: Dictionary = STYLE.get(kind, STYLE["g"])
		var d := {}
		for k in src:
			d[k] = Color(src[k]) if src[k] is String else src[k]
		_styles[kind] = d
	return _styles[kind]


# ---------------------------------------------------------------- projection

func P(v: Vector3) -> Vector2:
	if hk != 1.0:
		v = pivot + (v - pivot) * hk
	v = _fallen(v)
	return Vector2(v.x, v.y * SQ - v.z - lift) * psc


## Rotate about the feet so the figure pitches over along fall_g.
func _fallen(v: Vector3) -> Vector3:
	if fall_k <= 0.0:
		return v
	var th := ease(fall_k, 2.2) * PI * 0.5
	var g := Vector2(v.x, v.y)
	var along := g.dot(fall_g)
	var rest := g - fall_g * along
	var a2 := along * cos(th) + v.z * sin(th)
	var z2 := v.z * cos(th) - along * sin(th)
	var ng := rest + fall_g * a2
	return Vector3(ng.x, ng.y, maxf(z2, -0.5))


func L(fw: float, sd: float, z: float) -> Vector3:
	var g := f * fw + s * sd
	return Vector3(g.x, g.y, z)


static func G(v: Vector2, z := 0.0) -> Vector3:
	return Vector3(v.x, v.y, z)


func c(col: Color) -> Color:
	return Color(col, col.a * alpha)


func depth(v: Vector3) -> float:
	if hk != 1.0:
		v = pivot + (v - pivot) * hk
	v = _fallen(v)
	return v.y + v.z * 0.02


# ---------------------------------------------------------------- primitives

func _push(d: float, cmds: Array) -> void:
	items.append({"d": d, "c": cmds})


static var _half := PackedVector2Array()
static var _circ := {}


## Unit circle with n points, built once.
static func _unit(n: int) -> PackedVector2Array:
	var u: PackedVector2Array = _circ.get(n, PackedVector2Array())
	if u.is_empty():
		for i in n:
			var t := TAU * i / n
			u.append(Vector2(cos(t), sin(t)))
		_circ[n] = u
	return u


static func capsule_pts(A: Vector2, B: Vector2, r0: float, r1: float) -> PackedVector2Array:
	if _half.is_empty():
		for i in 7:
			var t := -PI / 2.0 + PI * i / 6.0
			_half.append(Vector2(cos(t), sin(t)))
	var u := B - A
	if u.length() < 0.01:
		u = Vector2(0, 0.01)
	u = u.normalized()
	var n := u.orthogonal()
	# two half circles, placed by native transforms instead of trig per point
	var pts := Transform2D(u * r1, n * r1, B) * _half
	pts.append_array(Transform2D(-u * r0, -n * r0, A) * _half)
	return pts


static func ellipse_pts(C: Vector2, rx: float, ry: float, n := 16) -> PackedVector2Array:
	return Transform2D(Vector2(rx, 0), Vector2(0, ry), C) * _unit(n)


## A tapered limb segment: outline, fill, a shadow band on the side away
## from the light and a thin highlight on the lit side.
func limb_cmds(a: Vector3, b: Vector3, r0: float, r1: float, col: Color) -> Array:
	var A := P(a)
	var B := P(b)
	r0 *= sc
	r1 *= sc
	var u := (B - A)
	var n := u.orthogonal().normalized() if u.length() > 0.01 else Vector2.RIGHT
	if n.dot(LIGHT) < 0.0:
		n = -n
	var cmds: Array = []
	if outline:
		cmds.append(["cpoly", capsule_pts(A, B, r0 + 0.8 * sc, r1 + 0.8 * sc), c(INK)])
	cmds.append(["cpoly", capsule_pts(A, B, r0, r1), c(col)])
	cmds.append(["line", A - n * r0 * 0.5, B - n * r1 * 0.5, c(Color(col.darkened(0.38), 0.75)), (r0 + r1) * 0.5])
	cmds.append(["line", A + n * r0 * 0.45, B + n * r1 * 0.45, c(Color(col.lightened(0.28), 0.5)), (r0 + r1) * 0.2])
	return cmds


func limb(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, bias := 0.0) -> void:
	_push(depth((a + b) * 0.5) + bias, limb_cmds(a, b, r0, r1, col))


## A rounded form (head, joint, hand): dark body, lit face shifted toward the
## light, and a soft specular dab.
func ball_cmds(at: Vector3, rx: float, ry: float, col: Color, shine := 0.35) -> Array:
	var C := P(at)
	rx *= sc
	ry *= sc
	var cmds: Array = []
	if outline:
		cmds.append(["cpoly", ellipse_pts(C, rx + 0.8 * sc, ry + 0.8 * sc), c(INK)])
	cmds.append(["cpoly", ellipse_pts(C, rx, ry), c(col.darkened(0.34))])
	cmds.append(["cpoly", ellipse_pts(C + LIGHT * Vector2(rx, ry) * 0.2, rx * 0.84, ry * 0.84), c(col)])
	if shine > 0.0:
		cmds.append(["cpoly", ellipse_pts(C + LIGHT * Vector2(rx, ry) * 0.48, rx * 0.3, ry * 0.24, 10), c(Color(col.lightened(0.45), shine))])
	return cmds


func ball(at: Vector3, rx: float, ry: float, col: Color, bias := 0.0, shine := 0.35) -> void:
	_push(depth(at) + bias, ball_cmds(at, rx, ry, col, shine))


## A box-like block from a bottom ring to a top ring (torso, coat skirt,
## hips). Visible faces are shaded by how they turn to the light, so the
## form reads as solid from any facing.
func block_cmds(cb: Vector3, ct: Vector3, fb: Vector2, sb: Vector2, ft: Vector2, st: Vector2, w0: float, d0: float, w1: float, d1: float, col: Color, top: bool) -> Array:
	var bot: Array = []
	var tp: Array = []
	for q in [[1.0, 1.0], [1.0, -1.0], [-1.0, -1.0], [-1.0, 1.0]]:
		var gb: Vector2 = fb * d0 * q[0] + sb * w0 * q[1]
		var gt: Vector2 = ft * d1 * q[0] + st * w1 * q[1]
		bot.append(cb + G(gb))
		tp.append(ct + G(gt))
	var all := PackedVector2Array()
	for v in bot + tp:
		all.append(P(v))
	var hull := Geometry2D.convex_hull(all)
	var cmds: Array = []
	if outline:
		cmds.append(["outline", hull, c(INK), 1.7 * sc])
	cmds.append(["cpoly", hull, c(col.darkened(0.42))])
	# faces: front, left, back, right with their outward ground normals
	var normals := [fb, -sb, -fb, sb]
	var faces: Array = []
	for i in 4:
		var j := (i + 1) % 4
		var nrm: Vector2 = normals[i]
		if nrm.y < -0.08:
			continue
		var lit := clampf(nrm.normalized().dot(GROUND_LIGHT) * 0.5 + 0.5, 0.0, 1.0)
		var fc := col.darkened(0.36 - 0.36 * lit) if lit < 0.5 else col.lightened((lit - 0.5) * 0.22)
		faces.append([nrm.y, PackedVector2Array([P(bot[i]), P(bot[j]), P(tp[j]), P(tp[i])]), fc])
	faces.sort_custom(func(x, y): return x[0] < y[0])
	for fa in faces:
		cmds.append(["poly", fa[1], c(fa[2])])
	if top:
		cmds.append(["poly", PackedVector2Array([P(tp[0]), P(tp[1]), P(tp[2]), P(tp[3])]), c(col.lightened(0.08))])
	return cmds


## A point on the front face of a block: u across (-1..1), v up (0..1).
func face_pt(cb: Vector3, ct: Vector3, fb: Vector2, sb: Vector2, ft: Vector2, st: Vector2, w0: float, d0: float, w1: float, d1: float, u: float, v: float, out := 0.15) -> Vector2:
	var b := cb + G(fb * (d0 + out) + sb * w0 * u)
	var t := ct + G(ft * (d1 + out) + st * w1 * u)
	return P(b.lerp(t, v))


func flush() -> void:
	items.sort_custom(func(x, y): return x["d"] < y["d"])
	var tb := Tris.new()
	for it in items:
		for cm in it["c"]:
			match cm[0]:
				"poly":
					tb.draw_colored_polygon(cm[1], cm[2])
				"cpoly":
					tb.fan(cm[1], cm[2])
				"mesh":
					tb.add_mesh(cm[1], cm[2], cm[3])
				"outline":
					# ink rim: the hull pushed out by the stroke width
					var h: PackedVector2Array = cm[1]
					if h.size() >= 3:
						var cen := Vector2.ZERO
						for v in h:
							cen += v
						cen /= h.size()
						var grown := PackedVector2Array()
						grown.resize(h.size())
						for i in h.size():
							grown[i] = h[i] + (h[i] - cen).normalized() * cm[3] * 0.6
						tb.draw_colored_polygon(grown, cm[2])
				"line":
					tb.draw_line(cm[1], cm[2], cm[3], cm[4])
				"circle":
					tb.draw_circle(cm[1], cm[2], cm[3])
	items.clear()
	tb.commit(ci)


# ---------------------------------------------------------------- IK

## Two-bone IK: the middle joint for a chain a -> b with segment lengths
## l1, l2, bending toward hint.
static func ik(a: Vector3, b: Vector3, l1: float, l2: float, hint: Vector3) -> Vector3:
	var d := b - a
	var dl := clampf(d.length(), 0.01, l1 + l2 - 0.02)
	var dn := d.normalized() if d.length() > 0.001 else Vector3(0, 0, -1)
	var x := (l1 * l1 - l2 * l2 + dl * dl) / (2.0 * dl)
	var h := sqrt(maxf(0.0, l1 * l1 - x * x))
	var perp := hint - dn * hint.dot(dn)
	if perp.length() < 0.001:
		perp = Vector3(0, 0, 1)
	return a + dn * x + perp.normalized() * h


## Stride phase per pixel travelled at a normalised speed, so a planted foot
## moves back exactly as fast as the body moves forward (no skating).
static func gait_rate(spd: float) -> float:
	spd = clampf(spd, 0.0, 1.0)
	var run := clampf((spd - 0.5) / 0.5, 0.0, 1.0)
	var stride := maxf(3.2, 4.6 * spd + 3.6 * run)
	return 1.0 / (stride * 1.15)


static func rot(v: Vector2, a: float) -> Vector2:
	return v.rotated(a)


# ---------------------------------------------------------------- humans

## Entry point used by Art.figure. Same options as before:
## scale, alpha, body, trim, ghost, gun, shield, held, move, swing,
## swing_kind, charge, throw, kick, dash, recoil, stun.
static func human(canvas: CanvasItem, dir: Vector2, walk: float, kind: String, o: Dictionary) -> void:
	var r := Rig.new()
	r.ci = canvas
	r._human(dir, walk, kind, o)


func _human(dir: Vector2, walk: float, kind: String, o: Dictionary) -> void:
	sc = o.get("scale", 1.0)
	psc = sc
	alpha = o.get("alpha", 1.0)
	_setup_fall(o)
	lift = float(o.get("lift", 0.0))
	var ghost: bool = o.get("ghost", false)
	outline = alpha > 0.3
	var fd := Vector2(dir.x, dir.y / SQ)
	f = fd.normalized() if fd.length() > 0.01 else Vector2(0, 1)
	s = Vector2(-f.y, f.x)
	var st: Dictionary = style(kind)
	var coat := Color(st["coat"])
	var shirt := Color(st["shirt"])
	var pants := Color(st["pants"])
	var skin := Color(st["skin"])
	var hair := Color(st["hair"])
	var boot := Color(st["boot"])
	var accent := Color(st["accent"])
	if o.has("body"):
		var bo: Color = o["body"]
		coat = Color(bo, 1.0)
		shirt = coat.darkened(0.2)
		pants = coat.darkened(0.3)
		skin = coat
		boot = coat.darkened(0.3)
		alpha *= bo.a
	var trim: Color = o.get("trim", accent)
	var big := kind == "b"
	var wide := 1.32 if big else (1.1 if kind == "h" else 1.0)
	var t := Time.get_ticks_msec() / 1000.0
	var seed := float(kind.unicode_at(0)) * 1.7
	var mv: Vector2 = o.get("move", Vector2.ZERO)
	var spd := clampf(mv.length(), 0.0, 1.0)
	var mg := Vector2(mv.x, mv.y / SQ)
	var md := mg.normalized() if spd > 0.05 else f
	var swing: float = o.get("swing", -1.0)
	var sk: String = o.get("swing_kind", "slash")
	var dashing: bool = o.get("dash", false)
	var kick: float = o.get("kick", -1.0)
	var stun: float = o.get("stun", 0.0)
	var slump: float = o.get("slump", 0.0)        # 0..1 knees giving way (dying on its feet)
	var flail: float = o.get("flail", 0.0)        # 0..1 arms thrown up (blown off its feet)
	var headless: bool = o.get("headless", false)
	var legs_only: bool = o.get("legs_only", false)
	var idle := 1.0 - spd
	var breathe := sin(t * 2.1 + seed) * idle
	var run := clampf((spd - 0.5) / 0.5, 0.0, 1.0)

	# ground shadow, soft-edged; it stays on the floor when the body is airborne
	if not ghost:
		var sh := Color(0, 0, 0, 0.42 * alpha / (1.0 + lift * 0.08))
		canvas_ellipse(Vector2(0, lift * psc * 0.0), 10.5 * wide * sc, 4.0 * sc, sh)
		canvas_ellipse(Vector2.ZERO, 7.0 * wide * sc, 2.6 * sc, Color(0, 0, 0, 0.25 * alpha))

	# --- lower body faces where it's going; running backwards, it backpedals
	var back_pedal := spd > 0.2 and md.dot(f) < -0.35
	var leg_f := f
	if spd > 0.15 and not dashing:
		var want := -md if back_pedal else md
		leg_f = f.slerp(want, clampf(spd * 1.6, 0.0, 1.0)).normalized()
	var leg_s := Vector2(-leg_f.y, leg_f.x)
	var stride_dir := md * (-1.0 if back_pedal else 1.0)

	# --- melee phases: coil (anticipation), strike, follow-through
	var coil := 0.0
	var strike := 0.0
	var follow := 0.0
	if swing >= 0.0:
		var u := clampf(swing, 0.0, 1.0)
		coil = ease(clampf(u / 0.2, 0.0, 1.0), 0.5) * (1.0 - clampf((u - 0.2) / 0.12, 0.0, 1.0))
		strike = smoothstep(0.18, 0.42, u)
		follow = smoothstep(0.42, 1.0, u)
	var charging := o.has("charge")
	var chg: float = float(o.get("charge", 0.0))

	# --- pelvis: height, bob on footfalls, sway, lean
	var ph0 := walk
	var bob := (1.0 - absf(sin(ph0))) * (0.55 * spd + 0.9 * run)
	var hip_z := 14.7 - 0.5 * spd - 1.5 * run + bob
	hip_z += sin(t * 0.9 + seed) * 0.15 * idle
	if dashing:
		hip_z = 12.0
	if swing >= 0.0:
		hip_z -= 1.4 * strike * (1.0 - follow * 0.6) + 0.5 * coil
		if sk == "spin":
			hip_z -= 2.2
		elif sk == "heavy":
			hip_z -= 2.8 * strike * (1.0 - follow * 0.5)
	if charging:
		hip_z -= 1.2 * chg
	hip_z -= slump * 7.5
	if kind == "B":
		hip_z += 0.4
	var weight := s * sin(t * 0.9 + seed) * 0.5 * idle
	var sway := leg_s * sin(walk) * 0.6 * spd + weight
	var pel_yaw := sin(walk) * 0.2 * spd
	# lean: forward with speed, into acceleration, back against braking
	var acc: Vector2 = o.get("accel", Vector2.ZERO)
	var acc_g := Vector2(acc.x, acc.y / SQ)
	var lean := md * (1.0 * spd + 2.4 * run) + acc_g * 2.2
	if back_pedal:
		lean = -lean * 0.4
	if swing >= 0.0:
		lean += f * (3.2 * strike * (1.0 - follow * 0.7) - 1.8 * coil)
		if sk == "heavy":
			lean += f * 2.0 * strike
	if dashing:
		lean += md * 4.5
	var rec: Vector2 = o.get("recoil", Vector2.ZERO)
	if rec != Vector2.ZERO:
		lean += Vector2(rec.x, rec.y / SQ) * 5.0
	if charging:
		lean -= f * 1.8 * chg
	if stun > 0.0:
		lean += Vector2(sin(t * 5.0), cos(t * 4.3)) * 1.6
	lean += f * slump * 3.5
	var step := f * (2.5 * strike * (1.0 - follow * 0.6)) if swing >= 0.0 else Vector2.ZERO
	var c0 := G(sway + step, hip_z)
	var fp := leg_f.rotated(pel_yaw)
	var sp := leg_s.rotated(pel_yaw)

	# --- chest twists toward the aim and winds into blows
	var ch_yaw := -pel_yaw * 0.9
	if swing >= 0.0 or charging:
		match sk:
			"back":
				ch_yaw = 1.0 * coil + lerpf(0.9, -0.9, strike) * (1.0 - follow * 0.4)
			"heavy":
				ch_yaw = -0.6 * coil + lerpf(-0.5, 0.35, strike)
			"spin":
				ch_yaw = 0.35
			_:
				ch_yaw = -1.0 * coil + lerpf(-0.9, 0.9, strike) * (1.0 - follow * 0.4)
		if charging:
			ch_yaw = -0.9 + sin(t * 40.0) * 0.04 * chg
	var fc := f.rotated(ch_yaw)
	var scs := s.rotated(ch_yaw)
	var torso_h := 12.0 + breathe * 0.25 - slump * 1.5
	var ct := c0 + G(lean, torso_h)
	if big:
		ct.z += 0.6

	# --- legs (under a long coat they sit behind it)
	var hem: float = float(st["hem"]) * 1.17
	var leg_bias := -3.0 if hem < 11.0 else 0.0
	var stance := 2.2 + 0.4 * (1.0 - spd)
	for k in [-1.0, 1.0]:
		var hipj: Vector3 = c0 + G(sp * k * 2.2 * wide, -0.6)
		var ph: float = walk + (PI if k > 0.0 else 0.0)
		var stride := 4.6 * spd + 3.6 * run
		var swing_leg := maxf(0.0, cos(ph))           # foot travelling forward, off the ground
		var base: Vector2 = Vector2(sway.x, sway.y) * 0.3 + leg_s * k * stance * wide + stride_dir * sin(ph) * stride
		var lift_z := swing_leg * (2.0 * spd + 3.2 * run)
		# running: heel kicks up behind before the knee drives through
		lift_z += run * 3.2 * swing_leg * maxf(0.0, -sin(ph))
		var ank := G(base, 1.3 + lift_z)
		var knee_hint := G(leg_f * 1.0 + leg_s * k * 0.12, 0.0)
		if dashing:
			ank = G(leg_s * k * 2.6 + md * k * 6.5, 1.3 + (2.5 if k > 0.0 else 0.0))
		if swing >= 0.0:
			# a split stance: lead foot steps in, rear foot braces
			var lead := 1.0 if k > 0.0 else -1.0
			ank = G(Vector2(base.x, base.y) + f * lead * (2.8 * strike + 1.0 * coil) * (1.0 - follow * 0.5) + step * (0.6 if k > 0.0 else 0.0), 1.3)
			if sk == "spin":
				ank = G(leg_s * k * 4.0, 1.3)
		if charging:
			ank = G(leg_s * k * 3.0 + f * k * 2.5 * chg, 1.3)
		if slump > 0.0:
			# knees fold forward and down; feet stay put
			knee_hint = G(f * 2.0 + leg_s * k * 0.5, -0.5)
			ank = G(leg_s * k * 2.4 + f * k * 0.6, 1.3)
		if kick >= 0.0 and k > 0.0:
			var ext := sin(clampf(kick, 0.0, 1.0) * PI)
			ank = G(leg_s * k * 1.2 + f * 15.0 * ext, 1.3 + 9.0 * ext)
		var knee := ik(hipj, ank, 7.3, 7.3, knee_hint)
		limb(hipj, knee, 2.15 * wide, 1.6 * wide, pants, leg_bias)
		limb(knee, ank, 1.6 * wide, 1.1 * wide, pants, leg_bias)
		# the foot rolls: toe down while it's in the air, flat on the ground
		var fdir := leg_f if not (kick >= 0.0 and k > 0.0) else f
		var toe_z := -0.7 - swing_leg * 1.2 * run
		var toe := ank + G(fdir * 3.4, toe_z)
		limb(ank + G(-fdir * 0.7, -0.4), toe, 1.4 * wide, 1.15 * wide, boot, 0.01 + leg_bias)

	if legs_only:
		# cut at the waist: a red stump on top of the hips
		var top := c0 + G(Vector2.ZERO, 1.2)
		var cmds := block_cmds(c0 + G(Vector2.ZERO, -1.2), top, fp, sp, fp, sp, 3.0 * wide, 2.0, 3.1 * wide, 2.1, pants, true)
		cmds.append(["cpoly", ellipse_pts(P(top), 3.0 * sc, 1.6 * sc, 12), c(Color("#7a0b1e"))])
		cmds.append(["cpoly", ellipse_pts(P(top) + Vector2(0, -0.3) * sc, 1.6 * sc, 0.8 * sc, 10), c(Color("#d9c2b0"))])
		_push(depth(c0) + 0.2, cmds)
		flush()
		return

	# --- coat skirt / long coat that trails when you move
	if hem < 11.0:
		var trail := md * (1.8 + 4.5 * spd) * -1.0
		var flap := sin(walk * 2.0) * 0.7 * spd + sin(t * 1.7 + seed) * 0.25
		if swing >= 0.0:
			trail -= f * 3.0 * strike + fc.orthogonal() * 2.0 * strike * (1.0 if sk != "back" else -1.0)
		var cb := G(trail + s * flap + lean * 0.3, hem - slump * 4.0)
		var top := c0 + G(Vector2.ZERO, 0.4)
		var wb := 4.2 * wide + 1.4 * spd + 1.0 * strike
		var cmds := block_cmds(cb, top, f, s, fp, sp, wb, 3.2, 3.4 * wide, 2.3, coat.darkened(0.08), false)
		if f.y > -0.1:
			var a0 := face_pt(cb, top, f, s, fp, sp, wb, 3.2, 3.4 * wide, 2.3, -0.18, 0.0)
			var a1 := face_pt(cb, top, f, s, fp, sp, wb, 3.2, 3.4 * wide, 2.3, 0.18, 0.0)
			var a2 := face_pt(cb, top, f, s, fp, sp, wb, 3.2, 3.4 * wide, 2.3, 0.05, 0.95)
			cmds.append(["poly", PackedVector2Array([a0, a1, a2]), c(shirt.darkened(0.2))])
		_push(depth(c0) + 0.1, cmds)

	# --- torso
	var tbase := c0 + G(Vector2.ZERO, -0.8)
	var w0 := 3.0 * wide
	var d0 := 2.0 * wide * (1.3 if big else 1.0)
	var w1 := 4.3 * wide
	var d1 := 2.3 * wide
	var tcmds := block_cmds(tbase, ct, fp, sp, fc, scs, w0, d0, w1, d1, coat, true)
	var front := f.y > -0.12
	_torso_details(tcmds, kind, tbase, ct, fp, sp, fc, scs, w0, d0, w1, d1, front, coat, shirt, accent, trim)
	_push(depth(c0 + G(Vector2.ZERO, 6.0)), tcmds)

	# --- arms
	var pose := {"coil": coil, "strike": strike, "follow": follow, "flail": flail, "slump": slump, "lean": lean}
	_arms(kind, o, c0, ct, fc, scs, w1, md, spd, run, walk, coat, skin, trim, wide, pose)

	# --- head: steadied against the bob, turned a touch further toward the aim
	var head := ct + G(lean * 0.2 + fc * 0.3 * slump, 4.5 + (0.4 if big else 0.0) - bob * 0.3 - slump * 1.2)
	if stun > 0.0:
		head += G(Vector2(sin(t * 6.0), cos(t * 5.0)) * 0.6, 0.0)
	if headless:
		var neck := ct + G(Vector2.ZERO, 1.2)
		_push(depth(neck) + 0.05, [
			["cpoly", ellipse_pts(P(neck), 1.9 * sc, 1.0 * sc, 10), c(Color("#7a0b1e"))],
			["cpoly", ellipse_pts(P(neck) + Vector2(0, -0.2) * sc, 0.8 * sc, 0.45 * sc, 8), c(Color("#e8d8c8"))],
		])
	else:
		limb(ct + G(Vector2.ZERO, 0.2), head + G(Vector2.ZERO, -2.2), 1.25 * wide, 1.1 * wide, skin.darkened(0.12), 0.05)
		# the head is modelled at the old size and drawn smaller: adult proportions
		pivot = head
		hk = 0.74
		sc = psc * hk
		_head(kind, head, skin, hair, accent, trim, big)
		hk = 1.0
		sc = psc
	if kind == "p":
		_scarf(ct, md, spd, walk, accent)
	flush()
	if stun > 0.0:
		var hp := P(head + G(Vector2.ZERO, 6.0))
		for i in 3:
			var ang := t * 5.0 + i * TAU / 3.0
			var q := hp + Vector2(cos(ang) * 8.0, sin(ang) * 3.0) * sc
			_star(q, 2.2 * sc, Color(1.0, 0.92, 0.7, 0.95 * alpha))


func _setup_fall(o: Dictionary) -> void:
	if o.has("fall"):
		fall_k = clampf(o["fall"], 0.0, 1.0)
		var fd: Vector2 = o.get("fall_dir", Vector2.RIGHT)
		fall_g = Vector2(fd.x, fd.y / SQ).normalized()


func canvas_ellipse(C: Vector2, rx: float, ry: float, col: Color) -> void:
	ci.draw_colored_polygon(ellipse_pts(C, rx, ry, 20), col)


func _star(q: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var rr := r if i % 2 == 0 else r * 0.35
		pts.append(q + Vector2.from_angle(i * TAU / 8.0) * rr)
	ci.draw_colored_polygon(pts, col)


func _torso_details(cmds: Array, kind: String, tb: Vector3, ct: Vector3, fb: Vector2, sb: Vector2, ft: Vector2, stt: Vector2, w0: float, d0: float, w1: float, d1: float, front: bool, coat: Color, shirt: Color, accent: Color, trim: Color) -> void:
	var fpt := func(u: float, v: float) -> Vector2:
		return face_pt(tb, ct, fb, sb, ft, stt, w0, d0, w1, d1, u, v)
	if not front:
		# a back seam and a collar
		cmds.append(["line", P(tb.lerp(ct, 0.1) + G(-fb * (d0 + 0.1))), P(ct + G(-ft * (d1 + 0.1), -0.6)), c(Color(coat.darkened(0.45), 0.6)), 0.8 * sc])
		return
	match kind:
		"p":
			# open long coat: dark shirt down the middle, lapels
			cmds.append(["poly", PackedVector2Array([fpt.call(-0.3, 0.0), fpt.call(0.3, 0.0), fpt.call(0.42, 1.0), fpt.call(-0.42, 1.0)]), c(shirt)])
			cmds.append(["poly", PackedVector2Array([fpt.call(-0.42, 1.0), fpt.call(-0.05, 0.55), fpt.call(-0.62, 0.92)]), c(coat.lightened(0.12))])
			cmds.append(["poly", PackedVector2Array([fpt.call(0.42, 1.0), fpt.call(0.05, 0.55), fpt.call(0.62, 0.92)]), c(coat.lightened(0.06))])
		"g":
			# leather jacket: zip, tee at the collar, a belt below
			cmds.append(["poly", PackedVector2Array([fpt.call(-0.3, 0.82), fpt.call(0.3, 0.82), fpt.call(0.0, 1.0)]), c(shirt)])
			cmds.append(["line", fpt.call(0.06, 0.05), fpt.call(0.04, 0.85), c(Color(coat.lightened(0.35), 0.7)), 0.7 * sc])
			cmds.append(["line", fpt.call(-0.9, 0.05), fpt.call(0.9, 0.05), c(Color(INK, 0.8)), 1.2 * sc])
		"s":
			# plate carrier with pouches
			cmds.append(["poly", PackedVector2Array([fpt.call(-0.75, 0.15), fpt.call(0.75, 0.15), fpt.call(0.7, 0.85), fpt.call(-0.7, 0.85)]), c(shirt)])
			for u in [-0.45, 0.0, 0.45]:
				var p0: Vector2 = fpt.call(u - 0.17, 0.2)
				var p1: Vector2 = fpt.call(u + 0.17, 0.2)
				var p2: Vector2 = fpt.call(u + 0.17, 0.45)
				var p3: Vector2 = fpt.call(u - 0.17, 0.45)
				cmds.append(["poly", PackedVector2Array([p0, p1, p2, p3]), c(shirt.lightened(0.12))])
			cmds.append(["line", fpt.call(-0.2, 0.75), fpt.call(0.2, 0.75), c(Color(trim, 0.8)), 0.9 * sc])
		"h":
			# chest plate
			cmds.append(["poly", PackedVector2Array([fpt.call(-0.7, 0.3), fpt.call(0.7, 0.3), fpt.call(0.8, 0.95), fpt.call(0.0, 1.0), fpt.call(-0.8, 0.95)]), c(coat.lightened(0.15))])
			cmds.append(["line", fpt.call(-0.6, 0.62), fpt.call(0.6, 0.62), c(Color(INK, 0.5)), 0.8 * sc])
			cmds.append(["line", fpt.call(-0.9, 0.06), fpt.call(0.9, 0.06), c(Color(INK, 0.8)), 1.4 * sc])
		"a":
			# hi-vis vest with reflective bands
			cmds.append(["poly", PackedVector2Array([fpt.call(-0.95, 0.0), fpt.call(0.95, 0.0), fpt.call(0.85, 1.0), fpt.call(0.25, 1.0), fpt.call(0.0, 0.7), fpt.call(-0.25, 1.0), fpt.call(-0.85, 1.0)]), c(shirt)])
			for v in [0.25, 0.5]:
				cmds.append(["line", fpt.call(-0.95, v), fpt.call(0.95, v), c(Color("#e6eadc")), 1.3 * sc])
		"b":
			# butcher's apron, bib to thigh, stained
			var lo: Vector2 = face_pt(tb + G(Vector2.ZERO, -4.5), ct, fb, sb, ft, stt, w0, d0, w1, d1, 0.0, 0.0)
			var ap := PackedVector2Array([fpt.call(-0.55, 0.95), fpt.call(0.55, 0.95), fpt.call(0.85, 0.45), fpt.call(0.85, 0.0), lo + (fpt.call(0.85, 0.0) - fpt.call(0.0, 0.0)), lo + (fpt.call(-0.85, 0.0) - fpt.call(0.0, 0.0)), fpt.call(-0.85, 0.0), fpt.call(-0.85, 0.45)])
			cmds.append(["poly", ap, c(Color("#cfc6b3"))])
			cmds.append(["cpoly", ellipse_pts(fpt.call(0.25, 0.35), 2.6 * sc, 2.0 * sc, 10), c(Color("#6e1712", 0.85))])
			cmds.append(["cpoly", ellipse_pts(fpt.call(-0.3, 0.1), 1.6 * sc, 1.3 * sc, 10), c(Color("#7a1d16", 0.7))])
		"B":
			# white suit: dark shirt in a deep V, gold pocket square
			cmds.append(["poly", PackedVector2Array([fpt.call(-0.42, 1.0), fpt.call(0.42, 1.0), fpt.call(0.0, 0.45)]), c(shirt)])
			cmds.append(["line", fpt.call(-0.42, 1.0), fpt.call(0.0, 0.45), c(Color(coat.darkened(0.3), 0.8)), 0.8 * sc])
			cmds.append(["line", fpt.call(0.42, 1.0), fpt.call(0.0, 0.45), c(Color(coat.darkened(0.3), 0.8)), 0.8 * sc])
			cmds.append(["line", fpt.call(-0.62, 0.78), fpt.call(-0.38, 0.8), c(trim), 1.2 * sc])
			for v in [0.3, 0.15]:
				cmds.append(["circle", fpt.call(0.0, v), 0.5 * sc, c(trim)])


## Blade pose for a blow at progress u: [angle offset from facing, reach, height].
## Keyed poses: rest -> coil (anticipation) -> strike (fast) -> settle.
static func swing_pose(sk: String, u: float) -> Vector3:
	var keys: Array
	match sk:
		"back":
			keys = [Vector3(0.7, 8.0, 0.5), Vector3(2.3, 7.0, 1.5), Vector3(-2.0, 10.5, 0.0), Vector3(-1.4, 9.0, -1.0)]
		"heavy":
			keys = [Vector3(-0.6, 7.0, 4.0), Vector3(-0.3, 3.0, 11.0), Vector3(0.15, 12.5, -9.0), Vector3(0.1, 10.0, -6.0)]
		"spin":
			keys = [Vector3(1.3, 11.5, -1.0), Vector3(1.3, 11.5, -1.0), Vector3(1.3, 11.5, -1.0), Vector3(1.0, 10.0, -1.5)]
		_:
			keys = [Vector3(-0.7, 8.0, 0.5), Vector3(-2.4, 7.0, 1.8), Vector3(1.9, 10.5, -0.5), Vector3(1.35, 9.0, -1.2)]
	u = clampf(u, 0.0, 1.0)
	if u < 0.2:
		return keys[0].lerp(keys[1], ease(u / 0.2, 0.45))
	if u < 0.42:
		var k := (u - 0.2) / 0.22
		return keys[1].lerp(keys[2], k * k * (3.0 - 2.0 * k))
	return keys[2].lerp(keys[3], ease((u - 0.42) / 0.58, 0.5))


func _arms(kind: String, o: Dictionary, c0: Vector3, ct: Vector3, fc: Vector2, scs: Vector2, w1: float, md: Vector2, spd: float, run: float, walk: float, coat: Color, skin: Color, trim: Color, wide: float, pose: Dictionary) -> void:
	var sleeve := coat.darkened(0.05)
	var glove := skin if not (kind == "s" or kind == "h") else Color("#1c1d21")
	if o.has("body"):
		glove = coat
	var swing: float = o.get("swing", -1.0)
	var sk: String = o.get("swing_kind", "slash")
	var held: String = o.get("held", "")
	var chest := G(Vector2(ct.x, ct.y), ct.z - 3.0)
	var targets := {}
	var hints := {}
	var blade := false
	var gun: bool = o.get("gun", false)
	var throwing := o.has("throw")
	var charging := o.has("charge")
	var strike: float = pose["strike"]
	var flail: float = pose["flail"]
	var slump: float = pose["slump"]
	var t := Time.get_ticks_msec() / 1000.0
	for k in [-1.0, 1.0]:
		var shj: Vector3 = ct + G(scs * k * (w1 + 0.3), -1.4)
		var ph: float = walk + (0.0 if k > 0.0 else PI)
		# walking: loose counter-swing. running: elbows bent ~90 degrees, fists pump
		var swing_f := -sin(ph)
		var walk_hand: Vector3 = shj + G(md * swing_f * 3.2 * spd + scs * k * 0.8 - fc * 0.3, -11.6 + spd * 0.6)
		var run_hand: Vector3 = shj + G(md * swing_f * 4.6 + scs * k * 0.4 + md * 1.5, -7.2 + maxf(0.0, swing_f) * 3.0)
		targets[k] = walk_hand.lerp(run_hand, run)
		hints[k] = G(-fc * 1.0 + scs * k * 0.35, -0.4).lerp(G(-md * 1.0 + scs * k * 0.25, -0.6), run)
	if gun and not throwing:
		var gz := 20.5
		var one_hand := run > 0.35
		targets[1.0] = G(Vector2(c0.x, c0.y) + f * 9.5 + s * 0.8, gz) if one_hand else G(Vector2(c0.x, c0.y) + f * 8.0 + s * 0.6, gz)
		hints[1.0] = G(-f * 0.4 + s * 1.0, -1.0)
		if not one_hand:
			targets[-1.0] = G(Vector2(c0.x, c0.y) + f * 6.8 - s * 0.2, gz - 0.6)
			hints[-1.0] = G(-f * 0.4 - s * 1.0, -1.0)
	var tip := Vector3.ZERO
	var hand_b := Vector3.ZERO
	if swing >= 0.0 or charging:
		var pz := swing_pose(sk if not charging else "heavy", swing if not charging else 0.2)
		if charging:
			pz.z += sin(t * 38.0) * 0.4 * float(o["charge"])
		var ang := f.angle() + pz.x
		var dirv := Vector2.from_angle(ang)
		hand_b = chest + G(dirv * pz.y, pz.z)
		targets[1.0] = hand_b
		hints[1.0] = G(-dirv * 0.6 + Vector2(-dirv.y, dirv.x) * 0.3, -1.0)
		# the off hand flies back for balance as the blow lands
		targets[-1.0] = chest + G(-fc * (1.5 + 3.5 * strike) - scs * (3.0 + 2.0 * strike), -1.5 + 1.5 * strike)
		hints[-1.0] = G(-scs, -0.5)
		if sk == "heavy" or charging:
			targets[-1.0] = hand_b + G(-dirv * 1.6, -0.6)
		blade = true
		var shoulder: Vector3 = ct + G(scs * (w1 + 0.3), -1.4)
		var bd3 := (hand_b - shoulder)
		if sk != "heavy" and not charging:
			bd3 = G(dirv, -0.15)
		tip = hand_b + bd3.normalized() * 15.5
	elif throwing:
		var tk: float = clampf(o["throw"], 0.0, 1.0)
		var ta := f.angle() + lerpf(-2.6, 0.2, ease(tk, 0.3))
		targets[1.0] = chest + G(Vector2.from_angle(ta) * 10.0, 3.5 * (1.0 - tk))
		targets[-1.0] = chest + G(fc * 8.0, 0.5)
	if o.get("shield", false):
		targets[-1.0] = G(Vector2(c0.x, c0.y) + f * 7.0 - s * 1.0, 16.5)
	if o.get("roar", false):
		var shake := sin(t * 25.0) * 0.6
		for k in [-1.0, 1.0]:
			targets[k] = ct + G(scs * k * 9.0 + fc * 2.0, 4.5 + shake)
			hints[k] = G(scs * k, -1.0)
	if o.get("reach", false):
		targets[1.0] = chest + G(f * 11.0 + s * 1.0, 1.5)
	for k in [-1.0, 1.0]:
		var shj: Vector3 = ct + G(scs * k * (w1 + 0.3), -1.4)
		if flail > 0.0:
			# thrown off its feet: arms fly up and trail behind the body
			targets[k] = (targets[k] as Vector3).lerp(shj + G(-f * 3.5 + scs * k * 4.5, 8.5), flail)
			hints[k] = G(scs * k, 0.5)
		if slump > 0.0:
			targets[k] = (targets[k] as Vector3).lerp(shj + G(fc * 3.0 + scs * k * 1.6, -11.0), slump)
		var hand: Vector3 = targets[k]
		var elbow := ik(shj, hand, 6.4, 6.0, hints[k])
		ball(shj, 1.6 * wide, 1.45 * wide, sleeve, 0.02, 0.15)
		limb(shj, elbow, 1.55 * wide, 1.3 * wide, sleeve)
		limb(elbow, hand, 1.3 * wide, 1.0 * wide, sleeve, 0.01)
		ball(hand, 1.2 * wide, 1.1 * wide, glove, 0.03, 0.25)
		if k > 0.0 and held != "" and not blade and not gun:
			var hd := (f * 0.55 + md * 0.2).normalized()
			var end := hand + G(hd * 6.0, -11.0)
			if run > 0.3:
				end = hand + G(-md * 4.0, 9.0)       # bat over the shoulder at a run
			if held == "bat":
				limb(hand + G(-hd * 1.0, 1.5), end, 0.9, 1.5, Color("#6b4a30"), 0.04)
			else:
				limb(hand, end, 0.7, 0.7, Color("#6c7380"), 0.04)
	if blade:
		_blade(hand_b, tip, swing, sk, charging)
	elif gun and not throwing:
		var grip: Vector3 = targets[1.0]
		var ln := 9.0 if kind == "p" else (13.0 if kind == "s" else 11.0)
		var muzzle := grip + G(f * ln, 0.5)
		var cmds: Array = []
		if kind == "s":
			cmds.append(["line", P(grip - G(f * 5.0, 0.2)), P(grip), c(INK), 2.6 * sc])
		cmds.append(["line", P(grip - G(f * 1.0)), P(muzzle), c(INK), 3.2 * sc])
		cmds.append(["line", P(grip), P(muzzle), c(Color("#2a2b30")), 2.0 * sc])
		cmds.append(["line", P(grip + G(f * 1.0, 0.6)), P(muzzle + G(Vector2.ZERO, 0.6)), c(Color(1, 1, 1, 0.25)), 0.7 * sc])
		cmds.append(["line", P(grip + G(f * 1.5)), P(grip + G(f * 1.5, -3.0)), c(INK), 1.8 * sc])
		_push(depth(grip.lerp(muzzle, 0.5)) + 0.06, cmds)
	if o.get("shield", false):
		var cen := G(Vector2(c0.x, c0.y) + f * 8.5, 15.5)
		var corners := [cen + G(s * 7.5, 9.5), cen + G(-s * 7.5, 9.5), cen + G(-s * 7.5, -10.0), cen + G(s * 7.5, -10.0)]
		var poly := PackedVector2Array()
		for q in corners:
			poly.append(P(q))
		var frame := poly.duplicate()
		frame.append(poly[0])
		_push(depth(cen) + 0.3, [
			["poly", poly, c(Color("#a9bccb", 0.42))],
			["outline", frame, c(Color("#2b3138")), 1.8 * sc],
			["line", P(cen + G(s * 5.0, 8.0)), P(cen + G(s * 2.0, 8.0)), c(Color(1, 1, 1, 0.55)), 1.0 * sc],
			["line", P(cen + G(Vector2.ZERO, 3.0)), P(cen + G(Vector2.ZERO, -4.0)), c(Color("#d6d6d0", 0.7)), 1.0 * sc],
		])


## The blade, and behind it a smear: a crescent swept by the edge over the
## last few frames, bright at the leading edge and fading out behind.
func _blade(hand: Vector3, tip: Vector3, swing: float, sk: String, charging: bool) -> void:
	var bd := (tip - hand).normalized()
	_push(depth(hand.lerp(tip, 0.6)) + 0.05, [
		["line", P(hand - bd * 2.2), P(hand + bd * 0.8), c(INK), 2.6 * sc],
		["line", P(hand + bd * 0.8), P(tip), c(Color("#aab1bb")), 2.0 * sc],
		["line", P(hand + bd * 1.0 + G(Vector2.ZERO, 0.3)), P(tip), c(Color(1, 1, 1, 0.9)), 0.7 * sc],
	])
	if charging or swing < 0.16 or swing > 0.8:
		return
	var fade := 1.0 - smoothstep(0.5, 0.8, swing)
	var n := 12
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var chest_off := hand - _hand_at(sk, swing)
	for j in n:
		var u := swing - j * 0.022
		if u < 0.16:
			break
		var h := _hand_at(sk, u) + chest_off
		var tp := _tip_at(sk, u, h)
		var k := 1.0 - float(j) / n
		var a := k * k * fade * alpha
		pts.append(P(h.lerp(tp, 0.35)))
		pts.append(P(tp + (tp - h).normalized() * 1.5))
		cols.append(Color(1.0, 0.85, 0.8, 0.0))
		cols.append(Color(1.0, 0.97, 0.92, 0.85 * a))
		if j > 0:
			var b := (j - 1) * 2
			idx.append_array([b, b + 1, b + 3, b, b + 3, b + 2])
	if idx.is_empty():
		return
	_push(depth(hand) + 0.2, [["mesh", pts, cols, idx]])


func _hand_at(sk: String, u: float) -> Vector3:
	var pz := swing_pose(sk, u)
	var dirv := Vector2.from_angle(f.angle() + pz.x)
	return G(dirv * pz.y, pz.z)


func _tip_at(sk: String, u: float, h: Vector3) -> Vector3:
	var pz := swing_pose(sk, u)
	var dirv := Vector2.from_angle(f.angle() + pz.x)
	if sk == "heavy":
		# overhead chop: the blade points out along the arm from the shoulder
		return h + (h - G(Vector2.ZERO, 1.6)).normalized() * 15.5
	return h + G(dirv, -0.15).normalized() * 15.5


func _head(kind: String, head: Vector3, skin: Color, hair: Color, accent: Color, trim: Color, big: bool) -> void:
	var rx := 3.9 if not big else 4.4
	var ry := 4.3 if not big else 4.6
	var cmds: Array = []
	var dh := depth(head) + 0.08
	# ears sit behind or in front of the skull depending on facing
	for k in [-1.0, 1.0]:
		var ear := head + L(-0.2, k * rx, -0.3)
		if ear.y < head.y - 0.5:
			_push(dh - 0.01, ball_cmds(ear, 0.95, 1.2, skin, 0.0))
	cmds.append_array(ball_cmds(head, rx, ry, skin, 0.25))
	# jaw shadow under the skull
	cmds.append(["cpoly", ellipse_pts(P(head + G(Vector2.ZERO, -2.6)) + Vector2(0, 0.5 * sc), rx * 0.7 * sc, 0.9 * sc, 10), c(Color(skin.darkened(0.4), 0.45))])
	var face_vis := f.y > -0.3
	var eyes: Array = []
	for k in [-1.0, 1.0]:
		var eg: Vector2 = f * 3.3 + s * k * 1.55
		if eg.y > -1.6:
			eyes.append(P(head + G(eg, 0.4)))
	var nose := P(head + G(f * 4.1, -0.5))
	var mouth := P(head + G(f * 3.6, -2.0))
	match kind:
		"p":
			# slicked-back black hair with a sheen, dark glasses
			cmds.append_array(ball_cmds(head + L(-1.3, 0.0, 2.2), rx + 0.25, ry - 1.5, hair, 0.5))
			cmds.append_array(ball_cmds(head + L(-2.4, 0.0, 0.6), rx - 0.6, ry - 1.2, hair, 0.0))
			if face_vis:
				for e in eyes:
					cmds.append(["cpoly", ellipse_pts(e, 1.25 * sc, 0.8 * sc, 8), c(Color("#060607"))])
				if eyes.size() == 2:
					cmds.append(["line", eyes[0], eyes[1], c(Color("#060607")), 0.7 * sc])
				for e in eyes:
					cmds.append(["line", e + Vector2(-0.6, -0.3) * sc, e + Vector2(0.1, -0.5) * sc, c(Color(1, 1, 1, 0.5)), 0.5 * sc])
		"g":
			cmds.append_array(_face(eyes, nose, mouth, skin, hair, face_vis))
			cmds.append_array(ball_cmds(head + L(-0.3, 0.0, 2.0), rx + 0.5, ry - 1.2, accent, 0.15))
			cmds.append(["cpoly", ellipse_pts(P(head + G(Vector2.ZERO, 0.9)), (rx + 0.6) * sc, 1.1 * sc, 14), c(accent.lightened(0.12))])
		"s":
			cmds.append_array(_face(eyes, nose, mouth, skin, hair, face_vis))
			cmds.append_array(ball_cmds(head + L(-0.2, 0.0, 1.7), rx + 0.9, ry - 0.6, Color("#2c3a2c"), 0.3))
			cmds.append(["line", P(head + L(-0.5, -rx - 0.6, 0.6)), P(head + L(-0.5, rx + 0.6, 0.6)), c(Color("#1a2219")), 1.0 * sc])
		"h":
			cmds.append_array(_face(eyes, nose, mouth, skin, hair, face_vis))
			cmds.append_array(ball_cmds(head + L(-0.3, 0.0, 1.2), rx + 1.3, ry + 0.2, Color("#2e3846"), 0.45))
			if face_vis:
				var v0 := P(head + G(f * (rx + 0.6) - s * 3.2, 0.9))
				var v1 := P(head + G(f * (rx + 0.6) + s * 3.2, 0.9))
				var v2 := P(head + G(f * (rx + 0.4) + s * 3.0, -1.6))
				var v3 := P(head + G(f * (rx + 0.4) - s * 3.0, -1.6))
				cmds.append(["poly", PackedVector2Array([v0, v1, v2, v3]), c(Color(0.55, 0.65, 0.75, 0.45))])
				cmds.append(["line", v0, v1, c(Color(1, 1, 1, 0.5)), 0.6 * sc])
		"a":
			cmds.append_array(_face(eyes, nose, mouth, skin, hair, face_vis))
			cmds.append(["cpoly", ellipse_pts(P(head + G(Vector2.ZERO, 1.5)), (rx + 1.9) * sc, 1.6 * sc, 16), c(Color("#c79b10"))])
			cmds.append_array(ball_cmds(head + G(Vector2.ZERO, 2.4), rx + 0.4, ry - 1.4, Color("#f0c419"), 0.55))
		"b":
			# bald, stubbled, gas mask with lenses
			cmds.append(["cpoly", ellipse_pts(P(head + G(Vector2.ZERO, 1.6)), rx * 0.8 * sc, ry * 0.5 * sc, 12), c(Color(skin.darkened(0.15), 0.5))])
			if face_vis:
				var mk := head + G(f * 3.0, -0.8)
				cmds.append_array(ball_cmds(mk, 3.0, 2.6, Color("#26262b"), 0.3))
				for e in eyes:
					cmds.append(["circle", e + Vector2(0, 0.3) * sc, 1.0 * sc, c(Color(trim, 0.9))])
				cmds.append_array(ball_cmds(head + G(f * 4.4, -2.0), 1.5, 1.3, Color("#3a3a40"), 0.3))
		"B":
			cmds.append_array(_face(eyes, nose, mouth, skin, hair, face_vis))
			cmds.append_array(ball_cmds(head + L(-1.2, 0.0, 2.0), rx + 0.35, ry - 1.4, hair, 0.45))
			_push(dh + (0.05 if f.y < 0.0 else -0.05), ball_cmds(head + L(-3.3, 0.0, 2.6), 2.1, 2.0, hair, 0.4))
			for k in [-1.0, 1.0]:
				var ear := head + L(0.0, k * (rx + 0.2), -1.4)
				if ear.y > head.y - 1.0:
					cmds.append(["circle", P(ear), 0.7 * sc, c(trim)])
		_:
			cmds.append_array(_face(eyes, nose, mouth, skin, hair, face_vis))
	_push(dh, cmds)


func _face(eyes: Array, nose: Vector2, mouth: Vector2, skin: Color, hair: Color, vis: bool) -> Array:
	var cmds: Array = []
	if not vis:
		return cmds
	for e in eyes:
		cmds.append(["line", e + Vector2(-0.9, -1.1) * sc, e + Vector2(0.9, -1.2) * sc, c(Color(hair.darkened(0.2), 0.85)), 0.7 * sc])
		cmds.append(["circle", e, 0.62 * sc, c(Color("#120d0b"))])
	cmds.append(["circle", nose, 0.55 * sc, c(Color(skin.darkened(0.35), 0.8))])
	cmds.append(["line", mouth + Vector2(-0.9, 0) * sc, mouth + Vector2(0.9, 0.1) * sc, c(Color(skin.darkened(0.5), 0.8)), 0.6 * sc])
	return cmds


## The red scarf: a wrap at the throat and two tails streaming behind.
func _scarf(ct: Vector3, md: Vector2, spd: float, walk: float, col: Color) -> void:
	var neck := ct + G(Vector2.ZERO, 0.8)
	_push(depth(neck) + 0.07, ball_cmds(neck, 3.4, 1.8, col, 0.25))
	var back := -md * (5.0 + 9.0 * spd)
	for k in 2:
		var pts := PackedVector2Array()
		var dsum := 0.0
		for i in 6:
			var fr := i / 5.0
			var wave := sin(walk * 1.3 + fr * 4.0 + k) * 1.6 * fr * (0.3 + spd)
			var q := neck + G(-f * 1.2 * (1.0 - fr) + back * fr + s * (0.8 - k * 1.6) + md.orthogonal() * wave, -0.3 - fr * (5.5 - 3.5 * spd))
			pts.append(P(q))
			dsum += depth(q)
		var w := (2.2 - k * 0.4) * sc
		var cmds: Array = []
		if outline:
			cmds.append(["outline", pts, c(INK), w + 1.4 * sc])
		cmds.append(["outline", pts, c(col.darkened(0.12 * k)), w])
		cmds.append(["outline", pts, c(Color(col.lightened(0.25), 0.5)), w * 0.3])
		_push(dsum / 6.0 - 0.02, cmds)


# ---------------------------------------------------------------- hound

static func dog(canvas: CanvasItem, dir: Vector2, walk: float, o: Dictionary) -> void:
	var r := Rig.new()
	r.ci = canvas
	r._dog(dir, walk, o)


func _dog(dir: Vector2, walk: float, o: Dictionary) -> void:
	alpha = o.get("alpha", 1.0)
	sc = o.get("scale", 1.0)
	psc = sc
	_setup_fall(o)
	outline = alpha > 0.3
	var fd := Vector2(dir.x, dir.y / SQ)
	f = fd.normalized() if fd.length() > 0.01 else Vector2(0, 1)
	s = Vector2(-f.y, f.x)
	var st: Dictionary = STYLE["d"]
	var fur := Color(st["coat"])
	var belly := Color(st["shirt"])
	if o.has("body"):
		fur = Color(o["body"], 1.0)
		belly = fur.darkened(0.1)
	var mv: Vector2 = o.get("move", Vector2.ZERO)
	var spd := clampf(mv.length(), 0.0, 1.0)
	var t := Time.get_ticks_msec() / 1000.0
	canvas_ellipse(Vector2.ZERO, 14.0, 5.0, Color(0, 0, 0, 0.42 * alpha))
	var bob := absf(sin(walk * 1.6)) * 1.0 * spd
	var chest := L(5.0, 0.0, 9.0 + bob)
	var hips := L(-6.0, 0.0, 9.6 + bob * 0.6)
	# legs: a bounding gallop, front pair and back pair out of phase
	for k in [-1.0, 1.0]:
		for front in [true, false]:
			var anchor: Vector3 = (chest if front else hips) + G(s * k * 2.2, -1.5)
			var ph: float = walk * 1.6 + (0.0 if front else PI * 0.7) + (0.0 if k > 0.0 else 0.5)
			var g0: Vector2 = Vector2(anchor.x, anchor.y) + f * sin(ph) * 5.5 * spd
			var paw := G(g0, 0.8 + maxf(0.0, cos(ph)) * 2.5 * spd)
			var hint := G(-f if front else f, 0.0)
			var j := ik(anchor, paw, 4.8, 4.8, hint)
			limb(anchor, j, 2.0 if front else 2.4, 1.3, fur.darkened(0.1 if k < 0.0 else 0.0))
			limb(j, paw, 1.3, 1.0, fur.darkened(0.15))
			ball(paw, 1.3, 0.9, fur.darkened(0.3), 0.01, 0.0)
	# body: deep chest, tucked waist
	limb(hips, chest, 3.6, 4.4, fur, 0.1)
	_push(depth(chest) + 0.11, [["line", P(hips + G(Vector2.ZERO, -2.0)), P(chest + G(Vector2.ZERO, -2.6)), c(Color(belly.lightened(0.15), 0.6)), 2.0]])
	# collar and head
	var neck := chest + L(2.8, 0.0, 2.8)
	var head := chest + L(5.6, 0.0, 4.4)
	limb(chest + G(Vector2.ZERO, 1.0), head, 3.0, 2.2, fur, 0.15)
	_push(depth(neck) + 0.16, [["line", P(neck + G(s * 2.6)), P(neck - G(s * 2.6)), c(Color(st["accent"])), 1.4]])
	ball(head, 3.0, 2.7, fur, 0.2, 0.3)
	limb(head + L(0.6, 0, -0.4), head + L(4.0, 0, -1.2), 1.8, 1.1, fur.darkened(0.12), 0.21)
	ball(head + L(4.2, 0, -1.0), 0.8, 0.7, INK, 0.22, 0.5)
	for k in [-1.0, 1.0]:
		var e0 := head + L(-0.8, k * 1.6, 2.0)
		var e1 := head + L(-1.4, k * 2.2, 4.6)
		_push(depth(head) + 0.23, [["poly", PackedVector2Array([P(e0 + L(0.9, 0, 0)), P(e0 + L(-0.9, 0, 0)), P(e1)]), c(fur.darkened(0.25))]])
		var eye := head + L(2.2, k * 1.4, 0.6)
		if eye.y > head.y - 1.2:
			_push(depth(head) + 0.24, [["circle", P(eye), 0.6, c(Color(st["accent"]).lightened(0.2))]])
	# tail with a wag
	var wag := sin(t * 9.0) * (0.6 + spd)
	var t1 := hips + L(-3.6, wag, 2.6)
	var t2 := hips + L(-6.0, wag * 1.8, 4.2)
	limb(hips + L(-2.0, 0, 0.8), t1, 1.1, 0.8, fur, 0.05)
	limb(t1, t2, 0.8, 0.4, fur, 0.05)
	flush()


# ---------------------------------------------------------------- top-down pieces

## Flat (top-view) helpers for corpses and severed parts: shaded capsules
## and balls drawn straight onto a canvas, no depth sort.
static func flat_limb(ci2, A: Vector2, B: Vector2, r0: float, r1: float, col: Color) -> void:
	ci2.draw_colored_polygon(capsule_pts(A, B, r0 + 0.8, r1 + 0.8), INK)
	ci2.draw_colored_polygon(capsule_pts(A, B, r0, r1), col)
	var n := (B - A).orthogonal().normalized() if (B - A).length() > 0.01 else Vector2.RIGHT
	ci2.draw_line(A - n * r0 * 0.5, B - n * r1 * 0.5, Color(col.darkened(0.35), 0.7), (r0 + r1) * 0.45, true)


static func flat_ball(ci2, C: Vector2, rx: float, ry: float, col: Color) -> void:
	ci2.draw_colored_polygon(ellipse_pts(C, rx + 0.8, ry + 0.8), INK)
	ci2.draw_colored_polygon(ellipse_pts(C, rx, ry), col.darkened(0.3))
	ci2.draw_colored_polygon(ellipse_pts(C + Vector2(-0.18 * rx, -0.18 * ry), rx * 0.82, ry * 0.82), col)
