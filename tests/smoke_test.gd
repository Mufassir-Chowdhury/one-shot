extends Node
## Headless smoke test:  godot --headless --fixed-fps 60 res://tests/smoke_test.tscn
## Drives the real game through its systems and exits non-zero on failure:
##   0. a controller alone can start, skip the intro, aim, fire and pause
##   1. aim assist locks on, a piercing shot drops a line of guards,
##      and a guard out of earshot keeps standing watch
##   1b. melee: silent takedown from behind, shield blocks from the front,
##       a knocked-down guard can be executed
##   1c. combos: tiers unlock perks, ricochet seeks a guard, magnet
##       returns the round, and the chain lapses when its timer runs out
##   1d. ghost mode halves points and slows detection; a fast, unseen
##       room earns blitz and unseen bonuses and the chain carries over
##   2. a gunner who sees the player hunts and kills them
##   3. every room loads and the run reaches the results screen
##   4. the Stack: safehouse upgrades, a generated floor, walking between
##      rooms, seals, the Fence and the clinic, locked gates, armour, the
##      Echo keeping your brass, the lift up, and the penthouse win

var game: Game
var f := 0          # physics frames
var step := 20
var mark := 0
var mark_n := 0
var ghost_aw := 0.0
var thrown: Enemy
var last_lvl := -1
var failures: Array = []


func _ready() -> void:
	# Checks count physics steps but the game's room logic runs per frame. On
	# a loaded machine Godot can run several physics steps in one frame to
	# catch up, and a check would then look before the game has reacted.
	# One step per frame keeps the two in lockstep.
	Engine.max_physics_steps_per_frame = 1
	var scene: PackedScene = load("res://scenes/main.tscn")
	game = scene.instantiate()
	add_child(game)
	game.set_mode(0)


func _states() -> Array:
	var out := []
	for e in game.enemies:
		out.append(Enemy.St.keys()[e.st])
	return out


func _physics_process(_delta: float) -> void:
	f += 1
	match step:
		20:
			_pad_flow()
		0:
			if f == mark + 5:
				game.start_run()
				_expect(game.state == Game.S.INTRO and game.radio.size() >= 2, "a run opens on the chapter card with radio traffic")
				game._next_radio()
				_expect(game.radio_i == 1 and game.state == Game.S.INTRO, "radio steps to the next line")
				game._next_radio()
				_expect(game.state == Game.S.PLAY, "the room starts when the radio is done")
				game.load_level(0)
				_expect(game.radio.is_empty(), "radio doesn't replay on a retry")
				_expect(Levels.DATA.size() == 14 and Levels.DATA[13]["map"].any(func(r): return "B" in r), "fourteen rooms ending on the boss")
				game.load_level(1)
				game.set_state(Game.S.PLAY)
				game.st = 1.0
				game.player.position = Vector2(10 * 32 + 16, 3 * 32 + 16)
				game.player.aim = 0.06
				game._update_assist()
				if game.assist_target == null:
					failures.append("aim assist did not lock on")
				game.fire()
				mark = f
				step = 1
		1:
			if f == mark + 60:
				var far: Enemy = null
				for e in game.enemies:
					if e.position.y > 300.0:
						far = e
				print("room 2 after shot: enemies left=", game.enemies.size(), " states=", _states())
				if game.enemies.size() > 1:
					failures.append("piercing shot did not drop the line of guards")
				if far == null or far.st != Enemy.St.IDLE:
					failures.append("distant guard reacted to a shot it should not hear")
				game.player.position = game.bullet.position
			if f == mark + 63:
				if not game.player.has:
					failures.append("could not pick the bullet back up")
				mark = f
				step = 30
		30:
			_melee_flow()
		32:
			_combo_flow()
		33:
			_mode_flow()
		34:
			_item_flow()
		35:
			_door_flow()
		36:
			_brute_flow()
		37:
			_alarm_flow()
		38:
			_melee2_flow()
		31:
			# room 4: step into a gunner's sight line and wait
			game.load_level(3)
			game.set_state(Game.S.PLAY)
			var placed := false
			for e in game.enemies:
				if e.kind != "s" or placed:
					continue
				for k in 16:
					var ang: float = e.a + (k % 8) * TAU / 8.0
					var spot: Vector2 = e.position + Vector2.from_angle(ang) * (150.0 if k < 8 else 90.0)
					if not game.is_wall(spot) and game.los(e.position, spot):
						e.a = ang
						game.player.position = spot
						placed = true
						break
			mark = f
			step = 2
		2:
			if (f - mark) % 30 == 0:
				print("  t=%.1fs " % ((f - mark) / 60.0), Game.S.keys()[game.state], " ", _states())
			if game.state == Game.S.DEAD:
				print("player killed by the AI after %.1fs" % ((f - mark) / 60.0))
				game.start_run()
				step = 3
			elif f - mark > 600:
				failures.append("gunner never killed a player standing in plain view")
				game.start_run()
				step = 3
		3:
			_force_rooms()
		40:
			_stack_flow()
	if f > 20000:
		failures.append("timed out")
		_finish()


func _behind(e: Enemy, dist: float) -> Vector2:
	return e.position - Vector2.from_angle(e.a) * dist


func _melee_flow() -> void:
	var k := f - mark
	if k == 1:
		game.load_level(0)
		game.set_state(Game.S.PLAY)
		game.st = 1.0
		var e: Enemy = game.enemies[1]          # the guard inside the box
		game.player.position = _behind(e, 30.0)
		var key := InputEventKey.new()
		key.physical_keycode = KEY_F
		key.pressed = true
		Input.parse_input_event(key)
	elif k == 4:
		_expect(game.player.melee_t >= 0.0, "F key starts a melee swing")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_F
		key.pressed = false
		Input.parse_input_event(key)
	elif k == 12:
		# controller: right stick toward the guard, then X
		var e: Enemy = game.enemies[1]
		game.player.position = _behind(e, 30.0)
		game.player.melee_cd = 0.0
		var d := game.iso_dir((e.position - game.player.position).angle())
		_axis(JOY_AXIS_RIGHT_X, d.x)
		_axis(JOY_AXIS_RIGHT_Y, d.y)
	elif k == 16:
		_btn(JOY_BUTTON_X, true)
	elif k == 20:
		_btn(JOY_BUTTON_X, false)
		_axis(JOY_AXIS_RIGHT_X, 0.0)
		_axis(JOY_AXIS_RIGHT_Y, 0.0)
	elif k == 25:
		_expect(game.enemies.size() == 1, "melee from behind kills")
		_expect(game.enemies[0].st == Enemy.St.IDLE, "silent takedown goes unheard")
		game.load_level(4)                      # Riot
		game.set_state(Game.S.PLAY)
		game.st = 1.0
		var h: Enemy = null
		for e in game.enemies:
			if e.kind == "h":
				h = e
				break
		game.player.position = h.position + Vector2.from_angle(h.a) * 32.0
		game.player.aim = (h.position - game.player.position).angle()
		game.player.start_melee()
	elif k == 50:
		var shields := game.enemies.filter(func(e): return e.kind == "h")
		_expect(shields.size() == 2, "riot shield blocks a blow from the front")
		var h: Enemy = shields[0]
		h.stun = 1.5                            # as if dashed into
		game.player.position = h.position + Vector2.from_angle(h.a) * 32.0
		game.player.melee_cd = 0.0
		game.player.aim = (h.position - game.player.position).angle()
		game.player.start_melee()
	elif k == 75:
		_expect(game.enemies.filter(func(e): return e.kind == "h").size() == 1, "knocked-down shield can be executed")
		mark = f
		step = 32


func _combo_flow() -> void:
	var k := f - mark
	if k == 2:
		game.load_level(1)
		game.set_state(Game.S.PLAY)
		game.st = 1.0
		game.aim_assist = false
		game._reset_combo()
		game.score = 0
		for i in 3:
			game.register_kill(game.player.position, 100, "TEST")
		_expect(game.tier() == 2 and game.perk("TRIPLE") and not game.perk("OVERDRIVE"), "three kills unlock DOUBLE and TRIPLE")
		_expect(game.score == 100 + 200 + 300, "chain multiplies points")
		# set up a ricochet: stand between a guard and a wall, shoot the wall
		game.combo = 5
		game.combo_t = 30.0
		var ok := false
		for e in game.enemies:
			for d in 16:
				var dir := Vector2.from_angle(d * TAU / 16.0)
				var dist := 0.0
				while dist < 320.0 and not game.is_wall(e.position + dir * (dist + 8.0)):
					dist += 8.0
				if dist >= 90.0 and dist < 320.0:
					game.player.position = e.position + dir * 50.0
					game.player.aim = dir.angle()
					ok = true
					break
			if ok:
				break
		_expect(ok, "found a ricochet setup")
		mark = f - 2
		mark_n = game.enemies.size()
		game.assist_target = null
		game.fire()
	elif k == 40:
		print("ricochet: enemies %d -> %d, bounced=%s" % [mark_n, game.enemies.size(), game.bullet.bounced])
		_expect(game.bullet.bounced and game.enemies.size() < mark_n, "RICOCHET bullet turns back into a guard")
		game.combo = 6
		game.combo_t = 30.0
		for e in game.enemies:
			e.stun = 10.0                       # keep them out of the magnet check
	elif k == 140:
		print("magnet: state=%s alive=%s has=%s bullet=%s" % [Game.S.keys()[game.state], game.player.alive, game.player.has, str(game.bullet.flying) + " " + str(game.bullet.position.distance_to(game.player.position)) if is_instance_valid(game.bullet) else "none"])
		_expect(game.player.has, "MAGNET returns the round to the player")
		game.combo_t = 0.05
	elif k == 150:
		_expect(game.combo == 0 and game.tier() == 0, "chain lapses when the timer runs out")
		mark = f
		step = 33


func _mode_flow() -> void:
	var k := f - mark
	if k == 2:
		game.set_mode(1)
		game.start_run()
		game.set_state(Game.S.PLAY)
		game.register_kill(game.player.position, 100, "TEST")
		_expect(game.score == 50, "ghost mode pays half")
		var e: Enemy = game.enemies[0]
		e.st = Enemy.St.IDLE
		e.awareness = 0.0
		game.player.position = e.position + Vector2.from_angle(e.a) * 120.0
	elif k == 32:
		var e: Enemy = game.enemies[0]
		ghost_aw = e.awareness
		print("ghost awareness after 0.5s: %.2f" % ghost_aw)
		game.set_mode(0)
		game.start_run()
		game.set_state(Game.S.PLAY)
		e = game.enemies[0]
		e.st = Enemy.St.IDLE
		e.awareness = 0.0
		game.player.position = e.position + Vector2.from_angle(e.a) * 120.0
	elif k == 62:
		var e: Enemy = game.enemies[0]
		print("assault awareness after 0.5s: %.2f" % e.awareness)
		_expect(ghost_aw > 0.0 and ghost_aw < e.awareness * 0.75, "ghost guards notice you more slowly")
		# fast, unseen exit with a live chain
		game.load_level(0)
		game.set_state(Game.S.PLAY)
		game.spotted = false
		game.lvl_t = 2.0
		game.combo = 3
		game.combo_t = 1.0
		var before := game.score
		game._room_report()
		var labels: Array = game.report["lines"].map(func(l): return String(l[0]))
		print("room report: ", game.report)
		_expect("BLITZ" in labels and "UNSEEN" in labels, "fast unseen room earns blitz and unseen")
		_expect(game.score - before >= Game.BLITZ_BONUS + Game.UNSEEN_BONUS, "bonuses add to the score")
		_expect(game.combo == 3 and game.combo_t >= 2.5, "chain carries into the next room")
		game.spotted = true
		game.lvl_t = 999.0
		game._room_report()
		labels = game.report["lines"].map(func(l): return String(l[0]))
		_expect(not ("BLITZ" in labels or "UNSEEN" in labels), "slow, spotted room earns neither")
		game._reset_combo()
		# finishers leave the right corpse and throw gore
		game.load_level(1)
		game.set_state(Game.S.PLAY)
		var styles := {"behead": "headless", "bisect": "legs", "stomp": "pulp"}
		for st in styles:
			game.kill(game.enemies[0], 0.0, false, st)
			var body: Body = game.bodies[game.bodies.size() - 1]
			_expect(body.style == styles[st], "%s finisher leaves a %s corpse" % [st, styles[st]])
		_expect(game.gore.bits.size() > 20, "finishers throw gore")
		mark = f
		step = 34


func _aim_throw(kind: String) -> Enemy:
	game.load_level(1)
	game.set_state(Game.S.PLAY)
	for it in game.items.duplicate():
		game.items.erase(it)
		it.queue_free()
	var e: Enemy = game.enemies[0]
	for o in game.enemies:
		if o != e:
			o.stun = 30.0
	e.st = Enemy.St.IDLE
	for d in 16:
		var u := Vector2.from_angle(d * TAU / 16.0)
		var p := e.position + u * 90.0
		if not game.is_wall(p) and game.los(p, e.position):
			game.player.position = p
			game.player.aim = (-u).angle()
			break
	game.assist_target = null
	game.player.item = kind
	game.throw_item()
	return e


func _item_flow() -> void:
	var k := f - mark
	if k == 2:
		game.aim_assist = false
		_aim_throw("knife")
		mark_n = game.enemies.size()
	elif k == 30:
		_expect(game.enemies.size() == mark_n - 1, "thrown knife kills")
		_expect(game.items.any(func(i): return i.kind == "knife" and not i.flying), "knife lands where it hit")
		thrown = _aim_throw("bat")
	elif k == 40:
		print("bat: state=%s alive=%s item=%s stun=%.2f items=%s" % [Game.S.keys()[game.state], game.player.alive, game.player.item, thrown.stun if is_instance_valid(thrown) else -9.0, game.items.map(func(i): return i.kind)])
		_expect(thrown.stun > 0.0, "thrown bat knocks a guard down")
		_expect(game.player.item == "", "throwing empties your hand")
		game.spawn_item("bottle", game.player.position + Vector2(6, 0))
	elif k == 44:
		_expect(game.player.item == "bottle", "walking over a throwable picks it up")
		# bottle against a wall near an idle guard draws him over
		game.load_level(1)
		game.set_state(Game.S.PLAY)
		var e: Enemy = game.enemies[0]
		e.st = Enemy.St.IDLE
		for d in 16:
			var u := Vector2.from_angle(d * TAU / 16.0)
			var dist := 24.0
			while dist < 140.0 and not game.is_wall(e.position + u * dist):
				dist += 4.0
			if dist < 140.0:
				var it := game.spawn_item("bottle", e.position + u * 24.0)
				it.launch(e.position + u * 24.0, u)
				break
		thrown = e
		game.player.position = Vector2(-1000, -1000)
	elif k == 70:
		print("bottle lure: guard state ", Enemy.St.keys()[thrown.st])
		_expect(thrown.st == Enemy.St.INVESTIGATE, "shattered bottle lures a guard")
		mark = f
		step = 35


func _door_flow() -> void:
	var k := f - mark
	var T := Game.T
	if k == 2:
		game.load_level(0)
		game.set_state(Game.S.PLAY)
		game.st = 1.0
		_expect(game.doors.size() == 3, "room 1 has three door tiles")
		# a guard stands right behind the single door; kick it in from the south
		var dc := Vector2(18 * T + T / 2.0, 9 * T + T / 2.0)
		thrown = game.enemies[1] if game.enemies[1].position.y > 150.0 else game.enemies[0]
		thrown.position = dc + Vector2(0, -36)
		thrown.prev_pos = thrown.position
		game.player.position = dc + Vector2(0, 30)
		game.player.aim = -PI / 2.0
		game.player.melee_cd = 0.0
		game.player.start_melee()
		_expect(not game.doors.has(Vector2i(18, 9)), "melee kicks a door open")
	elif k == 12:
		_expect(thrown.stun > 0.0, "kicked door flattens the guard behind it")
		# dash into a double door
		game.player.position = Vector2(8 * T + T / 2.0, 6 * T + T)
		game.player.dash_dir = Vector2.RIGHT
		game.player.dash_t = 0.15
	elif k == 22:
		_expect(game.doors.is_empty(), "dashing into a double door kicks both leaves")
		# a guard boxed in behind a door lets himself out to chase you
		game.load_level(3)
		game.set_state(Game.S.PLAY)
		for e in game.enemies:
			if e.kind == "b":
				thrown = e
			else:
				e.stun = 30.0
		game.player.position = Vector2(16 * T + T / 2.0, 10 * T + T / 2.0)
		thrown.last_seen = game.player.position
		thrown.enter_chase(false)
	elif k == 200:
		_expect(not (game.doors.has(Vector2i(15, 8)) and game.doors.has(Vector2i(16, 8))), "guards open doors themselves")
		mark = f
		step = 36


func _brute_setup() -> Enemy:
	game.load_level(3)
	game.set_state(Game.S.PLAY)
	game.st = 1.0
	var b: Enemy = null
	for e in game.enemies:
		if e.kind == "b":
			b = e
		else:
			e.stun = 30.0
	return b


func _brute_flow() -> void:
	var k := f - mark
	var T := Game.T
	if k == 2:
		thrown = _brute_setup()
		_expect(thrown.hp == 2, "brute has two hit points")
		# shoot him from just outside his box
		game.kick_door(Vector2i(15, 8), Vector2.DOWN)
		thrown.position = Vector2(16 * T, 7 * T + 8)
		thrown.prev_pos = thrown.position
		game.player.position = Vector2(16 * T, 11 * T)
		game.player.aim = -PI / 2.0
		game.aim_assist = false
		game.assist_target = null
		game.fire()
	elif k == 20:
		_expect(is_instance_valid(thrown) and thrown.hp == 1, "a bullet staggers a brute instead of killing him")
		_expect(game.bullet and not game.bullet.flying, "the brute soaks the round")
		# dash into him: you bounce off
		thrown.stun = 0.0
		thrown.st = Enemy.St.IDLE
		game.player.position = thrown.position + Vector2(0, 40)
		game.player.dash_dir = Vector2.UP
		game.player.dash_t = 0.15
	elif k == 26:
		_expect(thrown.stun <= 0.0, "dashing doesn't knock a brute down")
		# charge into a wall
		thrown = _brute_setup()
		game.player.position = Vector2(26 * T, 14 * T)
		thrown.charge_dir = Vector2.LEFT
		thrown.charging = Enemy.CHARGE_TIME
		thrown.st = Enemy.St.CHASE
	elif k == 70:
		_expect(thrown.stun > 0.0, "a charging brute stuns himself on a wall")
		# a charge through a grunt tramples him
		thrown = _brute_setup()
		var g := game.enemies.filter(func(e): return e.kind == "s")[0] as Enemy
		thrown.position = Vector2(24 * T, 12 * T + 16)
		thrown.prev_pos = thrown.position
		g.position = thrown.position + Vector2(-60, 0)
		g.prev_pos = g.position
		mark_n = game.enemies.size()
		game.player.position = Vector2(2 * T, 2 * T)
		thrown.charge_dir = Vector2.LEFT
		thrown.charging = Enemy.CHARGE_TIME
		thrown.st = Enemy.St.CHASE
	elif k == 100:
		_expect(game.enemies.size() == mark_n - 1, "a charging brute tramples a guard in his way")
		mark_n = 0
		mark = f
		step = 37


func _alarm_setup() -> Enemy:
	game.load_level(4)
	game.set_state(Game.S.PLAY)
	game.st = 1.0
	var r: Enemy = null
	for e in game.enemies:
		if e.kind == "a":
			r = e
		else:
			e.stun = 30.0
	game.player.position = Vector2(14 * Game.T, 2 * Game.T)
	r.last_seen = game.player.position
	r.enter_chase(true)
	return r


func _alarm_flow() -> void:
	var k := f - mark
	if k == 2:
		thrown = _alarm_setup()
		_expect(game.panels.size() == 2, "room 5 has two alarm panels")
	elif k > 2 and k < 600 and mark_n == 0:
		if game.alarm:
			mark_n = 1
			print("alarm raised after %.1fs" % ((k - 2) / 60.0))
			_expect(game.enemies.all(func(e): return e.st == Enemy.St.CHASE), "the alarm sends every guard after you")
			_expect(game.spotted, "an alarm counts as being spotted")
			thrown = _alarm_setup()
			mark = f - 700
	elif k == 600:
		_expect(false, "alarm runner reaches a panel and raises the alarm")
	elif k == 715:
		var before := game.score
		game.kill(thrown, 0.0)
		_expect(game.score > before, "dropping a runner on his way pays a bonus")
	elif k == 900:
		_expect(not game.alarm, "a dead runner raises no alarm")
		mark_n = 0
		mark = f
		step = 38


func _btn(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)


func _axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)


func _expect(cond: bool, what: String) -> void:
	if not cond:
		failures.append(what)
	print(("  ok   " if cond else "  FAIL ") + what)


func _pad_flow() -> void:
	# presses are held for several frames, like a real thumb
	match f:
		30: _btn(JOY_BUTTON_A, true)
		36: _btn(JOY_BUTTON_A, false)
		42:
			_expect(game.state == Game.S.INTRO, "controller A starts the run")
			_expect(game.using_pad, "game switched to controller prompts")
		44: _btn(JOY_BUTTON_A, true)
		48: _btn(JOY_BUTTON_A, false)
		50:
			_expect(game.state == Game.S.INTRO and (game.radio_i > 0 or game.radio_c >= String(game.radio[0][1]).length()), "controller A moves the radio along")
		60: _btn(JOY_BUTTON_START, true)
		66: _btn(JOY_BUTTON_START, false)
		72:
			_expect(game.state == Game.S.PLAY, "controller Start skips the radio into the room")
			_axis(JOY_AXIS_RIGHT_Y, 1.0)   # aim screen-down
		90:
			var want := game.screen_vec_to_world(Vector2.DOWN).angle()   # screen-down in iso
			_expect(absf(angle_difference(game.player.aim, want)) < 0.2, "right stick aims")
			_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		96: _axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		100:
			_expect(game.bullet != null and not game.player.has, "right trigger fires")
			_axis(JOY_AXIS_RIGHT_Y, 0.0)
		110: _btn(JOY_BUTTON_START, true)
		116: _btn(JOY_BUTTON_START, false)
		122: _expect(game.state == Game.S.PAUSE, "Start pauses")
		140: _btn(JOY_BUTTON_START, true)
		146: _btn(JOY_BUTTON_START, false)
		152:
			_expect(game.state == Game.S.PLAY, "Start resumes")
			mark = f
			step = 0


func _force_rooms() -> void:
	if game.state == Game.S.END:
		print("RUN COMPLETE grade=", game.end_info["grade"], " score=", game.end_info["score"])
		mark = f
		step = 40
		return
	if game.state != Game.S.PLAY:
		if game.state == Game.S.DEAD:
			game.restart_level()
		game.set_state(Game.S.PLAY)
		return
	if game.lvl != last_lvl:
		last_lvl = game.lvl
		mark = f
		print("room ", game.lvl + 1, ": ", Levels.DATA[game.lvl]["name"], "  enemies=", game.enemies.size())
	if f == mark + 3:
		for e in game.enemies.duplicate():
			if not is_instance_valid(e):
				continue
			if e.kind == "B":
				while is_instance_valid(e) and e.hp > 0:
					var b := Bullet.new()
					b.game = game
					game.ents.add_child(b)
					game.boss_hit(e, Vector2.RIGHT, b)
					b.queue_free()
		for e in game.enemies.duplicate():
			game.kill(e, 0.0)
		game.bullet = null
		game.player.has = true
	if f == mark + 30:
		game.player.position = game.exit_pos


func _finish() -> void:
	if failures.is_empty():
		print("SMOKE TEST PASSED")
	else:
		print("SMOKE TEST FAILED: ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)


func _melee2_setup(i: int) -> void:
	game.load_level(i)
	game.set_state(Game.S.PLAY)
	game.st = 1.0
	game.aim_assist = false
	for e in game.enemies:
		e.stun = 30.0


func _melee2_flow() -> void:
	var k := f - mark
	var pl := game.player
	var T := Game.T
	# --- the string: slash, backhand, spin
	if k == 2:
		_melee2_setup(0)
		pl = game.player
		for e in game.enemies:
			e.position += Vector2(2000, 0)
		pl.press_melee()
		_expect(pl.swing == "slash", "first press is a slash")
	elif k == 9:
		pl.press_melee()
		_expect(pl.queued, "a press mid-swing queues the next blow")
	elif k == 20:
		_expect(pl.melee_t >= 0.0 and pl.swing == "back", "string continues into a backhand")
		pl.press_melee()
	elif k == 40:
		_expect(pl.swing == "spin", "third blow of the string is a spin")
	# --- heavy breaks a riot shield from the front
	elif k == 60:
		_melee2_setup(4)
		pl = game.player
		var h: Enemy = null
		for e in game.enemies:
			if e.kind == "h":
				h = e
				break
		h.stun = 0.0
		thrown = h
		pl.position = h.position + Vector2.from_angle(h.a) * 44.0
		pl.aim = (h.position - pl.position).angle()
		pl.hold_t = 0.6
		pl.charge = Player.CHARGE_FULL
		pl.release_melee()
		_expect(pl.swing == "heavy", "released charge throws a heavy")
	elif k == 85:
		_expect(is_instance_valid(thrown) and thrown in game.enemies and thrown.stun > 0.0, "heavy breaks a riot guard instead of bouncing")
	# --- parry sends a gunner's round back at him
	elif k == 100:
		_melee2_setup(3)
		pl = game.player
		var s: Enemy = null
		for e in game.enemies:
			if e.kind == "s":
				for j in 8:
					var ang: float = e.a + j * TAU / 8.0
					var spot: Vector2 = e.position + Vector2.from_angle(ang) * 150.0
					if not game.is_wall(spot) and game.los(e.position, spot):
						s = e
						pl.position = spot
						break
			if s:
				break
		thrown = s
		var u: Vector2 = (pl.position - s.position).normalized()
		var eb := EnemyBullet.new()
		eb.game = game
		eb.position = pl.position - u * 40.0
		eb.vel = u * 600.0
		eb.shooter = s
		game.ents.add_child(eb)
		pl._swing("slash", (-u).angle())
	elif k == 130:
		_expect(game.parries >= 1, "a swing parries an incoming round")
		_expect(not (thrown in game.enemies), "parried round kills the shooter")
	# --- wall smash: a guard against a wall goes into it
	elif k == 145:
		_melee2_setup(0)
		pl = game.player
		var g: Enemy = game.enemies[0]
		var cell := Vector2i(-1, -1)
		for r in range(1, Game.ROWS - 1):
			for c in range(2, Game.COLS - 1):
				if game.grid[r][c] == 1 and game.grid[r][c - 1] == 0 and game.grid[r][c - 2] == 0 and game.grid[r][c - 3] == 0 and game.wall_at.has(Vector2i(c, r)):
					cell = Vector2i(c, r)
					break
			if cell.x >= 0:
				break
		g.stun = 0.0
		g.position = Vector2((cell.x - 1) * T + T / 2.0, cell.y * T + T / 2.0)
		g.st = Enemy.St.CHASE
		pl.position = g.position - Vector2(36, 0)
		pl.aim = 0.0
		mark_n = cell.x * 100 + cell.y
		pl._swing("slash", 0.0)
	elif k == 165:
		var wt: WallTile = game.wall_at[Vector2i(mark_n / 100, mark_n % 100)]
		_expect(wt.stains.size() > 0, "a strike against a wall smashes the guard into it")
		print("melee v2: parries=", game.parries)
		mark = f
		step = 31


var saved_meta := {}
var STACK_SEED := 4242   # fixed so the generated floors are the same on every run
var stack_d := 0
var probe := Vector2i.ZERO


func _room_of(type: String) -> Vector2i:
	var rooms: Dictionary = game.run["map"]["rooms"]
	for c in rooms:
		if rooms[c]["type"] == type:
			return c
	return Vector2i(-1, -1)


func _gate_room(kind: String) -> Vector2i:
	var rooms: Dictionary = game.run["map"]["rooms"]
	for c in rooms:
		for d in rooms[c]["gates"]:
			if rooms[c]["gates"][d] == kind:
				return c
	return Vector2i(-1, -1)


## Enters a room for a check. Guards are taken out unless the check needs
## them, so a guard can't reach the player mid-check and spend the armour.
func _enter(c: Vector2i, keep_guards := false) -> void:
	game._enter_room(c, -1)
	game.set_state(Game.S.PLAY)
	game.st = 1.0
	if not keep_guards:
		for e in game.enemies:
			if is_instance_valid(e) and not e.echo:
				e.queue_free()
		game.enemies = game.enemies.filter(func(e): return is_instance_valid(e) and e.echo)


func _stack_flow() -> void:
	var k := f - mark
	var pl: Player = game.player
	if k == 1:
		saved_meta = game.meta.duplicate(true)
		game.meta = {"marks": 20, "relics": {}, "ups": {}, "echo": {}, "runs": 0, "wins": 0, "best_floor": 0}
		game.set_mode(2)
		game.start_run()
		_expect(game.state == Game.S.SAFE, "the Stack opens on the safehouse")
		_expect(game.buy_upgrade(0) and int(game.meta["marks"]) == 18, "marks buy a safehouse upgrade")
		_expect(game.buy_upgrade(1) and int(game.meta["marks"]) == 13, "old vest bought")
		_expect(not game.buy_upgrade(1), "a maxed upgrade can't be bought again")
		seed(STACK_SEED)
		game.begin_stack()
		var rooms: Dictionary = game.run["map"]["rooms"]
		_expect(game.state == Game.S.INTRO and game.stack, "descending opens floor one")
		_expect(int(game.run["brass"]) == 15 and int(game.run["armor"]) == 1, "stash and vest apply")
		_expect(rooms.size() >= 10 and _room_of("elite").x >= 0 and _room_of("key").x >= 0 and _room_of("shop").x >= 0, "floor has a lift, a keycard room and a fence")
		_expect(Stack._depths(rooms, game.run["map"]["start"]).size() == rooms.size(), "every room on the floor is connected")
		game.set_state(Game.S.PLAY)
		game.st = 1.0
		_expect(game.cleared and game.seals.is_empty(), "the stairwell starts clear")
		var room := game.cur_room()
		stack_d = room["links"].find(true)
		pl = game.player
		probe = room["c"] + Stack.DIRS[stack_d]
		pl.position = [Vector2(448, 12), Vector2(Game.W - 12, 256), Vector2(448, Game.H - 12), Vector2(12, 256)][stack_d]
	elif k == 6:
		_expect(game.run["cur"] == probe and game.cur_room()["visited"], "walking out of an opening loads the next room")
		var near := Stack.entry_point((stack_d + 2) % 4)
		_expect(pl.position.distance_to(near) < 40.0, "you come in by the opposite side")
		if not game.enemies.is_empty():
			_expect(not game.seals.is_empty(), "a room with guards seals its ways out")
		var b0 := int(game.run["brass"])
		for e in game.enemies.duplicate():
			game.kill(e, 0.0)
		_expect(int(game.run["brass"]) > b0 or b0 == int(game.run["brass"]) and game.enemies.is_empty(), "kills pay brass")
	elif k == 10:
		_expect(game.cleared and game.seals.is_empty() and game.cur_room()["cleared"], "clearing a room drops the seals")
		# the Fence
		_enter(_room_of("shop"))
		game.run["brass"] = 300
		_expect(game.pedestals.size() == 3, "the Fence lays out three pieces of chrome")
		pl = game.player
		pl.position = game.pedestals[0]["p"]
	elif k == 70:
		_expect(game.run["mods"].size() == 1 and int(game.run["brass"]) < 300, "standing on a pedestal buys it")
		_enter(_room_of("clinic"))
		pl = game.player
		pl.position = game.pedestals[1]["p"]
	elif k == 130:
		_expect(game.run["mods"].size() == 2 and game.pedestals.is_empty(), "the clinic gives one mod and the rest go")
		# the keycard door to the lift
		_enter(_gate_room("key"))
		var cell := Vector2i(-1, -1)
		for c in game.doors:
			if game.doors[c]["lock"] == "key":
				cell = c
		_expect(cell.x >= 0, "the lift's door is a keycard door")
		game.kick_door(cell, Vector2.UP)
		_expect(game.doors.has(cell), "a keycard door ignores a kick")
		game.run["key"] = true
		game.gate_msg_t = 0.0
		game.kick_door(cell, Vector2.UP)
		_expect(not game.doors.has(cell) and not game.cur_room()["open"].is_empty(), "the keycard opens it, and it stays open")
		# laser grid
		_enter(_gate_room("laser"))
		_expect(not game.lasers.is_empty(), "a laser grid guards a cache")
	elif k == 132:
		pl = game.player
		_expect(pl.collision_mask & 8 != 0, "without the relic the grid stops you")
		game.meta["relics"]["phase"] = true
		pl.dash_t = 0.1
	elif k == 133:
		_expect(game.player.collision_mask & 8 == 0, "with PHASE DASH a dash goes through the grid")
		game.meta["relics"].erase("phase")
		# armour, then death, then the Echo
		game.run["brass"] = 37
		game.run["armor"] = 1        # the clinic may have handed out Kevlar Weave
		game.run["deadman"] = false
		game.player.inv = 0.0
		game.player_die()
		_expect(game.player.alive and int(game.run["armor"]) == 0, "an armour plate soaks a killing blow")
		game.player.inv = 0.0
		game.player_die()
		_expect(game.state == Game.S.DEAD and int(game.meta["echo"].get("brass", 0)) == 37, "dying leaves your brass with an Echo")
		_expect(int(game.meta["marks"]) >= 13, "the run pays marks")
	elif k == 140:
		game.open_safehouse()
		seed(STACK_SEED + 1)
		game.begin_stack()
		_expect(game.run["echo_room"].x >= 0, "the Echo waits in a room of the floor you fell on")
		_enter(game.run["echo_room"])
		var echo: Enemy = null
		for e in game.enemies:
			if e.echo:
				echo = e
		_expect(echo != null, "the Echo is there")
		var b0 := int(game.run["brass"])
		if echo:
			game.kill(echo, 0.0)
		_expect(int(game.run["brass"]) >= b0 + 37 and game.meta["echo"].is_empty(), "killing the Echo gives the brass back")
		# the lift
		_enter(_room_of("elite"))
		for e in game.enemies.duplicate():
			game.kill(e, 0.0)
	elif k == 146:
		_expect(game.exit_pos.x >= 0.0 and game.cleared, "the lift opens once the lobby is clear")
		game.player.position = game.exit_pos
	elif k == 152:
		_expect(int(game.run["floor"]) == 1 and game.state == Game.S.INTRO, "the lift goes up a floor")
		game.set_state(Game.S.PLAY)
		_enter(_gate_room("steel"))
		var cell := Vector2i(-1, -1)
		for c in game.doors:
			if game.doors[c]["lock"] == "steel":
				cell = c
		_expect(cell.x >= 0, "floor two has a steel shutter")
		game.kick_door(cell, Vector2.UP, true)
		_expect(game.doors.has(cell), "a heavy can't break steel without the relic")
		game.meta["relics"]["breach"] = true
		game.gate_msg_t = 0.0
		game.kick_door(cell, Vector2.UP, false)
		_expect(game.doors.has(cell), "a plain kick still can't")
		game.kick_door(cell, Vector2.UP, true)
		_expect(not game.doors.has(cell), "BREACHER heavy tears the shutter open")
		# the penthouse
		game._enter_floor(3)
		game.set_state(Game.S.PLAY)
		_expect(game.cur_room()["type"] == "boss" and game.enemies.any(func(e): return e.kind == "B"), "the top floor is the penthouse")
		for e in game.enemies.duplicate():
			if not is_instance_valid(e):
				continue
			if e.kind == "B":
				while is_instance_valid(e) and e.hp > 0:
					var b := Bullet.new()
					b.game = game
					game.ents.add_child(b)
					game.boss_hit(e, Vector2.RIGHT, b)
					b.queue_free()
		for e in game.enemies.duplicate():
			if is_instance_valid(e):
				game.kill(e, 0.0)
		game.bullet = null
		game.player.has = true
	elif k == 160:
		for e in game.enemies.duplicate():
			if is_instance_valid(e):
				game.kill(e, 0.0)
	elif k == 170:
		game.player.position = game.exit_pos
	elif k == 178:
		_expect(game.state == Game.S.END and game.end_info.get("won", false), "clearing the penthouse wins the run")
		print("stack: marks=", game.meta["marks"], " runs=", game.meta["runs"], " wins=", game.meta["wins"])
		game.meta = saved_meta
		game.set_mode(0)
		_finish()
