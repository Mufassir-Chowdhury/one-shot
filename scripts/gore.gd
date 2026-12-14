class_name Gore
extends Node2D
## Flying body parts and arterial spray for melee finishers. Pieces live in
## world space with a height (z), arc through the air in screen space, then
## settle onto the floor as decals.

const GRAV := 900.0
const MAX_BITS := 500

var game: Game
var bits: Array = []        # {part, kind, p, v, z, vz, rot, spin, bounced}
var fountains: Array = []   # {node, p, dir, t, rate, h}


func _ready() -> void:
	z_index = 16


## A body part flung from p. part: head, torso, legs, arm, chunk, drop.
func fling(p: Vector2, v: Vector2, z: float, vz: float, part: String, kind: String) -> void:
	# a fast chain under slow-motion can stack thousands of droplets in the
	# air; past this many, extra spray isn't visible anyway
	if part == "drop" and bits.size() >= MAX_BITS:
		return
	bits.append({"part": part, "kind": kind, "p": p, "v": v, "z": z, "vz": vz,
		"rot": randf() * TAU, "spin": randf_range(-14.0, 14.0), "bounced": false})


## A burst of blood droplets in a cone around dir.
func spray(p: Vector2, dir: float, n: int, power: float, z := 16.0, spread := 0.6) -> void:
	for i in n:
		var ang := dir + randf_range(-spread, spread)
		fling(p, Vector2.from_angle(ang) * randf_range(0.25, 1.0) * power, z + randf_range(-3, 3), randf_range(60.0, 240.0), "drop", "")


## Keeps spurting from a neck or waist for a while; follows node if given.
func fountain(node: Node2D, p: Vector2, dir: float, dur: float, h := 16.0) -> void:
	fountains.append({"node": node, "p": p, "dir": dir, "t": dur, "rate": 0.0, "h": h})


func _physics_process(delta: float) -> void:
	var dt := delta * game.ts
	if dt <= 0.0:
		return
	for f in fountains:
		f["t"] -= dt
		var n = f["node"]
		if is_instance_valid(n):
			f["p"] = n.position
			if n.has_method("stump_h"):
				f["h"] = n.stump_h()
		f["rate"] += dt * 70.0 * clampf(f["t"] * 2.0, 0.2, 1.0)
		while f["rate"] >= 1.0:
			f["rate"] -= 1.0
			var ang: float = f["dir"] + randf_range(-0.5, 0.5)
			fling(f["p"], Vector2.from_angle(ang) * randf_range(30.0, 130.0), f["h"], randf_range(140.0, 300.0), "drop", "")
	fountains = fountains.filter(func(f): return f["t"] > 0.0)

	var keep: Array = []
	for b in bits:
		b["vz"] -= GRAV * dt
		b["z"] += b["vz"] * dt
		var np: Vector2 = b["p"] + b["v"] * dt
		var casing: bool = b["part"] == "casing"
		if game.is_wall(np):
			b["v"] *= -0.3
			if b["part"] != "drop" and not casing:
				game.decals.add(b["p"], randf_range(3.0, 6.0), Art.BLOOD)
		else:
			b["p"] = np
		b["rot"] += b["spin"] * dt
		if b["part"] != "drop" and not casing and randf() < 0.35:
			game.decals.add(b["p"], randf_range(1.5, 3.0), Color("#99102f"))
		if b["z"] <= 0.0:
			if b["part"] == "drop":
				game.decals.add(b["p"], randf_range(1.5, 4.5), Art.BLOOD if randf() < 0.6 else Color("#99102f"))
				continue
			if not b["bounced"] and b["vz"] < -110.0:
				b["bounced"] = true
				b["z"] = 0.0
				b["vz"] = -b["vz"] * (0.45 if casing else 0.3)
				b["v"] *= 0.45
				b["spin"] *= 0.4
				if casing:
					Sfx.play("tink", -8.0)
				else:
					game.decals.splat_small(b["p"])
					Sfx.play("squelch", -10.0)
			else:
				game.decals.add_part(b)
				continue
		keep.append(b)
	bits = keep
	queue_redraw()


func _draw() -> void:
	var tb := Tris.new()
	for b in bits:
		var s: Vector2 = game.iso(b["p"]) - Vector2(0, b["z"])
		if b["part"] == "drop":
			var v: Vector2 = game.iso_t.basis_xform(b["v"]) * 0.02 - Vector2(0, b["vz"] * 0.02)
			tb.draw_line(s, s - v, Art.BLOOD, 2.2)
			continue
		# shadow on the floor beneath the piece
		Art.ellipse(tb, game.iso(b["p"]), 5.0 if b["part"] != "casing" else 2.0, 2.0 if b["part"] != "casing" else 1.0, Color(0, 0, 0, 0.35))
		tb.draw_set_transform(s, b["rot"], Vector2.ONE)
		Art.part(tb, b["part"], b["kind"])
		tb.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	tb.commit(self)
