class_name Stack
## THE STACK: the roguelite descent. Every run rebuilds three floors of the
## same building as a fresh grid of rooms, then the penthouse on top.
##
## A floor is a graph of 28 x 16 rooms on a small grid. Rooms are written in
## the same ASCII as the campaign so the level builder reads both:
##   '=' laser grid (dash through it with PHASE DASH)
##   '%' steel shutter (a charged heavy with BREACHER tears it open)
##   'K' keycard door (the floor's keycard opens it)
##   'E' the elevator up, in the elite's room
## Openings on the outer wall lead to the neighbouring room.
##
## Relics are found once and kept for good; chrome mods last one run;
## brass is spent at the Fence; marks buy upgrades in the safehouse.

const GW := 6
const GH := 5
const COLS := 28
const ROWS := 16
## N, E, S, W
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

const FLOORS := [
	{"name": "THE DOCKS", "theme": "docks", "rooms": 7, "sub": "Floor one · salt, diesel, Okafor crews",
		"radio": [["MOTHER", "The Stack rebuilds itself every night. New walls, same people. Climb it."],
			["MOTHER", "The lift up is behind a keycard door. Some crew boss is carrying the card."]]},
	{"name": "THE CLUB", "theme": "club", "rooms": 8, "sub": "Floor two · velvet, mirrors, Lacquer money",
		"radio": [["MOTHER", "Club level. Loud music covers a lot of gunfire. Not all of it."]]},
	{"name": "THE TOWER", "theme": "tower", "rooms": 9, "sub": "Floor three · glass offices, the board's own guards",
		"radio": [["MOTHER", "Last floor before the penthouse. Whatever you're carrying, use it."]]},
	{"name": "THE PENTHOUSE", "theme": "penthouse", "rooms": 1, "sub": "The top · she's waiting",
		"radio": [["KESTREL", "Last room. One round."]]},
]

## Run mods, picked up at the Clinic or bought from the Fence. They last until you die.
const MODS := {
	"hollow": {"name": "HOLLOWPOINT", "desc": "After a wall hit your round seeks another target.", "col": "#e07a2c"},
	"lode": {"name": "LODESTONE", "desc": "Once it lands, your round flies back to you.", "col": "#f0c040"},
	"adrenal": {"name": "ADRENAL PUMP", "desc": "Faster on your feet, and the dash recovers quicker.", "col": "#e0463c"},
	"palms": {"name": "WIDE PALMS", "desc": "Pick up the round from much further away.", "col": "#d9d2c0"},
	"fuse": {"name": "LONG FUSE", "desc": "Chains take 60% longer to lapse.", "col": "#ffd23d"},
	"leech": {"name": "LEECH", "desc": "Melee kills reset your dash and refill the chain.", "col": "#c8242a"},
	"volatile": {"name": "VOLATILE", "desc": "Executions blow up and flatten nearby guards.", "col": "#ff6a3d"},
	"ghost": {"name": "GHOST SOLES", "desc": "Guards take 40% longer to see or hear you.", "col": "#8fb3c9"},
	"tesla": {"name": "TESLA SPINE", "desc": "Every third kill in a chain sets off an EMP.", "col": "#7fd6ff"},
	"gilded": {"name": "GILDED", "desc": "Kills pay out 50% more brass.", "col": "#e8c25a"},
	"kevlar": {"name": "KEVLAR WEAVE", "desc": "One armour plate now, and a new one every floor.", "col": "#9aa4ad"},
}

## Relics: found once, kept for every run after. Each one opens a kind of gate.
const RELICS := {
	"phase": {"name": "PHASE DASH", "desc": "Dash straight through laser grids.", "floor": 0, "col": "#c86bff", "gate": "laser"},
	"breach": {"name": "BREACHER", "desc": "A fully charged heavy tears through steel shutters.", "floor": 1, "col": "#ffb000", "gate": "steel"},
	"deadman": {"name": "DEAD MAN'S HAND", "desc": "Once per floor, a killing blow doesn't take.", "floor": 2, "col": "#7fffd4", "gate": ""},
}

## Safehouse upgrades, paid for with marks between runs.
const UPGRADES := [
	{"id": "stash", "name": "STASH", "desc": "Start every run with 15 more brass.", "cost": [2, 4, 6]},
	{"id": "vest", "name": "OLD VEST", "desc": "Start every run with one armour plate.", "cost": [5]},
	{"id": "contacts", "name": "CONTACTS", "desc": "The Fence charges 20% less.", "cost": [3, 6]},
	{"id": "blueprints", "name": "BLUEPRINTS", "desc": "Every floor is mapped when you arrive.", "cost": [4]},
	{"id": "habits", "name": "OLD HABITS", "desc": "Start every run with a random chrome mod.", "cost": [7]},
]

const ROOM_NAMES := {
	"start": "STAIRWELL", "fight": "", "elite": "LIFT LOBBY", "key": "CREW BOSS",
	"shop": "THE FENCE", "clinic": "CHROME CLINIC", "relic": "RELIC VAULT", "cache": "STASH ROOM", "boss": "PENTHOUSE",
}
const FIGHT_NAMES := [
	["Net Store", "Cold Room", "Gantry", "Bonded Shed", "Fish Hall", "Crane Pit", "Customs Cage", "Pump House", "Rope Loft"],
	["Coat Check", "Dance Floor", "Mirror Bar", "Green Room", "VIP Booths", "Kitchen", "Cigar Lounge", "Bottle Store", "Back Stage"],
	["Mail Room", "Server Hall", "Archive", "Board Annex", "Copy Room", "Open Plan", "Atrium", "Security Desk", "Legal"],
]


# ---------------------------------------------------------------- floors

static func gen_floor(fi: int, seed: int, relics: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	if fi >= 3:
		var boss := _room(Vector2i(2, 2), "boss", rng)
		return {"rooms": {Vector2i(2, 2): boss}, "start": Vector2i(2, 2), "fi": fi}
	var rooms := {}
	var start := Vector2i(rng.randi_range(1, GW - 2), rng.randi_range(1, GH - 2))
	rooms[start] = _room(start, "start", rng)
	var order: Array = [start]
	var n: int = FLOORS[fi]["rooms"]
	var guard := 0
	while rooms.size() < n and guard < 4000:
		guard += 1
		var from: Vector2i = order[rng.randi() % order.size()]
		var d := rng.randi() % 4
		var to: Vector2i = from + DIRS[d]
		if not _in(to) or rooms.has(to):
			continue
		# keep it branchy rather than a blob: avoid cells that already touch two rooms
		if _neighbours(rooms, to) > 1 and rng.randf() < 0.8:
			continue
		rooms[to] = _room(to, "fight", rng)
		_link(rooms, from, d)
		order.append(to)
	# the special rooms hang off the tree as dead ends
	var depth := _depths(rooms, start)
	_attach(rooms, depth, "elite", rng, true, start)
	_attach(rooms, depth, "key", rng, true, start)
	_attach(rooms, depth, "shop", rng, false, start)
	_attach(rooms, depth, "clinic", rng, false, start)
	# the floor's relic (if you haven't taken it yet) or a mod in its place
	var rid := ""
	for k in RELICS:
		if int(RELICS[k]["floor"]) == fi:
			rid = k
	var rgate := ""
	if fi == 1:
		rgate = "laser"
	elif fi == 2:
		rgate = "steel"
	var rr := _attach(rooms, depth, "relic", rng, false, start, rgate)
	if not rr.is_empty():
		rr["relic"] = rid if not relics.has(rid) else ""
	# caches behind gates you can't open yet: come back for them on a later run
	var caches: Array = [["laser"], ["steel"], ["laser", "steel"]][fi]
	for gk in caches:
		var cr := _attach(rooms, depth, "cache", rng, false, start, gk)
		if not cr.is_empty():
			cr["brass"] = 30 + 15 * fi + rng.randi_range(0, 10)
	# the elevator sits behind the keycard door
	for c in rooms:
		var r: Dictionary = rooms[c]
		if r["type"] == "elite":
			var p: Vector2i = r["parent"]
			var d := DIRS.find(c - p)
			rooms[p]["gates"][d] = "key"
	# a couple of loops so it isn't a pure tree (only between ordinary rooms)
	for c in rooms:
		for d in [1, 2]:
			var o: Vector2i = c + DIRS[d]
			if rooms.has(o) and not rooms[c]["links"][d] and rng.randf() < 0.3:
				var plain := ["start", "fight"]
				if rooms[c]["type"] in plain and rooms[o]["type"] in plain:
					_link(rooms, c, d)
	# names
	var names: Array = FIGHT_NAMES[fi].duplicate()
	for c in rooms:
		var r: Dictionary = rooms[c]
		if r["type"] == "fight":
			r["name"] = names[rng.randi() % names.size()]
			names.erase(r["name"])
			if names.is_empty():
				names = FIGHT_NAMES[fi].duplicate()
		else:
			r["name"] = String(ROOM_NAMES[r["type"]]).capitalize()
	return {"rooms": rooms, "start": start, "fi": fi}


static func _room(c: Vector2i, type: String, rng: RandomNumberGenerator) -> Dictionary:
	return {"c": c, "type": type, "links": [false, false, false, false], "gates": {}, "open": {},
		"cleared": false, "visited": false, "seen": false, "seed": rng.randi(), "taken": [], "rows": [],
		"parent": c, "name": ""}


static func _in(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < GW and c.y < GH


static func _neighbours(rooms: Dictionary, c: Vector2i) -> int:
	var n := 0
	for d in DIRS:
		if rooms.has(c + d):
			n += 1
	return n


static func _link(rooms: Dictionary, c: Vector2i, d: int) -> void:
	rooms[c]["links"][d] = true
	rooms[c + DIRS[d]]["links"][(d + 2) % 4] = true


static func _depths(rooms: Dictionary, start: Vector2i) -> Dictionary:
	var depth := {start: 0}
	var q: Array = [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d in 4:
			if rooms[c]["links"][d]:
				var o: Vector2i = c + DIRS[d]
				if not depth.has(o):
					depth[o] = depth[c] + 1
					q.append(o)
	return depth


## Every free grid cell next to a room whose type passes `ok`: [room, side, depth].
static func _free_sides(rooms: Dictionary, depth: Dictionary, rng: RandomNumberGenerator, ok: Callable) -> Array:
	var out: Array = []
	for c in rooms:
		if not ok.call(rooms[c]["type"]):
			continue
		for d in 4:
			var o: Vector2i = c + DIRS[d]
			if _in(o) and not rooms.has(o):
				out.append([c, d, int(depth.get(c, 0)) + rng.randf()])
	return out


## Hangs a new dead-end room of `type` off an ordinary room. Far ones go deep.
static func _attach(rooms: Dictionary, depth: Dictionary, type: String, rng: RandomNumberGenerator, far: bool, start: Vector2i, gate := "") -> Dictionary:
	var cands := _free_sides(rooms, depth, rng, func(t): return t == "fight" or (t == "start" and not far))
	if cands.is_empty():
		# crowded floor: hang it off any room but the lift lobby, which stays a dead end
		cands = _free_sides(rooms, depth, rng, func(t): return t != "elite" and t != "boss")
	if cands.is_empty():
		return {}
	var pick: Array
	if far:
		cands.sort_custom(func(a, b): return a[2] > b[2])
		pick = cands[rng.randi() % mini(2, cands.size())]
	else:
		pick = cands[rng.randi() % cands.size()]
	var c: Vector2i = pick[0]
	var d: int = pick[1]
	var o: Vector2i = c + DIRS[d]
	var r := _room(o, type, rng)
	r["parent"] = c
	rooms[o] = r
	depth[o] = int(depth.get(c, 0)) + 1
	_link(rooms, c, d)
	if gate != "":
		rooms[c]["gates"][d] = gate
	return r


# ---------------------------------------------------------------- rooms

## Outer-wall cells a link in direction d opens up.
static func opening(d: int) -> Array:
	match d:
		0: return [Vector2i(13, 0), Vector2i(14, 0)]
		1: return [Vector2i(COLS - 1, 7), Vector2i(COLS - 1, 8)]
		2: return [Vector2i(13, ROWS - 1), Vector2i(14, ROWS - 1)]
	return [Vector2i(0, 7), Vector2i(0, 8)]


## Where the player stands after coming in through the opening on side d.
static func entry_point(d: int) -> Vector2:
	match d:
		0: return Vector2(14 * 32, 2.0 * 32)
		1: return Vector2((COLS - 2) * 32, 8 * 32)
		2: return Vector2(14 * 32, (ROWS - 2) * 32)
	return Vector2(2 * 32, 8 * 32)


## Pedestal spots for the special rooms, in world pixels.
static func spots(n: int) -> Array:
	if n == 1:
		return [Vector2(448, 256)]
	if n == 2:
		return [Vector2(384, 256), Vector2(512, 256)]
	return [Vector2(320, 256), Vector2(448, 256), Vector2(576, 256)]


static func build_room(room: Dictionary, fi: int) -> Array:
	var rng := RandomNumberGenerator.new()
	for attempt in 40:
		rng.seed = int(room["seed"]) + attempt * 7717
		var rows := _try_room(room, fi, rng, attempt >= 30)
		if not rows.is_empty():
			return rows
	return _try_room(room, fi, rng, true)


static func _try_room(room: Dictionary, fi: int, rng: RandomNumberGenerator, plain: bool) -> Array:
	var m: Array = []
	for r in ROWS:
		var row: Array = []
		for c in COLS:
			row.append("#" if r == 0 or c == 0 or r == ROWS - 1 or c == COLS - 1 else ".")
		m.append(row)
	var keep := {}       # cells that must stay open floor
	var exits: Array = []
	for d in 4:
		if not room["links"][d]:
			continue
		for cell in opening(d):
			m[cell.y][cell.x] = "."
			exits.append(cell)
		var ep := entry_point(d)
		var ec := Vector2i(int(ep.x / 32), int(ep.y / 32))
		for dy in range(-2, 2):
			for dx in range(-2, 2):
				var k := ec + Vector2i(dx, dy)
				if k.x > 0 and k.y > 0 and k.x < COLS - 1 and k.y < ROWS - 1:
					keep[k] = true
		for cell in opening(d):
			var inner: Vector2i = cell + DIRS[(d + 2) % 4]
			keep[inner] = true
	var type: String = room["type"]
	var special := type != "fight"
	if special:
		for r in range(5, 11):
			for c in range(7, 21):
				keep[Vector2i(c, r)] = true
	var elevator := Vector2i(-1, -1)
	if type == "elite":
		var d: int = room["links"].find(true)
		elevator = [Vector2i(14, 12), Vector2i(4, 8), Vector2i(14, 3), Vector2i(23, 8)][d]
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				keep[elevator + Vector2i(dx, dy)] = true

	if not plain:
		if special:
			_frame(m, keep, rng)
		else:
			match rng.randi() % 5:
				0: _pillars(m, keep, rng, rng.randi_range(3, 6))
				1: _split(m, keep, rng, true)
				2: _split(m, keep, rng, false)
				3: _box(m, keep, rng)
				4: _shelves(m, keep, rng)
			if rng.randf() < 0.4:
				_pillars(m, keep, rng, 2)
		_props(m, keep, rng, rng.randi_range(2, 6) if not special else rng.randi_range(2, 4))
	# a few lamps against walls
	for i in rng.randi_range(2, 4):
		for tries in 30:
			var c := rng.randi_range(2, COLS - 3)
			var r := rng.randi_range(2, ROWS - 3)
			if m[r][c] == "." and not keep.has(Vector2i(c, r)):
				m[r][c] = "L"
				break
	if elevator.x >= 0:
		m[elevator.y][elevator.x] = "E"

	# everything that matters must be reachable from the first way in
	var from: Vector2i = exits[0] if not exits.is_empty() else Vector2i(14, 8)
	var seen := _flood(m, from)
	for cell in exits:
		if not seen.has(cell):
			return []
	for k in keep:
		if not seen.has(k):
			return []
	if elevator.x >= 0 and not seen.has(elevator):
		return []

	# guards
	var foes := _foes(room, fi, rng)
	if not foes.is_empty():
		var cand: Array = []
		for k in seen:
			if k.x <= 0 or k.y <= 0 or k.x >= COLS - 1 or k.y >= ROWS - 1:
				continue
			if m[k.y][k.x] != "." or keep.has(k) and type == "fight":
				continue
			var far := true
			for e in exits:
				if Vector2(k).distance_to(Vector2(e)) < 6.5:
					far = false
					break
			if far:
				cand.append(k)
		cand.sort()
		var placed: Array = []
		for f in foes:
			var ok := false
			for tries in 80:
				if cand.is_empty():
					break
				var k: Vector2i = cand[rng.randi() % cand.size()]
				var clash := false
				for p in placed:
					if Vector2(k).distance_to(Vector2(p)) < 2.5:
						clash = true
						break
				if clash:
					continue
				m[k.y][k.x] = f
				placed.append(k)
				ok = true
				break
			if not ok and f == "a":
				continue
		# alarm runners need a panel against a wall
		if "a" in foes:
			for tries in 60:
				var c := rng.randi_range(2, COLS - 3)
				var r := 1 if rng.randf() < 0.5 else ROWS - 2
				var wall_r := 0 if r == 1 else ROWS - 1
				if m[r][c] == "." and m[wall_r][c] == "#" and not keep.has(Vector2i(c, r)):
					m[r][c] = "A"
					break
	# gates sit in this room's openings
	for d in room["gates"]:
		var ch: String = {"laser": "=", "steel": "%", "key": "K"}[room["gates"][d]]
		for cell in opening(d):
			m[cell.y][cell.x] = ch
	var out: Array = []
	for r in ROWS:
		out.append("".join(PackedStringArray(m[r])))
	return out


static func _flood(m: Array, from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var q: Array = [from]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in DIRS:
			var o: Vector2i = c + d
			if o.x < 0 or o.y < 0 or o.x >= COLS or o.y >= ROWS or seen.has(o):
				continue
			if "#XO".contains(m[o.y][o.x]):
				continue
			seen[o] = true
			q.append(o)
	return seen


static func _put(m: Array, keep: Dictionary, c: int, r: int, ch: String) -> void:
	if c <= 0 or r <= 0 or c >= COLS - 1 or r >= ROWS - 1 or keep.has(Vector2i(c, r)):
		return
	m[r][c] = ch


static func _pillars(m: Array, keep: Dictionary, rng: RandomNumberGenerator, n: int) -> void:
	for i in n:
		var c := rng.randi_range(3, COLS - 5)
		var r := rng.randi_range(3, ROWS - 5)
		var w := rng.randi_range(1, 2)
		var h := rng.randi_range(1, 2)
		for dy in h:
			for dx in w:
				_put(m, keep, c + dx, r + dy, "#")


static func _split(m: Array, keep: Dictionary, rng: RandomNumberGenerator, vertical: bool) -> void:
	if vertical:
		var x := rng.randi_range(8, COLS - 9)
		var gaps := [rng.randi_range(2, 6), rng.randi_range(9, ROWS - 3)]
		for r in range(1, ROWS - 1):
			_put(m, keep, x, r, "#")
		for g in gaps:
			if rng.randf() < 0.5:
				_put(m, keep, x, g, "D")
			else:
				m[g][x] = "."
				m[g + 1][x] = "." if g + 1 < ROWS - 1 else m[g + 1][x]
	else:
		var y := rng.randi_range(5, ROWS - 6)
		var gaps := [rng.randi_range(3, 9), rng.randi_range(17, COLS - 4)]
		for c in range(1, COLS - 1):
			_put(m, keep, c, y, "#")
		for g in gaps:
			if rng.randf() < 0.5:
				_put(m, keep, g, y, "D")
			else:
				m[y][g] = "."
				m[y][g + 1] = "."


static func _box(m: Array, keep: Dictionary, rng: RandomNumberGenerator) -> void:
	var w := rng.randi_range(7, 11)
	var h := rng.randi_range(5, 7)
	var c0 := rng.randi_range(4, COLS - w - 4)
	var r0 := rng.randi_range(3, ROWS - h - 3)
	for c in range(c0, c0 + w):
		_put(m, keep, c, r0, "#")
		_put(m, keep, c, r0 + h - 1, "#")
	for r in range(r0, r0 + h):
		_put(m, keep, c0, r, "#")
		_put(m, keep, c0 + w - 1, r, "#")
	# two ways in, on different sides
	var sides := [0, 1, 2, 3]
	sides.shuffle()
	for s in sides.slice(0, 2):
		match s:
			0: _door(m, c0 + w / 2, r0)
			1: _door(m, c0 + w - 1, r0 + h / 2)
			2: _door(m, c0 + w / 2, r0 + h - 1)
			3: _door(m, c0, r0 + h / 2)
	if rng.randf() < 0.6:
		_put(m, keep, c0 + w / 2, r0 + h / 2, "X")


static func _door(m: Array, c: int, r: int) -> void:
	if c > 0 and r > 0 and c < COLS - 1 and r < ROWS - 1:
		m[r][c] = "D"


static func _shelves(m: Array, keep: Dictionary, rng: RandomNumberGenerator) -> void:
	for r in [3, 6, 9, 12]:
		var c := rng.randi_range(2, 5)
		while c < COLS - 3:
			var run := rng.randi_range(3, 6)
			for i in run:
				_put(m, keep, c + i, r, "X")
			c += run + rng.randi_range(2, 4)


## Special rooms: pillars in the corners, the middle kept clear.
static func _frame(m: Array, keep: Dictionary, rng: RandomNumberGenerator) -> void:
	for p in [Vector2i(4, 3), Vector2i(COLS - 6, 3), Vector2i(4, ROWS - 5), Vector2i(COLS - 6, ROWS - 5)]:
		if rng.randf() < 0.75:
			for dy in 2:
				for dx in 2:
					_put(m, keep, p.x + dx, p.y + dy, "#")


static func _props(m: Array, keep: Dictionary, rng: RandomNumberGenerator, n: int) -> void:
	for i in n:
		for tries in 20:
			var c := rng.randi_range(2, COLS - 3)
			var r := rng.randi_range(2, ROWS - 3)
			if m[r][c] == "." and not keep.has(Vector2i(c, r)):
				m[r][c] = "X" if rng.randf() < 0.55 else "O"
				break


## Who stands guard, by floor and room.
static func _foes(room: Dictionary, fi: int, rng: RandomNumberGenerator) -> Array:
	var type: String = room["type"]
	var pool: Array = [
		["g", "g", "g", "s", "s", "d"],
		["g", "g", "s", "s", "h", "d", "a"],
		["g", "s", "s", "h", "h", "b", "d", "a"],
	][fi]
	var n := 0
	var out: Array = []
	match type:
		"fight":
			n = 3 + fi + rng.randi_range(0, 2)
		"key":
			n = 3 + fi
			out.append(["h", "b", "b"][fi])
		"elite":
			n = 2 + fi
			out.append(["b", "b", "b"][fi])
			if fi >= 2:
				out.append("h")
		"relic":
			n = 2 + fi
		_:
			return []
	var has_runner := false
	while out.size() < n:
		var k: String = pool[rng.randi() % pool.size()]
		if k == "a":
			if has_runner:
				continue
			has_runner = true
		out.append(k)
	return out
