class_name Game
extends Node2D
## Run state, level loading, sound propagation, aim assist and scoring.

const T := 32
const COLS := 28
const ROWS := 16
const W := COLS * T
const H := ROWS * T
const GUNSHOT_TILES := 7.0   # how far (in walkable tiles) a shot carries
const IMPACT_TILES := 5.0    # a bullet striking a wall
const BODY_TILES := 3.0      # a body hitting the floor
# isometric projection: world (top-down) -> screen
## Camera: top-down, tilted slightly forward so walls still show their south face.
const ISO_X := Vector2(0.94, 0.0)
const ISO_Y := Vector2(0.0, 0.74)
const ISO_ORIGIN := Vector2(27, 72)

enum S { TITLE, INTRO, PLAY, DEAD, END, PAUSE, SAFE }

## Combo tiers: reaching `at` kills in a chain unlocks the perk for as long
## as the chain stays alive.
const TIERS := [
	{"at": 2, "name": "DOUBLE", "perk": "Wider pickup", "col": "#d9d2c0"},
	{"at": 3, "name": "TRIPLE", "perk": "Kill-cam", "col": "#c9a24a"},
	{"at": 4, "name": "OVERDRIVE", "perk": "Speed + quick dash", "col": "#e0463c"},
	{"at": 5, "name": "RICOCHET", "perk": "Bullet seeks after a wall hit", "col": "#e07a2c"},
	{"at": 6, "name": "MAGNET", "perk": "Bullet flies back to you", "col": "#f0c040"},
	{"at": 8, "name": "GODLIKE", "perk": "Kills unleash an EMP", "col": "#ffffff"},
]
const COMBO_WINDOW := 3.2

## Play styles picked on the title screen. Ghost is gentler but pays half.
const MODES := [
	{"name": "ASSAULT", "line1": "Full points. Time, blitz and chain bonuses.", "line2": "Guards are sharp. Be fast.", "col": "#e0463c",
		"mult": 1.0, "detect": 1.0, "hear": 1.0},
	{"name": "GHOST", "line1": "Guards are slower to notice and hear less.", "line2": "Half points. Unseen bonus stays full.", "col": "#8fb3c9",
		"mult": 0.5, "detect": 0.55, "hear": 0.7},
	{"name": "THE STACK", "line1": "Roguelite climb. Floors rebuild every run.", "line2": "Relics stay yours. Your Echo keeps the brass.", "col": "#c86bff",
		"mult": 1.0, "detect": 1.0, "hear": 1.0, "stack": true},
]
const BLITZ_FRACTION := 0.6   # clear a room this far under par for a blitz bonus
const BLITZ_BONUS := 400
const UNSEEN_BONUS := 250
const TIME_BONUS_PER_S := 40.0

var mode := 0
var stack := false            # this room is part of a Stack run
var run := {}                 # the Stack run in progress
## kept between runs: marks, relics, safehouse upgrades, the Echo
var meta := {"marks": 0, "relics": {}, "ups": {}, "echo": {}, "runs": 0, "wins": 0, "best_floor": 0}
var lasers := {}              # Vector2i -> true: laser grid cells
var locks := {}               # Vector2i -> "steel" | "key"
var seals: Array = []         # {body, p, d}: red barriers over the ways out until the room is clear
var pedestals: Array = []     # {p, kind, id, price, hold, i}
var safe_sel := 0
var wipe := 0.0               # black fade between rooms
var gate_msg_t := 0.0
var show_perf := false        # F3: frame rate, memory and GPU readout
var perf_log_t := 0.0
var title_sel := 0            # title menu: 0 start, 1 exit
const TITLE_START := Rect2(W / 2.0 - 170, 446, 160, 40)
const TITLE_EXIT := Rect2(W / 2.0 + 10, 446, 160, 40)
var bests := {}
var spotted := false          # any guard went to full alert this room
var room_kill_pts := 0
var report := {}              # breakdown of the room just cleared

var state: int = S.TITLE
var st := 0.0
var lvl := 0
var grid: Array = []
var astar: AStarGrid2D
var world: Node2D
var decals: Decals
var ents: Node2D
var fx: Node2D
var overlay: Overlay
var gore: Gore
var zoom_kick := 0.0
var focus_p := Vector2.ZERO     # kill-cam: where the camera leans in
var focus_t := 0.0              # time left on the kill-cam
var focus_len := 0.0
var impact := 0.0               # impact frame: a few frames of hard duotone
var lines_p := Vector2.ZERO     # radial speed lines out from a kill
var lines_t := 0.0
var combo_punch := 0.0          # HUD counter slam
var combo_prev := 0
var look := Vector2.ZERO        # camera look-ahead, screen pixels
var muzzles: Array = []         # {p, a, t, s}: flashes drawn by the overlay
var floor_layer: Node2D
var vis: Node2D
var wall_at := {}      # Vector2i -> WallTile, for blood on walls
var bodies_node: Node2D
var iso_t := Transform2D(ISO_X, ISO_Y, ISO_ORIGIN)
var ripples: Array = []
var post: ShaderMaterial
var player: Player
var enemies: Array = []
var bodies: Array = []
var bullet: Bullet = null
var exit_pos := Vector2.ZERO
var spawns: Array = []
var items: Array = []         # Throwables lying around or in flight
var doors := {}               # Vector2i -> {tile, body, horiz} for closed doors
var slabs: Array = []         # doors knocked off their hinges, on the floor
var panels: Array = []        # alarm panel spots (floor tiles against a wall)
var alarm := false
var alarm_t := 0.0
var siren_t := 0.0
var cleared := false
var run_t := 0.0
var lvl_t := 0.0
var deaths := 0
var score := 0
var lvl_score0 := 0
var shake := 0.0
var hitstop := 0.0
var slow := 0.0
var flash := 0.0
var ts := 1.0
var aim_assist := true
var using_pad := false
var pad_device := -1
var pad_ps := false
var toast_text := ""
var toast_t := 0.0
var pause_from_play := false
var pops: Array = []
var end_info := {}
var best := {}
var pal: Array = []
var theme: Dictionary = {}
var lamps: Array = []            # [PointLight2D, base energy, flickers]
var flash_lights: Array = []     # short-lived muzzle / impact lights [light, t, life, energy]
var player_light: PointLight2D
static var UNSHADED: CanvasItemMaterial
static var LIGHT_TEX: GradientTexture2D
var rng := RandomNumberGenerator.new()
var cam: Camera2D
var hud: Hud
var assist_target: Enemy = null
var combo := 0
var combo_t := 0.0
var combo_pts := 0
var best_combo := 0
var parries := 0
var radio: Array = []          # [speaker, line] pairs for this room's card
var radio_i := 0
var radio_c := 0.0             # characters typed of the current line
var radio_wait := 0.0
var radio_heard := {}          # rooms whose radio already played this run
var announce := ""
var announce_t := 0.0
var announce_col := Color.WHITE


func _ready() -> void:
	_setup_input()
	Input.joy_connection_changed.connect(_on_joy_connection)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		pad_device = pads[0]
		_detect_pad_style(pad_device)
	cam = Camera2D.new()
	cam.position = Vector2(W / 2.0, H / 2.0)
	add_child(cam)
	cam.make_current()
	var post_layer := CanvasLayer.new()
	post_layer.layer = 5
	add_child(post_layer)
	var post_rect := ColorRect.new()
	post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post = ShaderMaterial.new()
	post.shader = load("res://shaders/post.gdshader")
	post_rect.material = post
	post_layer.add_child(post_rect)
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	_load_best()
	_cap_frame_rate()
	load_level(0)
	set_state(S.TITLE)


# ---------------------------------------------------------------- input

func _setup_input() -> void:
	_act("move_left", [_k(KEY_A), _k(KEY_LEFT), _ja(JOY_AXIS_LEFT_X, -1.0), _jb(JOY_BUTTON_DPAD_LEFT)], 0.25)
	_act("move_right", [_k(KEY_D), _k(KEY_RIGHT), _ja(JOY_AXIS_LEFT_X, 1.0), _jb(JOY_BUTTON_DPAD_RIGHT)], 0.25)
	_act("move_up", [_k(KEY_W), _k(KEY_UP), _ja(JOY_AXIS_LEFT_Y, -1.0), _jb(JOY_BUTTON_DPAD_UP)], 0.25)
	_act("move_down", [_k(KEY_S), _k(KEY_DOWN), _ja(JOY_AXIS_LEFT_Y, 1.0), _jb(JOY_BUTTON_DPAD_DOWN)], 0.25)
	_act("aim_left", [_ja(JOY_AXIS_RIGHT_X, -1.0)], 0.2)
	_act("aim_right", [_ja(JOY_AXIS_RIGHT_X, 1.0)], 0.2)
	_act("aim_up", [_ja(JOY_AXIS_RIGHT_Y, -1.0)], 0.2)
	_act("aim_down", [_ja(JOY_AXIS_RIGHT_Y, 1.0)], 0.2)
	_act("fire", [_m(MOUSE_BUTTON_LEFT), _ja(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.4)
	_act("dash", [_k(KEY_SPACE), _k(KEY_SHIFT), _jb(JOY_BUTTON_A), _ja(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.4)
	_act("throw", [_k(KEY_G), _m(MOUSE_BUTTON_MIDDLE), _jb(JOY_BUTTON_LEFT_SHOULDER)], 0.5)
	_act("melee", [_k(KEY_F), _k(KEY_E), _m(MOUSE_BUTTON_RIGHT), _jb(JOY_BUTTON_RIGHT_SHOULDER), _jb(JOY_BUTTON_X)], 0.5)
	_act("restart", [_k(KEY_R), _jb(JOY_BUTTON_Y)], 0.5)
	_act("assist", [_k(KEY_TAB), _jb(JOY_BUTTON_BACK)], 0.5)
	_act("music", [_k(KEY_M)], 0.5)
	_act("fullscreen", [_k(KEY_F11)], 0.5)
	_act("perf", [_k(KEY_F3)], 0.5)
	_act("confirm", [_k(KEY_ENTER), _jb(JOY_BUTTON_A)], 0.5)
	_act("pause", [_k(KEY_ESCAPE), _k(KEY_P), _jb(JOY_BUTTON_START)], 0.5)
	_act("back", [_k(KEY_Q), _jb(JOY_BUTTON_B)], 0.5)


func _act(action: String, events: Array, dz: float) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, dz)
	for e in events:
		InputMap.action_add_event(action, e)


func _k(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _m(b: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = b
	return e


func _jb(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	return e


func _ja(axis: JoyAxis, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	return e


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 2.0:
		using_pad = false
	elif event is InputEventKey:
		using_pad = false
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		using_pad = true
		if event.device != pad_device:
			pad_device = event.device
			_detect_pad_style(event.device)


func _detect_pad_style(device: int) -> void:
	var n := Input.get_joy_name(device).to_lower()
	pad_ps = n.contains("ps") or n.contains("playstation") or n.contains("dualshock") or n.contains("dualsense") or n.contains("sony")


func _on_joy_connection(device: int, connected: bool) -> void:
	if connected:
		toast("Controller connected: " + Input.get_joy_name(device))
		if pad_device == -1:
			pad_device = device
			_detect_pad_style(device)
	else:
		toast("Controller disconnected")
		if device == pad_device:
			pad_device = -1
			using_pad = false
			if state == S.PLAY:
				set_state(S.PAUSE)


## Button label for the current input device: btn("Click", "RT", "R2")
func btn(kb: String, xbox: String, ps := "") -> String:
	if not using_pad:
		return kb
	return ps if (pad_ps and ps != "") else xbox


func toast(text: String) -> void:
	toast_text = text
	toast_t = 3.0


## Controller rumble. Weak/strong motor strength 0..1.
func rumble(weak: float, strong: float, dur: float) -> void:
	if not using_pad:
		return
	for id in Input.get_connected_joypads():
		Input.start_joy_vibration(id, weak, strong, dur)


# ---------------------------------------------------------------- loop

func set_state(s: int) -> void:
	state = s
	st = 0.0


func _process(delta: float) -> void:
	st += delta
	if hitstop > 0.0:
		hitstop -= delta
		ts = 0.0
	elif slow > 0.0:
		slow -= delta
		ts = 0.35
	else:
		ts = 1.0
	if state == S.PLAY or state == S.DEAD:
		run_t += delta
	if state == S.PLAY:
		lvl_t += delta
	toast_t = maxf(0.0, toast_t - delta)
	shake = maxf(0.0, shake - delta * 40.0)
	flash = maxf(0.0, flash - delta * 2.5)
	# look-ahead: lean the view toward where you aim and where you're going
	var look_to := Vector2.ZERO
	if player and is_instance_valid(player) and player.alive and state == S.PLAY:
		look_to = iso_dir(player.aim) * 14.0 + iso_t.basis_xform(player.move_vel) * 0.03
	look = look.lerp(look_to, minf(1.0, delta * 3.0))
	focus_t = maxf(0.0, focus_t - delta)
	impact = maxf(0.0, impact - delta)
	lines_t = maxf(0.0, lines_t - delta)
	combo_punch = maxf(0.0, combo_punch - delta * 4.0)
	var fw := killcam()
	var to_focus := (iso(focus_p) - Vector2(W / 2.0, H / 2.0)) * 0.35 * fw
	cam.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake)) * 0.6 + look + to_focus
	for m in muzzles:
		m["t"] -= delta
	muzzles = muzzles.filter(func(m): return m["t"] > 0.0)
	zoom_kick = maxf(0.0, zoom_kick - delta * 0.5)
	if world:
		_update_lights(delta)
	cam.zoom = Vector2.ONE * (1.0 + zoom_kick + 0.16 * fw)
	for p in pops:
		p["t"] += delta
	pops = pops.filter(func(p): return p["t"] < 1.0)
	for n in ripples:
		n["t"] += delta * 1.4
	ripples = ripples.filter(func(n): return n["t"] < 1.0)
	announce_t = maxf(0.0, announce_t - delta)
	if state == S.PLAY and combo > 0:
		combo_t -= delta * maxf(ts, 0.35)
		if combo_t <= 0.0:
			_end_combo()
	var tr := tier()
	post.set_shader_parameter("aberration", shake * 0.3 + flash * 3.0 + tr * 0.25 + (announce_t * 4.0 if announce_t > 0.0 else 0.0))
	post.set_shader_parameter("hue_kick", 0.12 * announce_t if tr >= 4 else 0.0)
	post.set_shader_parameter("impact", 1.0 if impact > 0.0 else 0.0)
	Sfx.set_intensity(clampf((tr - 2) / 3.0, 0.0, 1.0) if state == S.PLAY else 0.0)

	_handle_menu_input()
	if state == S.INTRO:
		if radio_i < radio.size():
			var line: String = radio[radio_i][1]
			radio_c += delta * 50.0
			if radio_c >= line.length():
				radio_wait += delta
				if radio_wait > 1.5 + line.length() * 0.02:
					_next_radio()
		elif st > 1.8:
			set_state(S.PLAY)
	wipe = maxf(0.0, wipe - delta * 3.5)
	perf_log_t += delta
	if perf_log_t >= 10.0 and DisplayServer.get_name() != "headless":
		perf_log_t = 0.0
		_perf_log(perf_line())
	if state == S.PLAY:
		_update_assist()
		_update_slabs(delta * ts)
		_update_alarm(delta)
		_check_clear()
		_check_exit()
		if stack and state == S.PLAY:
			_stack_update(delta)

	var hide := (state == S.PLAY or state == S.INTRO or state == S.DEAD) or (using_pad and state != S.PAUSE)
	var want := Input.MOUSE_MODE_HIDDEN if hide else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != want:
		Input.mouse_mode = want
	Sfx.set_muffled(state != S.PLAY)
	if overlay:
		overlay.queue_redraw()
	hud.queue_redraw()


func _handle_menu_input() -> void:
	var go := Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("confirm")
	var pause := Input.is_action_just_pressed("pause")
	match state:
		S.TITLE:
			if Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right"):
				set_mode(wrapi(mode + (1 if Input.is_action_just_pressed("move_right") else -1), 0, MODES.size()))
				Sfx.play("swing")
			if can_quit() and (Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("move_down")):
				title_sel = 1 - title_sel
				Sfx.play("swing")
			if Input.is_action_just_pressed("back") and can_quit():
				title_sel = 1
			var mp := get_viewport().get_mouse_position()
			if not using_pad:
				if TITLE_START.has_point(mp):
					title_sel = 0
				elif can_quit() and TITLE_EXIT.has_point(mp):
					title_sel = 1
			if Input.is_action_just_pressed("fire") and not using_pad:
				var picked := -1
				for i in MODES.size():
					if title_card(i).has_point(mp):
						picked = i
				if picked >= 0:
					set_mode(picked)
					title_sel = 0
				elif can_quit() and TITLE_EXIT.has_point(mp):
					title_sel = 1
			if go or (pause and title_sel == 0):
				if title_sel == 1:
					get_tree().quit()
				else:
					start_run()
		S.INTRO:
			if pause and st > 0.2:
				radio_i = radio.size()
				set_state(S.PLAY)
			elif go and st > 0.2:
				if radio_i < radio.size():
					if radio_c < String(radio[radio_i][1]).length():
						radio_c = 999.0
					else:
						_next_radio()
				else:
					set_state(S.PLAY)
		S.DEAD:
			if stack:
				if (go or Input.is_action_just_pressed("restart") or pause) and st > 0.8:
					open_safehouse()
			elif (go or Input.is_action_just_pressed("restart")) and st > 0.25:
				restart_level()
		S.END:
			if (go or pause) and st > 1.2:
				if stack:
					open_safehouse()
				else:
					start_run()
		S.SAFE:
			var n := Stack.UPGRADES.size()
			if Input.is_action_just_pressed("move_up"):
				safe_sel = wrapi(safe_sel - 1, 0, n + 1)
				Sfx.play("swing", -6.0)
			if Input.is_action_just_pressed("move_down"):
				safe_sel = wrapi(safe_sel + 1, 0, n + 1)
				Sfx.play("swing", -6.0)
			var rows := safe_rows()
			var mp := get_viewport().get_mouse_position()
			var hover := -1
			if not using_pad:
				for i in rows.size():
					if rows[i].has_point(mp):
						hover = i
				if hover >= 0:
					safe_sel = hover
			var click := Input.is_action_just_pressed("fire") and hover >= 0
			if (Input.is_action_just_pressed("confirm") or click) and st > 0.2:
				if safe_sel == n:
					begin_stack()
				else:
					buy_upgrade(safe_sel)
			elif (Input.is_action_just_pressed("back") or pause) and st > 0.2:
				set_state(S.TITLE)
		S.PLAY:
			if pause:
				set_state(S.PAUSE)
				return
			if Input.is_action_just_pressed("restart") and not stack:
				restart_level()
		S.PAUSE:
			if (pause or Input.is_action_just_pressed("confirm")) and st > 0.1:
				set_state(S.PLAY)
			elif Input.is_action_just_pressed("restart") and not stack:
				restart_level()
			elif Input.is_action_just_pressed("back"):
				if stack and player.alive:
					_stack_over(false)   # walking out counts as going down
				load_level(0)
				set_state(S.TITLE)
				Sfx.music.stop()
	if Input.is_action_just_pressed("assist"):
		aim_assist = not aim_assist
		if player:
			pop(player.position + Vector2(0, -30), "AIM ASSIST " + ("ON" if aim_assist else "OFF"), Art.CYAN)
	if Input.is_action_just_pressed("music"):
		Sfx.toggle_music()
	if Input.is_action_just_pressed("perf"):
		show_perf = not show_perf
		set_fullscreen(not is_fullscreen())


func is_fullscreen() -> bool:
	var m := DisplayServer.window_get_mode()
	return m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


## Desktop builds start fullscreen; F11 toggles and the choice is remembered.
func set_fullscreen(on: bool, save := true) -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	if not on:
		var scr := DisplayServer.window_get_current_screen()
		var size := Vector2i(1344, 768)
		DisplayServer.window_set_size(size)
		DisplayServer.window_set_position(DisplayServer.screen_get_position(scr) + (DisplayServer.screen_get_size(scr) - size) / 2)
	if save:
		_save_best()


## Desktop builds can quit; a browser tab can't close itself.
func can_quit() -> bool:
	return not OS.has_feature("web")


func set_mode(m: int) -> void:
	mode = m
	best = bests.get(MODES[mode]["name"], {})
	_save_best()


func mode_val(key: String) -> float:
	var v := float(MODES[mode][key])
	if (key == "detect" or key == "hear") and has_mod("ghost"):
		v *= 0.6
	return v


## Mode cards on the title screen.
static func title_card(i: int) -> Rect2:
	return Rect2(W / 2.0 - 433 + i * 290, 244, 286, 70)


func start_run() -> void:
	if is_stack_mode():
		open_safehouse()
		return
	report = {}
	radio_heard = {}
	parries = 0
	best_combo = 0
	_reset_combo()
	score = 0
	deaths = 0
	run_t = 0.0
	Sfx.start_music()
	load_level(0)


func _next_radio() -> void:
	radio_i += 1
	radio_c = 0.0
	radio_wait = 0.0
	if radio_i < radio.size():
		Sfx.play("pick", -14.0)
	else:
		set_state(S.PLAY)


func restart_level() -> void:
	_reset_combo()
	load_level(lvl)
	set_state(S.PLAY)


# ---------------------------------------------------------------- level

func load_level(i: int) -> void:
	lvl = i
	stack = false
	var data: Dictionary = Levels.DATA[i]
	radio = [] if radio_heard.has(i) else data.get("radio", [])
	radio_heard[i] = true
	radio_i = 0
	radio_c = 0.0
	radio_wait = 0.0
	var p: Array = Art.BOSS_PALETTE if i == Levels.DATA.size() - 1 else Art.PALETTES[i % Art.PALETTES.size()]
	var th: String = data.get("theme", ["docks", "club", "tower", "penthouse"][mini(i / 3, 3)])
	_build(data["map"], th, p, 7919 * (i + 1))
	_place_items(player.position, 7919 * (lvl + 1), ROOM_ITEMS[lvl % ROOM_ITEMS.size()])
	set_state(S.INTRO)


## Builds a room from ASCII rows: walls, doors, props, lights, guards, the player.
func _build(rows: Array, theme_name: String, palette: Array, seed: int, start_at := Vector2.INF) -> void:
	if world:
		remove_child(world)
		world.queue_free()
	world = Node2D.new()
	add_child(world)
	move_child(world, 0)
	rng.seed = seed
	pal = palette
	theme = Themes.get_theme(theme_name)
	lasers = {}
	seals = []
	pedestals = []
	lamps = []
	flash_lights = []
	grid = []
	enemies = []
	bodies = []
	spawns = []
	items = []
	doors = {}
	locks = {}
	exit_pos = Vector2(-9999, -9999)
	slabs = []
	panels = []
	alarm = false
	alarm_t = 0.0
	siren_t = 0.0
	pops = []
	bullet = null
	cleared = false
	lvl_t = 0.0
	lvl_score0 = score
	spotted = false
	room_kill_pts = 0
	hitstop = 0.0
	slow = 0.0

	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, COLS, ROWS)
	astar.cell_size = Vector2(T, T)
	astar.offset = Vector2(T / 2.0, T / 2.0)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()

	ripples = []
	var backdrop := Backdrop.new()
	world.add_child(backdrop)
	backdrop.setup(theme)
	var cm := CanvasModulate.new()
	cm.color = Color(theme["ambient"]).lightened(0.16)
	world.add_child(cm)
	floor_layer = Node2D.new()
	floor_layer.transform = iso_t
	floor_layer.z_index = -10
	world.add_child(floor_layer)
	var art := LevelArt.new()
	floor_layer.add_child(art)
	decals = Decals.new()
	floor_layer.add_child(decals)
	bodies_node = Node2D.new()
	floor_layer.add_child(bodies_node)
	var ffx := FloorFX.new()
	ffx.game = self
	floor_layer.add_child(ffx)
	ffx.z_index = 3
	ffx.material = unshaded()
	vis = Node2D.new()
	vis.y_sort_enabled = true
	world.add_child(vis)
	ents = Node2D.new()          # simulation only; drawn through EntityViews
	ents.visible = false
	world.add_child(ents)
	fx = Node2D.new()
	fx.z_index = 15
	world.add_child(fx)
	overlay = Overlay.new()
	overlay.game = self
	world.add_child(overlay)
	overlay.material = unshaded()
	gore = Gore.new()
	gore.game = self
	world.add_child(gore)
	if theme["floor"] == "concrete":
		var rain := Rain.new()
		rain.material = unshaded()
		world.add_child(rain)

	var walls := StaticBody2D.new()
	walls.collision_layer = 1
	walls.collision_mask = 0
	world.add_child(walls)

	var start := Vector2(48, 48)
	var foes: Array = []
	var props_at := {}
	var lamp_cells: Array = []
	for r in ROWS:
		var row: String = rows[r] if r < rows.size() else ""
		var line: Array = []
		for c in COLS:
			var ch := row[c] if c < row.length() else "#"
			var pos := Vector2(c * T + T / 2.0, r * T + T / 2.0)
			line.append(1 if ch == "#" else (2 if ch == "D" or ch == "%" or ch == "K" else (3 if ch == "X" or ch == "O" else 0)))
			if ch == "#" or ch == "X" or ch == "O":
				astar.set_point_solid(Vector2i(c, r), true)
			if ch == "X" or ch == "O":
				props_at[Vector2i(c, r)] = ch
			elif ch == "L":
				lamp_cells.append(Vector2i(c, r))
			elif ch == "P":
				start = pos
			elif ch == "E":
				exit_pos = pos
			elif ch == "S":
				spawns.append(pos)
			elif ch == "A":
				panels.append(pos)
			elif ch == "=":
				lasers[Vector2i(c, r)] = true
				astar.set_point_solid(Vector2i(c, r), true)
			elif ch == "%" or ch == "K":
				locks[Vector2i(c, r)] = "steel" if ch == "%" else "key"
				astar.set_point_solid(Vector2i(c, r), true)
			elif "gdshbaB".contains(ch):
				foes.append([ch, pos])
		grid.append(line)
	if start_at != Vector2.INF:
		start = start_at

	# merge horizontal runs of wall tiles into single collision rectangles
	for r in ROWS:
		var c := 0
		while c < COLS:
			if grid[r][c] == 1:
				var c0 := c
				while c < COLS and grid[r][c] == 1:
					c += 1
				var cs := CollisionShape2D.new()
				var rect := RectangleShape2D.new()
				rect.size = Vector2((c - c0) * T, T)
				cs.shape = rect
				cs.position = Vector2((c0 + c) * T / 2.0, r * T + T / 2.0)
				walls.add_child(cs)
			else:
				c += 1

	art.setup(grid, theme)
	for r in ROWS:
		for c in COLS:
			if grid[r][c] == 2:
				_make_door(Vector2i(c, r), pal)
			elif grid[r][c] == 3:
				var cs3 := CollisionShape2D.new()
				var rect3 := RectangleShape2D.new()
				rect3.size = Vector2(T, T)
				cs3.shape = rect3
				cs3.position = Vector2(c * T + T / 2.0, r * T + T / 2.0)
				walls.add_child(cs3)
				var pt := WallTile.new()
				pt.game = self
				pt.c = c
				pt.r = r
				pt.th = theme
				pt.prop = theme[props_at[Vector2i(c, r)]]
				pt.h = 14.0 if props_at[Vector2i(c, r)] == "X" else 12.0
				pt.position = iso(Vector2(c * T + T / 2.0, r * T + T / 2.0))
				vis.add_child(pt)
	_place_lights(lamp_cells, start)
	wall_at = {}
	for r in ROWS:
		for c in COLS:
			if grid[r][c] != 1:
				continue
			var wt := WallTile.new()
			wt.game = self
			wt.c = c
			wt.r = r
			wt.th = theme
			wt.h = 7.0 if r == ROWS - 1 else 20.0
			wt.open_n = r > 0 and grid[r - 1][c] == 0
			wt.open_s = r < ROWS - 1 and grid[r + 1][c] == 0
			wt.open_w = c > 0 and grid[r][c - 1] == 0
			wt.open_e = c < COLS - 1 and grid[r][c + 1] == 0
			wt.lights = ((c * 7 + r * 13) % 5) == 0
			wt.position = iso(Vector2(c * T + T / 2.0, r * T + T / 2.0))
			vis.add_child(wt)
			wall_at[Vector2i(c, r)] = wt

	player = Player.new()
	player.game = self
	player.position = start
	ents.add_child(player)
	_fence_off()

	for f in foes:
		var e := Enemy.new()
		e.game = self
		e.kind = f[0]
		e.position = f[1]
		ents.add_child(e)
		enemies.append(e)
		if e.kind != "B":
			e.a = (e.position - start).angle() + rng.randf_range(-0.6, 0.6)
			e.home_a = e.a
			e.look_a = e.a
			if (e.kind == "g" or e.kind == "s") and rng.randf() < 0.45:
				var pp := _patrol_point(e.position)
				if pp != e.position:
					e.has_patrol = true
					e.patrol = pp


func _patrol_point(from: Vector2) -> Vector2:
	var c0 := cell_of(from)
	for i in 40:
		var c := c0 + Vector2i(rng.randi_range(-5, 5), rng.randi_range(-5, 5))
		if not astar.is_in_boundsv(c) or astar.is_point_solid(c):
			continue
		var p := Vector2(c.x * T + T / 2.0, c.y * T + T / 2.0)
		var n := path_len(from, p)
		if n >= 3 and n <= 7 and p.distance_to(player.position) > 160.0:
			return p
	return from


# ---------------------------------------------------------------- projection

func iso(p: Vector2) -> Vector2:
	return iso_t * p


func iso_dir(a: float) -> Vector2:
	return iso_t.basis_xform(Vector2.from_angle(a)).normalized()


## Screen point -> floor point. lift raises the target plane (e.g. gun height).
func screen_to_world(s: Vector2, lift := 0.0) -> Vector2:
	return iso_t.affine_inverse() * (s + Vector2(0, lift))


## Screen-space direction (e.g. stick or WASD) -> world direction, same length.
func screen_vec_to_world(v: Vector2) -> Vector2:
	if v == Vector2.ZERO:
		return v
	return iso_t.affine_inverse().basis_xform(v).normalized() * v.length()


func add_view(ent: Node2D) -> void:
	var v := EntityView.new()
	v.game = self
	v.ent = ent
	vis.add_child(v)
	v.position = iso(ent.position)


# ---------------------------------------------------------------- spatial queries

func is_wall(p: Vector2) -> bool:
	var c := int(floor(p.x / T))
	var r := int(floor(p.y / T))
	if c < 0 or r < 0 or c >= COLS or r >= ROWS:
		return true
	return grid[r][c] != 0


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(p.x / T), 0, COLS - 1), clampi(int(p.y / T), 0, ROWS - 1))


func los(a: Vector2, b: Vector2) -> bool:
	var n := int(ceil(a.distance_to(b) / 8.0))
	for i in range(1, n):
		if is_wall(a.lerp(b, float(i) / n)):
			return false
	return true


func los_wide(a: Vector2, b: Vector2, r: float) -> bool:
	var side := (b - a).normalized().orthogonal() * r
	return los(a, b) and los(a + side, b + side) and los(a - side, b - side)


func path_to(a: Vector2, b: Vector2) -> PackedVector2Array:
	var ca := cell_of(a)
	var cb := cell_of(b)
	if astar.is_point_solid(ca) or astar.is_point_solid(cb):
		return PackedVector2Array()
	return astar.get_point_path(ca, cb)


## Walking distance in tiles. Walls make sounds travel the long way round.
func path_len(a: Vector2, b: Vector2) -> int:
	var ca := cell_of(a)
	var cb := cell_of(b)
	if ca == cb:
		return 0
	if astar.is_point_solid(ca) or astar.is_point_solid(cb):
		return 999
	var ids := astar.get_id_path(ca, cb)
	return ids.size() - 1 if ids.size() > 0 else 999


func ray_end(p: Vector2, ang: float) -> Vector2:
	var step := Vector2.from_angle(ang) * 6.0
	var cur := p
	for i in 200:
		if is_wall(cur + step):
			break
		cur += step
	return cur


func random_near(p: Vector2, tiles: int) -> Vector2:
	var c0 := cell_of(p)
	for i in 25:
		var c := c0 + Vector2i(randi_range(-tiles, tiles), randi_range(-tiles, tiles))
		if astar.is_in_boundsv(c) and not astar.is_point_solid(c):
			return Vector2(c.x * T + T / 2.0, c.y * T + T / 2.0)
	return p


func free_near(p: Vector2, dmin: float, dmax: float) -> Vector2:
	for i in 30:
		var q := p + Vector2.from_angle(randf() * TAU) * randf_range(dmin, dmax)
		var ok := true
		for o in [Vector2(-10, -10), Vector2(10, -10), Vector2(-10, 10), Vector2(10, 10)]:
			if is_wall(q + o):
				ok = false
		if ok and los(p, q):
			return q
	return p


# ---------------------------------------------------------------- sound & alerts

## Everything that makes a sound goes through here. Enemies only react if the
## walking distance to the sound is inside its radius.
func noise(pos: Vector2, radius_tiles: float, gunshot: bool) -> void:
	ripples.append({"p": pos, "r": radius_tiles * T * 0.75, "t": 0.0, "c": Color("#ff2442") if gunshot else Color("#ffd23d")})
	for e in enemies:
		if is_instance_valid(e):
			e.hear(pos, radius_tiles, gunshot)


## An enemy that spots the player calls out to guards who can see it nearby.
func shout(from: Enemy) -> void:
	for o in enemies:
		if o == from or not is_instance_valid(o) or o.st == Enemy.St.CHASE:
			continue
		if o.position.distance_to(from.position) < 220.0 and los(o.position, from.position) and path_len(o.position, from.position) <= 7:
			o.awareness = maxf(o.awareness, 0.6)
			o.investigate(player.position)


# ---------------------------------------------------------------- combat

func _update_assist() -> void:
	assist_target = null
	if not aim_assist or not player.alive or not player.has:
		return
	var lim := deg_to_rad(15.0 if using_pad else 6.0)
	var best_diff := INF
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var to: Vector2 = e.position - player.position
		var dist := to.length()
		if dist > 600.0 or dist < 1.0:
			continue
		var diff := absf(angle_difference(player.aim, to.angle()))
		var allowed := lim + atan2(e.r, dist)
		if diff < allowed and diff < best_diff and los(player.position, e.position):
			best_diff = diff
			assist_target = e


func fire() -> void:
	if not player.has or not player.alive:
		return
	var dir := Vector2.from_angle(player.aim)
	if assist_target and is_instance_valid(assist_target):
		dir = (assist_target.position - player.position).normalized()
		player.aim = dir.angle()
	var start := player.position + dir * 14.0
	if is_wall(start):
		start = player.position
	bullet = Bullet.new()
	bullet.game = self
	bullet.position = start
	bullet.vel = dir * 1500.0
	ents.add_child(bullet)
	player.has = false
	shake = maxf(shake, 6.0)
	Sfx.play("shot")
	rumble(0.2, 0.5, 0.12)
	muzzle(start + dir * 6.0, dir.angle(), 1.2)
	eject_casing(player.position, dir.angle())
	noise(player.position, GUNSHOT_TILES, true)


# ---------------------------------------------------------------- doors

func _make_door(cell: Vector2i, p: Array) -> void:
	var horiz: bool = (cell.x > 0 and grid[cell.y][cell.x - 1] != 0) or (cell.x < COLS - 1 and grid[cell.y][cell.x + 1] != 0)
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(T, T)
	cs.shape = rect
	body.position = Vector2(cell.x * T + T / 2.0, cell.y * T + T / 2.0)
	body.add_child(cs)
	world.add_child(body)
	var wt := WallTile.new()
	wt.game = self
	wt.c = cell.x
	wt.r = cell.y
	wt.th = theme
	wt.door = true
	wt.horiz = horiz
	wt.h = 16.0
	wt.open_s = true
	wt.position = iso(body.position)
	vis.add_child(wt)
	var lock: String = locks.get(cell, "")
	wt.lock = lock
	doors[cell] = {"tile": wt, "body": body, "horiz": horiz, "lock": lock}


# ---------------------------------------------------------------- lighting

static func unshaded() -> CanvasItemMaterial:
	if UNSHADED == null:
		UNSHADED = CanvasItemMaterial.new()
		UNSHADED.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return UNSHADED


static func light_tex() -> GradientTexture2D:
	if LIGHT_TEX == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		LIGHT_TEX = GradientTexture2D.new()
		LIGHT_TEX.gradient = g
		LIGHT_TEX.fill = GradientTexture2D.FILL_RADIAL
		LIGHT_TEX.fill_from = Vector2(0.5, 0.5)
		LIGHT_TEX.fill_to = Vector2(1.0, 0.5)
		LIGHT_TEX.width = 256
		LIGHT_TEX.height = 256
	return LIGHT_TEX


func add_light(p: Vector2, col: Color, radius: float, energy: float, shadows := true) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = light_tex()
	l.texture_scale = radius / 128.0
	l.color = col
	l.energy = energy
	l.shadow_enabled = shadows
	l.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	l.shadow_filter_smooth = 3.0
	l.position = iso(p) - Vector2(0, 10)
	world.add_child(l)
	return l


## Authored lamps ('L' tiles) are the key lights; ceiling lights spread over
## the open floor fill the rest so no corner of a room goes black. Only every
## other lamp casts shadows: shadowed lights are the costliest thing on the GPU.
func _place_lights(cells: Array, start: Vector2) -> void:
	var lc: Array = theme["light"]
	var keys: Array = []
	for c in cells:
		keys.append(Vector2(c.x * T + T / 2.0, c.y * T + T / 2.0))
	var grid_spots: Array = []
	for gy in range(2, ROWS - 1, 5):
		for gx in range(3, COLS - 1, 6):
			var best := Vector2.INF
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var cx := gx + dx
					var cy := gy + dy
					if cx > 0 and cy > 0 and cx < COLS - 1 and cy < ROWS - 1 and grid[cy][cx] == 0:
						best = Vector2(cx * T + T / 2.0, cy * T + T / 2.0)
			if best != Vector2.INF:
				grid_spots.append(best)
	var i := 0
	if keys.is_empty():
		for p in grid_spots:
			var l := add_light(p, Color(lc[i % lc.size()]), rng.randf_range(185.0, 220.0), 1.1, i % 2 == 0)
			lamps.append([l, l.energy, rng.randf() < 0.15])
			i += 1
	else:
		for p in keys:
			var l := add_light(p, Color(lc[i % lc.size()]), rng.randf_range(190.0, 220.0), 1.15, true)
			lamps.append([l, l.energy, rng.randf() < 0.15])
			i += 1
		for p in grid_spots:
			var near := false
			for k in keys:
				if p.distance_to(k) < 150.0:
					near = true
			if not near:
				var l := add_light(p, Color(lc[i % lc.size()]).lerp(Color.WHITE, 0.2), 200.0, 0.7, false)
				lamps.append([l, l.energy, false])
				i += 1
	player_light = add_light(start, Color("#fff2e0"), 130.0, 0.42, false)


func _update_lights(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for lp in lamps:
		if lp[2]:
			var on := fmod(t * 3.1 + lp[1] * 10.0, 4.0) > 0.25 or randf() < 0.5
			lp[0].energy = lp[1] * (1.0 if on else 0.35)
	for fl in flash_lights:
		fl[1] += delta
		fl[0].energy = fl[3] * maxf(0.0, 1.0 - fl[1] / fl[2])
		if fl[1] >= fl[2]:
			fl[0].queue_free()
	flash_lights = flash_lights.filter(func(fl): return fl[1] < fl[2])
	if player_light and is_instance_valid(player_light) and player and is_instance_valid(player):
		player_light.position = iso(player.position) - Vector2(0, 14)


## A brief burst of light: muzzle flashes, impacts, explosions.
func flash_light(p: Vector2, col: Color, radius: float, energy: float, life: float) -> void:
	if not world:
		return
	# a chain of kills can fire dozens of these at once; every live light is
	# shaded on every pixel it covers, so keep only the newest few
	if flash_lights.size() >= 4:
		var old: Array = flash_lights.pop_front()
		old[0].queue_free()
	var l := add_light(p, col, radius, energy, false)
	flash_lights.append([l, 0.0, life, energy])


func is_door(p: Vector2) -> bool:
	return p.x >= 0.0 and p.y >= 0.0 and doors.has(cell_of(p))


## A closed door just ahead of p in direction ang, or (-1, -1).
func door_ahead(p: Vector2, ang: float, reach := 40.0) -> Vector2i:
	var d := 8.0
	while d <= reach:
		var c := cell_of(p + Vector2.from_angle(ang) * d)
		if doors.has(c):
			return c
		d += 6.0
	return Vector2i(-1, -1)


## Kicks a door (and the rest of a double door) off its hinges.
func kick_door(cell: Vector2i, u: Vector2, heavy := false) -> void:
	if not doors.has(cell) or not _lock_allows(cell, heavy):
		return
	dust(Vector2(cell.x * T + T / 2.0, cell.y * T + T / 2.0), u, 12)
	var group := [cell]
	var i := 0
	while i < group.size():
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = group[i] + o
			if doors.has(n) and not group.has(n):
				group.append(n)
		i += 1
	var center := Vector2.ZERO
	for c in group:
		center += _open_door(c, u, true)
	center /= group.size()
	Sfx.play("kick")
	shake = maxf(shake, 10.0)
	hitstop = maxf(hitstop, 0.05)
	rumble(0.6, 0.4, 0.15)
	burst(center, Color("#ffd9a0"), 14, 260.0, 0.3, 2.0)
	noise(center, 3.0, false)


## Guards open doors by hand: quiet, and the door swings aside.
func guard_open_door(cell: Vector2i, u: Vector2) -> void:
	if doors.has(cell) and doors[cell].get("lock", "") == "":
		_open_door(cell, u, false)
		Sfx.play("door", -8.0)


func _open_door(cell: Vector2i, u: Vector2, kicked: bool) -> Vector2:
	var d: Dictionary = doors[cell]
	doors.erase(cell)
	grid[cell.y][cell.x] = 0
	d["tile"].queue_free()
	d["body"].queue_free()
	var center := Vector2(cell.x * T + T / 2.0, cell.y * T + T / 2.0)
	var rot := 0.0 if d["horiz"] else PI / 2.0
	if kicked:
		# fly through along the passage, not along the wall
		var push := Vector2(0, signf(u.y) if absf(u.y) > 0.01 else 1.0) if d["horiz"] else Vector2(signf(u.x) if absf(u.x) > 0.01 else 1.0, 0)
		slabs.append({"p": center + push * 6.0, "rot": rot, "v": push * 560.0 + u * 80.0, "spin": randf_range(-2.5, 2.5), "kicked": true, "hit": {}})
	else:
		var along := Vector2(T * 0.5 - 3.0, 0) if d["horiz"] else Vector2(0, T * 0.5 - 3.0)
		var away := Vector2(0, signf(u.y) * T * 0.5) if d["horiz"] else Vector2(signf(u.x) * T * 0.5, 0)
		slabs.append({"p": center + along * (1.0 if randf() < 0.5 else -1.0) + away, "rot": rot + PI / 2.0, "v": Vector2.ZERO, "spin": 0.0, "kicked": false, "hit": {}})
	return center


func _update_slabs(dt: float) -> void:
	for s in slabs:
		var v: Vector2 = s["v"]
		if v.length() < 15.0:
			continue
		var np: Vector2 = s["p"] + v * dt
		if is_wall(np):
			s["v"] = -v * 0.15
		else:
			s["p"] = np
			s["rot"] += s["spin"] * dt * v.length() / 560.0
		s["v"] = s["v"] * maxf(0.0, 1.0 - 4.5 * dt)
		if s["kicked"] and v.length() > 120.0:
			for e in enemies:
				if is_instance_valid(e) and not s["hit"].has(e) and e.position.distance_to(s["p"]) < e.r + 16.0:
					s["hit"][e] = true
					_doored(e, v.normalized())


# ---------------------------------------------------------------- alarm

## The wall a panel is mounted on (the closest wall tile next to it).
func panel_wall(p: Vector2) -> Vector2:
	for o in [Vector2(0, -T), Vector2(-T, 0), Vector2(T, 0), Vector2(0, T)]:
		if is_wall(p + o):
			return p + o * 0.5
	return p + Vector2(0, -T * 0.5)


## Every guard in the room learns where you are, and keeps learning.
func raise_alarm(by: Enemy) -> void:
	if alarm:
		return
	alarm = true
	alarm_t = 0.0
	siren_t = 0.0
	spotted = true
	flash = maxf(flash, 0.6)
	shake = maxf(shake, 8.0)
	pop(by.position + Vector2(0, -44), "ALARM!", Color("#ff2442"))
	toast("ALARM RAISED · EVERY GUARD IS HUNTING YOU")
	for e in enemies:
		if is_instance_valid(e):
			e.last_seen = player.position
			e.stun = 0.0 if e.stun < 0.5 else e.stun
			if e.st != Enemy.St.CHASE:
				e.enter_chase(false)


func _update_alarm(delta: float) -> void:
	if not alarm:
		return
	alarm_t += delta
	siren_t -= delta
	if siren_t <= 0.0 and alarm_t < 6.0:
		Sfx.play("siren", -4.0)
		siren_t = 0.75
	# the whole building tracks you while it rings
	if fmod(alarm_t, 1.0) < delta and player.alive:
		for e in enemies:
			if is_instance_valid(e) and e.kind != "B":
				e.last_seen = player.position
				if e.st != Enemy.St.CHASE and e.stun <= 0.0:
					e.enter_chase(false)


func brute_slam(e: Enemy) -> void:
	e.stun = 2.4
	e.knock = -e.charge_dir * 140.0
	Sfx.play("kick")
	Sfx.play("thud")
	shake = maxf(shake, 14.0)
	rumble(0.7, 0.5, 0.25)
	burst(e.position + e.charge_dir * e.r, Color("#ffd9a0"), 18, 280.0, 0.35, 2.5)
	pop(e.position + Vector2(0, -52), "WALL SLAM", Color("#ff8a00"))
	noise(e.position, 4.0, false)


## A charging brute runs straight through another guard.
func trample(brute: Enemy, o: Enemy) -> void:
	register_kill(o.position, 150, "TRAMPLED")
	kill(o, brute.charge_dir.angle(), false, "shred" if o.kind != "d" else "bisect")


func _doored(e: Enemy, u: Vector2) -> void:
	e.stun = 0.6 if e.kind == "B" else 2.2
	e.knock = u * (120.0 if e.kind == "B" else 380.0)
	e.aim_t = 0.0
	on_knockdown(e)
	pop(e.position + Vector2(0, -40), "DOOR'D", Color("#ffd9a0"))


# ---------------------------------------------------------------- throwables

const ROOM_ITEMS := [["bottle"], ["bottle", "knife"], ["bottle", "bottle"], ["knife", "bottle"], ["bottle", "knife"], ["bottle", "bottle", "knife"], ["knife", "bottle", "bottle"], ["bottle", "knife"]]


## A couple of bottles and knives per room, on open floor away from the start.
func _place_items(start: Vector2, seed: int, kinds: Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	for k in kinds:
		for tries in 60:
			var c := r.randi_range(1, COLS - 2)
			var rr := r.randi_range(1, ROWS - 2)
			var p := Vector2(c * T + T / 2.0, rr * T + T / 2.0)
			if grid[rr][c] == 0 and p.distance_to(start) > 120.0 and p.distance_to(exit_pos) > 40.0:
				spawn_item(k, p)
				break


func spawn_item(kind: String, p: Vector2) -> Throwable:
	var it := Throwable.new()
	it.game = self
	it.kind = kind
	it.position = p
	it.rest_rot = randf() * TAU
	ents.add_child(it)
	items.append(it)
	return it


func throw_item() -> void:
	if player.item == "" or not player.alive:
		return
	var dir := Vector2.from_angle(player.aim)
	if assist_target and is_instance_valid(assist_target):
		dir = (assist_target.position - player.position).normalized()
	var it := Throwable.new()
	it.game = self
	it.kind = player.item
	ents.add_child(it)
	items.append(it)
	it.launch(player.position + dir * 12.0, dir)
	player.item = ""
	player.melee_t = -1.0
	player.throw_t = 0.0
	Sfx.play("swing")
	rumble(0.15, 0.3, 0.08)


func pickup() -> void:
	if bullet:
		bullet.queue_free()
	bullet = null
	player.has = true
	Sfx.play("pick")
	rumble(0.35, 0.0, 0.06)
	pop(player.position + Vector2(0, -24), "RELOADED", Art.BULLET)
	burst(player.position, Art.BULLET, 10, 150.0, 0.3, 2.0)


## A melee blow landing on e. Decides between kill, execution, silent
## takedown, and a blocked strike.
func melee_strike(e: Enemy, dir: float, swing := "slash") -> void:
	var u := Vector2.from_angle(dir)
	var heavy := swing == "heavy"
	var breaker := heavy or swing == "spin"
	var from_front := Vector2.from_angle(e.a).dot(-u) > 0.3
	if e.kind == "B":
		if e.stun > 0.0:
			_boss_damage(e, u)
			pop(e.position + Vector2(0, -10), "EXECUTE", Art.PINK)
		elif heavy:
			e.guard_break(u)
			e.stun = 1.0
			_impact(e, u, true)
			pop(e.position + Vector2(0, -60), "STAGGERED", Color("#ffd23d"))
		else:
			_blocked(e, dir)
			e.take_blow(u, 0.3)
		return
	if e.kind == "h" and e.stun <= 0.0 and from_front:
		if breaker:
			e.guard_break(u)
			_impact(e, u, heavy)
			Sfx.play("clank")
			burst(e.position + u * -8.0, Color("#ffe2a8"), 16, 260.0, 0.3, 2.0)
			pop(e.position + Vector2(0, -40), "GUARD BREAK", Color("#ffd23d"))
			noise(e.position, 3.0, false)
		else:
			_blocked(e, dir)
			e.take_blow(u, 0.7)
			e.struck_shield()
		return
	if e.kind == "b" and e.stun <= 0.0 and e.hp > 1 and not heavy:
		Sfx.play("slash")
		e.brute_hurt(Vector2.from_angle(dir))
		e.take_blow(u, 0.2)
		_impact(e, u, false)
		player.recoil(dir)
		return
	var pts := 150
	var label := "SLASH"
	var quiet := false
	if e.stun > 0.0:
		pts = 200
		label = "EXECUTE"
	elif e.st != Enemy.St.CHASE:
		pts = 250
		label = "SILENT"
		quiet = true
	# contextual finishers: the room is a weapon
	var wall := _wall_behind(e.position, u, e.r)
	var style := "bisect" if randf() < 0.5 else "behead"
	if wall.x >= 0 and label != "EXECUTE":
		style = "wallsmash"
		label = "WALL SMASH"
		pts += 150
		quiet = false
	elif heavy:
		style = "shred" if e.kind != "b" else "stomp"
		label = "CRUSHED" if e.kind == "b" else "HEAVY"
		pts += 100
	elif label == "EXECUTE":
		style = "stomp"
	elif label == "SILENT":
		style = "behead"
	elif swing == "spin":
		style = "behead"
		label = "SPIN"
		pts += 50
	elif swing == "back":
		style = "bisect"
	if tier() >= 3 and style != "wallsmash":
		style = "shred"
	Sfx.play("slash")
	register_kill(e.position, pts, label)
	kill(e, dir, quiet, style)
	if style == "wallsmash":
		_wall_smash(wall, e.position, u)


## A wall cell just behind p along u, close enough to put someone into it.
func _wall_behind(p: Vector2, u: Vector2, er: float) -> Vector2i:
	for d in [er + 6.0, er + 14.0, er + 22.0]:
		var q: Vector2 = p + u * d
		var cell := cell_of(q)
		if grid[cell.y][cell.x] == 1:
			return cell
		if grid[cell.y][cell.x] != 0:
			return Vector2i(-1, -1)
	return Vector2i(-1, -1)


func _wall_smash(cell: Vector2i, p: Vector2, u: Vector2) -> void:
	var wt: WallTile = wall_at.get(cell)
	if wt:
		wt.stains.append([randf_range(0.25, 0.75), randf_range(5.0, 8.0)])
		wt.queue_redraw()
	var at := p + u * 10.0
	decals.splat(at, u.angle() + PI, 22)
	gore.spray(at, u.angle() + PI, 30, 260.0, 18.0, 1.2)
	burst(at, Color("#d8c7a8"), 10, 180.0, 0.4, 2.0)
	Sfx.play("crunch")
	Sfx.play("thud", -2.0)
	shake = maxf(shake, 18.0)
	hitstop = 0.14
	zoom_kick = 0.1
	rumble(0.8, 1.0, 0.25)


## Weight on a blow that lands without a kill.
func _impact(e: Enemy, u: Vector2, heavy: bool) -> void:
	hitstop = maxf(hitstop, 0.09 if heavy else 0.05)
	shake = maxf(shake, 12.0 if heavy else 6.0)
	rumble(0.5, 0.9 if heavy else 0.4, 0.15)
	burst(e.position - u * 6.0, Color("#ffe2a8"), 8, 200.0, 0.25, 1.8)
	flash_light(e.position, Color("#ffd9a0"), 90.0, 1.2, 0.12)


## Muzzle flash: a hot star at the barrel and a burst of light into the room.
func muzzle(p: Vector2, ang: float, size: float) -> void:
	muzzles.append({"p": p, "a": ang, "t": 0.06, "s": size})
	flash_light(p, Color("#ffcf8a"), 170.0 * size, 2.4, 0.07)
	burst(p, Color("#ffd98a"), int(5 * size), 260.0, 0.12, 1.6)


## A spent brass casing kicked out to the right of the gun.
func eject_casing(p: Vector2, ang: float) -> void:
	var side := Vector2.from_angle(ang + PI / 2.0)
	gore.fling(p + side * 6.0, side * randf_range(90.0, 140.0) - Vector2.from_angle(ang) * 30.0, 18.0, randf_range(150.0, 220.0), "casing", "")


## Sparks and a little light where a round meets something hard.
func impact_sparks(p: Vector2, normal: Vector2, size := 1.0) -> void:
	burst(p, Color("#ffd98a"), int(10 * size), 280.0, 0.22, 1.6)
	burst(p, Color("#8a8580"), int(6 * size), 90.0, 0.45, 2.6)
	flash_light(p + normal * 6.0, Color("#ffcf8a"), 90.0 * size, 1.4, 0.06)


## Dust kicked up off the floor, tinted by the room.
func dust(p: Vector2, dir: Vector2, n := 6) -> void:
	var col := Color(theme.get("f1", "#6a645c")).lightened(0.35)
	var b := burst(p, Color(col, 0.45), n, 60.0, 0.6, 4.0, 2.0)
	if b:
		b.direction = iso_dir(dir.angle()) if dir != Vector2.ZERO else Vector2.UP
		b.spread = 70.0
		b.scale_amount_min = 2.5
		b.gravity = Vector2(0, -12)


## The charged heavy lets go.
func on_heavy(p: Player) -> void:
	shake = maxf(shake, 5.0)
	rumble(0.3, 0.6, 0.12)
	burst(p.position, Color("#d8c7a8"), 8, 140.0, 0.3, 2.0)


## Parry: a live swing meets an enemy round and sends it back at the shooter.
func deflect(eb: EnemyBullet, p: Player) -> void:
	var target: Vector2 = eb.position - eb.vel
	if eb.shooter and is_instance_valid(eb.shooter):
		target = eb.shooter.position
	else:
		var best := 1e9
		for e in enemies:
			if is_instance_valid(e) and p.position.distance_to(e.position) < best:
				best = p.position.distance_to(e.position)
				target = e.position
	eb.friendly = true
	eb.vel = (target - eb.position).normalized() * 900.0
	parries += 1
	Sfx.play("clank", 3.0)
	Sfx.play("ricochet")
	hitstop = maxf(hitstop, 0.1)
	slow = maxf(slow, 0.35)
	flash = maxf(flash, 0.25)
	shake = maxf(shake, 8.0)
	rumble(0.6, 0.8, 0.15)
	burst(eb.position, Color("#ffe2a8"), 14, 260.0, 0.3, 2.0)
	flash_light(eb.position, Color("#ffd9a0"), 110.0, 1.6, 0.12)
	pop(eb.position + Vector2(0, -24), "PARRY", Color("#ffe2a8"))


## A batted-back round finds a guard.
func deflect_hit(e: Enemy, dir: float) -> void:
	if e.kind == "B":
		_boss_damage(e, Vector2.from_angle(dir))
		return
	register_kill(e.position, 400, "RETURN TO SENDER")
	kill(e, dir, false, "blowback")


func blocked(e: Enemy, dir: float) -> void:
	_blocked(e, dir)


func _blocked(e: Enemy, dir: float) -> void:
	Sfx.play("clank")
	rumble(0.5, 0.2, 0.1)
	shake = maxf(shake, 6.0)
	burst(e.position, Color("#bfe3ff"), 12, 220.0, 0.3, 2.0)
	pop(e.position + Vector2(0, -16), "BLOCKED", Color("#9fd2ff"))
	player.recoil(dir)
	noise(e.position, 3.0, false)


# ---------------------------------------------------------------- combo

## Number of tiers currently unlocked (0..TIERS.size()).
func tier() -> int:
	var n := 0
	for t in TIERS:
		if combo >= int(t["at"]):
			n += 1
	return n


const MOD_PERKS := {"RICOCHET": "hollow", "MAGNET": "lode", "OVERDRIVE": "adrenal", "DOUBLE": "palms"}

func perk(tier_name: String) -> bool:
	if stack and MOD_PERKS.has(tier_name) and has_mod(MOD_PERKS[tier_name]):
		return true
	for t in TIERS:
		if t["name"] == tier_name:
			return combo >= int(t["at"])
	return false


## Every kill goes through here: grows the chain, multiplies the points,
## and fires the effects of the tier you're on.
## 0..1 strength of the kill-cam: eases in fast, holds, eases out.
func killcam() -> float:
	if focus_t <= 0.0 or focus_len <= 0.0:
		return 0.0
	var u := 1.0 - focus_t / focus_len
	return smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.6, 1.0, u))


## Presentation for a kill that lands hard: camera leans in, speed lines,
## and (for finishers) a two-frame impact flash.
func kill_beat(pos: Vector2, strength: float, hard: bool) -> void:
	if strength > 0.0:
		focus_p = pos
		focus_len = 0.45 + 0.35 * strength
		focus_t = focus_len
	lines_p = pos
	lines_t = 0.28
	if hard:
		impact = 0.034


func register_kill(pos: Vector2, base: int, label: String) -> void:
	var before := tier()
	combo_prev = combo
	combo += 1
	combo_punch = 1.0
	combo_t = maxf(COMBO_WINDOW - 0.08 * combo, 2.0) * (1.6 if has_mod("fuse") else 1.0)
	best_combo = maxi(best_combo, combo)
	var pts := int(round(base * combo * mode_val("mult")))
	score += pts
	combo_pts += pts
	room_kill_pts += pts
	var tr := tier()
	var col := Color.WHITE if tr == 0 else Color(TIERS[tr - 1]["col"])
	var txt := "%s +%d" % [label, pts] if combo < 2 else "%s +%d  x%d" % [label, pts, combo]
	pops.append({"p": pos, "text": txt, "c": col, "t": 0.0, "size": 15 + mini(tr, 6) * 2})
	if tr > before:
		var t: Dictionary = TIERS[tr - 1]
		announce = "%s · %s" % [t["name"], t["perk"]]
		announce_t = 1.1
		announce_col = Color(t["col"])
		Sfx.play("tier")
		rumble(0.4, 0.4, 0.2)
	if perk("TRIPLE"):
		slow = maxf(slow, 0.18 + 0.04 * tr)
		flash = maxf(flash, 0.25)
	if perk("GODLIKE") or (has_mod("tesla") and combo % 3 == 0):
		_emp(pos)


func _emp(pos: Vector2) -> void:
	ripples.append({"p": pos, "r": 130.0, "t": 0.0, "c": Color.WHITE})
	burst(pos, Color.WHITE, 24, 380.0, 0.4, 2.5)
	Sfx.play("emp")
	for e in enemies:
		if not is_instance_valid(e) or e.stun > 0.0:
			continue
		if e.position.distance_to(pos) < 130.0:
			e.stun = 0.7 if e.kind == "B" else 1.6
			e.knock = (e.position - pos).normalized() * 300.0
			e.aim_t = 0.0


func _end_combo() -> void:
	if combo >= 2:
		pops.append({"p": player.position, "text": "CHAIN x%d · %d" % [combo, combo_pts], "c": Color("#ffd23d"), "t": 0.0, "size": 18})
	_reset_combo()


func _reset_combo() -> void:
	combo = 0
	combo_t = 0.0
	combo_pts = 0


func kill(e: Enemy, dir: float, quiet := false, style := "blowback") -> void:
	enemies.erase(e)
	var b := Body.new()
	b.game = self
	b.position = e.position
	b.a = dir
	b.kind = "p" if e.echo else e.kind
	b.vel = Vector2.from_angle(dir) * 340.0
	b.spin = randf_range(4.0, 9.0) * (1.0 if randf() < 0.5 else -1.0)
	bodies_node.add_child(b)
	bodies.append(b)
	_finisher(e, b, dir, style)
	b.begin_fall(style)
	var finisher := style in ["behead", "bisect", "stomp", "shred", "wallsmash"]
	var tr := tier()
	var cam_k := clampf((combo - 1) / 4.0, 0.0, 1.0)
	if finisher:
		cam_k = maxf(cam_k, 0.4)
	kill_beat(e.position, cam_k if (finisher or tr >= 2) else 0.0, finisher or tr >= 3)
	if e.kind == "g":
		spawn_item("bat", free_near(e.position, 6.0, 26.0))
	if e.kind == "a" and e.st == Enemy.St.CHASE and not alarm and not panels.is_empty():
		var bonus := int(round(150 * mode_val("mult")))
		score += bonus
		pop(e.position + Vector2(0, -58), "ALARM STOPPED +%d" % bonus, Color("#d8ff3a"))
	decals.splat(e.position, dir, 30 if e.kind == "B" else 14)
	burst(e.position, Art.BLOOD, 16, 260.0, 0.5, 3.0)
	Sfx.play("kill")
	rumble(0.3, 0.6, 0.15)
	shake = maxf(shake, 9.0)
	hitstop = maxf(hitstop, 0.045)
	var where := e.position
	if stack:
		_stack_kill(e, finisher)
	e.queue_free()
	noise(where, 1.0 if quiet else BODY_TILES, false)
	if enemies.is_empty():
		slow = 0.6


## Gore for each way of dying. Melee finishers also punch the camera in.
func _finisher(e: Enemy, b: Body, dir: float, style: String) -> void:
	var u := Vector2.from_angle(dir)
	var side := Vector2(-u.y, u.x)
	var p := e.position
	var hound := e.kind == "d"
	match style:
		"behead":
			b.vel = u * 110.0
			if hound:
				gore.spray(p, dir, 20, 260.0)
			else:
				b.style = "headless"
				gore.fling(p + u * 4.0, u * randf_range(150.0, 230.0) + side * randf_range(-60.0, 60.0), 30.0, 280.0, "head", e.kind)
				gore.fountain(b, p, dir, 0.8, 12.0)
				gore.spray(p, dir, 16, 240.0, 28.0)
			hitstop = 0.09
			zoom_kick = 0.07
			Sfx.play("gore")
		"bisect":
			b.vel = u * 50.0
			if not hound:
				b.style = "legs"
				gore.fling(p, u * randf_range(260.0, 340.0), 18.0, 220.0, "torso", e.kind)
				gore.fountain(b, p, dir + PI, 0.5, 8.0)
			gore.spray(p, dir, 26, 330.0, 14.0, 1.0)
			hitstop = 0.08
			zoom_kick = 0.06
			Sfx.play("gore")
		"stomp":
			b.vel = u * 30.0
			b.spin = 0.0
			if not hound:
				b.style = "pulp"
			var hp := p + u * 12.0
			gore.spray(hp, 0.0, 34, 300.0, 4.0, PI)
			for i in 4:
				gore.fling(hp, Vector2.from_angle(randf() * TAU) * randf_range(90.0, 220.0), 4.0, randf_range(150.0, 260.0), "chunk", e.kind)
			decals.splat(hp, dir, 20)
			hitstop = 0.13
			zoom_kick = 0.09
			shake = maxf(shake, 16.0)
			Sfx.play("crunch")
		"wallsmash":
			b.vel = u * 260.0
			gore.spray(p, dir + PI, 18, 220.0, 20.0, 0.8)
		"shred":
			b.vel = u * 80.0
			if not hound:
				b.style = "legs"
				gore.fling(p, u * 260.0 + side * 80.0, 30.0, 320.0, "head", e.kind)
				gore.fling(p, u * 200.0 - side * 40.0, 18.0, 240.0, "torso", e.kind)
				for k in [-1.0, 1.0]:
					gore.fling(p, (u * 120.0 + side * k * 200.0), 20.0, 260.0, "arm", e.kind)
			for i in 5:
				gore.fling(p, Vector2.from_angle(dir + randf_range(-1.6, 1.6)) * randf_range(120.0, 300.0), 14.0, randf_range(160.0, 300.0), "chunk", e.kind)
			gore.spray(p, dir, 44, 380.0, 16.0, PI)
			decals.splat(p, dir, 24)
			hitstop = 0.11
			zoom_kick = 0.1
			flash = maxf(flash, 0.35)
			Sfx.play("gore")
			Sfx.play("crunch", -4.0)
		_:
			gore.spray(p, dir, 14, 380.0, 18.0, 0.4)


func boss_hit(e: Enemy, u: Vector2, b: Bullet) -> void:
	_boss_damage(e, u)
	var fp := free_near(e.position, 70.0, 140.0)
	b.ground(fp, Vector2.ZERO)
	burst(fp, Art.BULLET, 8, 120.0, 0.3, 2.0)


func _boss_damage(e: Enemy, u: Vector2) -> void:
	e.hp -= 1
	e.hurt = 0.25
	Sfx.play("boss")
	rumble(0.6, 1.0, 0.3)
	shake = 14.0
	hitstop = 0.08
	burst(e.position, Art.BLOOD, 22, 300.0, 0.5, 3.0)
	decals.splat(e.position, u.angle(), 10)
	if e.hp <= 0:
		register_kill(e.position, 1500, "BOSS DOWN")
		kill(e, u.angle())
	else:
		pop(e.position + Vector2(0, -36), "%d LEFT" % e.hp, Color("#ffd23d"))
		var pts := spawns.duplicate()
		pts.shuffle()
		for i in mini(2, pts.size()):
			if enemies.size() >= 8:
				break
			var g := Enemy.new()
			g.game = self
			g.kind = "g"
			g.position = pts[i]
			ents.add_child(g)
			g.last_seen = player.position
			g.enter_chase(false)
			g.react = 0.5
			enemies.append(g)
			burst(pts[i], Color("#ff6a3d"), 12, 160.0, 0.4, 3.0)


func on_knockdown(e: Enemy) -> void:
	Sfx.play("thud")
	rumble(0.45, 0.3, 0.1)
	shake = maxf(shake, 8.0)
	burst(e.position, Color.WHITE, 10, 200.0, 0.3, 2.0)
	pop(e.position + Vector2(0, -22), "DOWN", Art.CYAN)
	noise(e.position, BODY_TILES, false)


func player_die() -> void:
	if not player.alive:
		return
	if stack and (player.inv > 0.0 or _soak_hit()):
		return
	_reset_combo()
	player.alive = false
	var pc := Body.new()
	pc.game = self
	pc.position = player.position
	pc.a = player.aim + PI
	pc.kind = "p"
	pc.vel = Vector2.ZERO
	bodies_node.add_child(pc)
	deaths += 1
	score = lvl_score0
	decals.splat(player.position, randf() * TAU, 20)
	burst(player.position, Art.BLOOD, 30, 320.0, 0.7, 3.0)
	Sfx.play("die")
	rumble(0.8, 1.0, 0.45)
	shake = 16.0
	flash = 1.0
	if stack:
		_stack_over(false)
	set_state(S.DEAD)


func _check_clear() -> void:
	if cleared or not enemies.is_empty():
		return
	cleared = true
	Sfx.play("clear")
	if stack:
		var room := cur_room()
		room["cleared"] = true
		_unseal()
		if room["type"] == "key":
			_place_pedestals(room)
		pop(player.position + Vector2(0, -30), ("LIFT OPEN" if exit_pos.x >= 0.0 else "WAYS OPEN") if player.has else "GET YOUR BULLET", Art.CYAN)
		return
	pop(player.position + Vector2(0, -30), "EXIT OPEN" if player.has else "GET YOUR BULLET", Art.CYAN)


func _check_exit() -> void:
	if stack:
		_stack_exit()
		return
	if not cleared or not player.has or player.position.distance_to(exit_pos) > 26.0:
		return
	_room_report()
	Sfx.play("exit")
	if lvl == Levels.DATA.size() - 1:
		var grade := "C"
		if run_t < 450.0 and deaths <= 5:
			grade = "S"
		elif run_t < 600.0 and deaths <= 12:
			grade = "A"
		elif run_t < 840.0:
			grade = "B"
		var prev := best.duplicate()
		var is_best := best.is_empty() or score > int(best.get("score", 0))
		if is_best:
			best = {"score": score, "time": run_t, "deaths": deaths, "chain": best_combo}
			bests[MODES[mode]["name"]] = best
			_save_best()
		end_info = {"score": score, "time": run_t, "deaths": deaths, "grade": grade, "is_best": is_best, "prev": prev}
		set_state(S.END)
	else:
		load_level(lvl + 1)


# ---------------------------------------------------------------- effects

func burst(pos: Vector2, color: Color, amount: int, speed: float, life: float, size: float, height := 16.0) -> CPUParticles2D:
	if not fx:
		return null
	var p := CPUParticles2D.new()
	p.position = iso(pos) - Vector2(0, height)
	p.material = unshaded()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = life
	p.direction = Vector2.RIGHT
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.damping_min = speed * 1.2
	p.damping_max = speed * 2.4
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color, 0.0))
	p.color_ramp = grad
	fx.add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)
	return p


func pop(pos: Vector2, text: String, color := Color.WHITE) -> void:
	pops.append({"p": pos, "text": text, "c": color, "t": 0.0})


# ---------------------------------------------------------------- persistence

## Scores what you did in the room you're leaving; speed pays the most.
func _room_report() -> void:
	var par: float = Levels.DATA[lvl]["par"]
	var m := mode_val("mult")
	var lines: Array = []
	lines.append(["KILLS", room_kill_pts])
	var tb := maxi(0, int(round((par - lvl_t) * TIME_BONUS_PER_S * m)))
	lines.append(["TIME %s / PAR %ds" % [_secs(lvl_t), int(par)], tb])
	var bonus := tb
	if lvl_t < par * BLITZ_FRACTION:
		var bb := int(round(BLITZ_BONUS * m))
		lines.append(["BLITZ", bb])
		bonus += bb
	if not spotted and lvl < Levels.DATA.size() - 1:
		lines.append(["UNSEEN", UNSEEN_BONUS])
		bonus += UNSEEN_BONUS
	if combo >= 2:
		lines.append(["CHAIN CARRIES x%d" % combo, -1])
		combo_t = maxf(combo_t, 2.5)
	score += bonus
	report = {"name": String(Levels.DATA[lvl]["name"]).to_upper(), "lines": lines, "total": room_kill_pts + bonus}


static func _secs(t: float) -> String:
	return "%.1fs" % t


func _load_best() -> void:
	var cf := ConfigFile.new()
	if cf.load("user://best.cfg") == OK:
		bests = cf.get_value("run", "bests", {})
		var old: Dictionary = cf.get_value("run", "best", {})
		if bests.is_empty() and not old.is_empty():
			bests["ASSAULT"] = old
		mode = clampi(int(cf.get_value("run", "mode", 0)), 0, MODES.size() - 1)
		var m: Dictionary = cf.get_value("stack", "meta", {})
		for k in m:
			meta[k] = m[k]
		if not bool(cf.get_value("display", "fullscreen", true)):
			set_fullscreen.call_deferred(false, false)
	best = bests.get(MODES[mode]["name"], {})


func _save_best() -> void:
	var cf := ConfigFile.new()
	cf.set_value("run", "bests", bests)
	cf.set_value("run", "mode", mode)
	cf.set_value("stack", "meta", meta)
	if not OS.has_feature("web") and DisplayServer.get_name() != "headless":
		cf.set_value("display", "fullscreen", is_fullscreen())
	cf.save("user://best.cfg")


# ---------------------------------------------------------------- the stack (roguelite)

const BRASS := {"g": 3, "d": 2, "s": 4, "h": 5, "b": 8, "a": 3, "B": 60}

func is_stack_mode() -> bool:
	return bool(MODES[mode].get("stack", false))


func has_mod(id: String) -> bool:
	return stack and not run.is_empty() and id in run["mods"]


func has_relic(id: String) -> bool:
	return meta["relics"].has(id)


func up_level(id: String) -> int:
	return int(meta["ups"].get(id, 0))


func cur_room() -> Dictionary:
	if run.is_empty() or run["map"].is_empty():
		return {}
	return run["map"]["rooms"].get(run["cur"], {})


func open_safehouse() -> void:
	safe_sel = Stack.UPGRADES.size()
	set_state(S.SAFE)


func safe_rows() -> Array:
	var out: Array = []
	for i in Stack.UPGRADES.size():
		out.append(Rect2(W / 2.0 - 300, 146 + i * 46, 600, 40))
	out.append(Rect2(W / 2.0 - 130, 146 + Stack.UPGRADES.size() * 46 + 14, 260, 44))
	return out


func buy_upgrade(i: int) -> bool:
	var u: Dictionary = Stack.UPGRADES[i]
	var lv := up_level(u["id"])
	var costs: Array = u["cost"]
	if lv >= costs.size():
		toast("ALREADY MAXED")
		return false
	if int(meta["marks"]) < int(costs[lv]):
		toast("NOT ENOUGH MARKS")
		Sfx.play("swing", -8.0)
		return false
	meta["marks"] = int(meta["marks"]) - int(costs[lv])
	meta["ups"][u["id"]] = lv + 1
	Sfx.play("pick")
	toast("%s %s" % [u["name"], "I".repeat(lv + 1)])
	_save_best()
	return true


func begin_stack() -> void:
	report = {}
	parries = 0
	best_combo = 0
	_reset_combo()
	score = 0
	deaths = 0
	run_t = 0.0
	meta["runs"] = int(meta["runs"]) + 1
	run = {"floor": 0, "brass": 15 * up_level("stash"), "mods": [], "armor": 0, "kills": 0, "floors_done": 0,
		"key": false, "map": {}, "cur": Vector2i.ZERO, "seed": randi(), "item": "", "deadman": false,
		"echo_room": Vector2i(-1, -1), "relics_found": []}
	if up_level("vest") > 0:
		run["armor"] = 1
	if up_level("habits") > 0:
		var pool: Array = Stack.MODS.keys()
		add_mod(pool[randi() % pool.size()])
	Sfx.start_music()
	_save_best()
	_enter_floor(0)


func add_mod(id: String) -> void:
	if id in run["mods"]:
		return
	run["mods"].append(id)
	if id == "kevlar":
		run["armor"] = int(run["armor"]) + 1


func _enter_floor(fi: int) -> void:
	run["floor"] = fi
	run["key"] = false
	run["map"] = Stack.gen_floor(fi, int(run["seed"]) + fi * 104729, meta["relics"])
	if fi > 0 and "kevlar" in run["mods"]:
		run["armor"] = int(run["armor"]) + 1
	run["deadman"] = has_relic("deadman")
	run["echo_room"] = Vector2i(-1, -1)
	var rooms: Dictionary = run["map"]["rooms"]
	var ec: Dictionary = meta["echo"]
	if not ec.is_empty() and int(ec["floor"]) == fi:
		var fights: Array = []
		for c in rooms:
			if rooms[c]["type"] == "fight":
				fights.append(c)
		fights.sort()
		if not fights.is_empty():
			run["echo_room"] = fights[int(run["seed"]) % fights.size()]
	if up_level("blueprints") > 0:
		for c in rooms:
			rooms[c]["seen"] = true
	_enter_room(run["map"]["start"], -1)
	var fl: Dictionary = Stack.FLOORS[fi]
	radio = fl.get("radio", []) if int(meta["runs"]) <= 2 else []
	radio_i = 0
	radio_c = 0.0
	radio_wait = 0.0
	set_state(S.INTRO)


## Loads one room of the floor. entry: the side you came in by, -1 for none.
func _enter_room(cell: Vector2i, entry: int) -> void:
	var rooms: Dictionary = run["map"]["rooms"]
	var room: Dictionary = rooms[cell]
	var fi: int = run["floor"]
	run["cur"] = cell
	room["visited"] = true
	room["seen"] = true
	for d in 4:
		if room["links"][d]:
			rooms[cell + Stack.DIRS[d]]["seen"] = true
	var boss: bool = room["type"] == "boss"
	if room["rows"].is_empty():
		room["rows"] = Levels.DATA[Levels.DATA.size() - 1]["map"] if boss else Stack.build_room(room, fi)
	var rows: Array = room["rows"].duplicate()
	for r in rows.size():
		var line: String = rows[r]
		if room["cleared"]:
			for ch in "gdshbaB":
				line = line.replace(ch, ".")
		rows[r] = line
	for d in room["open"]:
		for oc in Stack.opening(d):
			var line: String = rows[oc.y]
			rows[oc.y] = line.substr(0, oc.x) + "." + line.substr(oc.x + 1)
	stack = true
	lvl = Levels.DATA.size() - 1 if boss else 0
	var palette: Array = Art.BOSS_PALETTE if boss else Art.PALETTES[(fi * 3 + int(room["seed"]) % 3) % Art.PALETTES.size()]
	var at := Vector2(448, 272) if entry < 0 else Stack.entry_point(entry)
	if boss:
		at = Vector2.INF
	_build(rows, Stack.FLOORS[fi]["theme"], palette, int(room["seed"]), at)
	player.prev_pos = player.position
	player.has = true
	player.item = run["item"]
	lvl_score0 = score
	if not room["cleared"] and not boss:
		_place_items(player.position, int(room["seed"]), [["bottle"], ["knife"], ["bottle", "knife"]][int(room["seed"]) % 3])
	if cell == run["echo_room"] and not meta["echo"].is_empty():
		_spawn_echo()
	if enemies.is_empty():
		cleared = true
		room["cleared"] = true
	else:
		_seal(room)
	_place_pedestals(room)
	wipe = 1.0


func _seal(room: Dictionary) -> void:
	for d in 4:
		if not room["links"][d]:
			continue
		for oc in Stack.opening(d):
			var body := StaticBody2D.new()
			body.collision_layer = 16
			body.collision_mask = 0
			var cs := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2(T, T)
			cs.shape = rect
			body.add_child(cs)
			body.position = Vector2(oc.x * T + T / 2.0, oc.y * T + T / 2.0)
			world.add_child(body)
			seals.append({"body": body, "p": body.position, "d": d})


func _unseal() -> void:
	for s in seals:
		if is_instance_valid(s["body"]):
			s["body"].queue_free()
		burst(s["p"], Color("#ff2442"), 6, 120.0, 0.3, 2.0)
	seals = []


## The ways out: the map's outer wall stops at the openings, and a strip
## outside it keeps anyone from wandering off the edge of the world.
func _fence_off() -> void:
	var b := StaticBody2D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	for rc in [Rect2(-T, -T, W + T * 2, T), Rect2(-T, H, W + T * 2, T), Rect2(-T, -T, T, H + T * 2), Rect2(W, -T, T, H + T * 2)]:
		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = rc.size
		cs.shape = rect
		cs.position = rc.get_center()
		b.add_child(cs)
	world.add_child(b)
	for cell in lasers:
		var lb := StaticBody2D.new()
		lb.collision_layer = 8
		lb.collision_mask = 0
		var lcs := CollisionShape2D.new()
		var lr := RectangleShape2D.new()
		lr.size = Vector2(T, T)
		lcs.shape = lr
		lb.add_child(lcs)
		lb.position = Vector2(cell.x * T + T / 2.0, cell.y * T + T / 2.0)
		world.add_child(lb)


func _place_pedestals(room: Dictionary) -> void:
	pedestals = []
	var fi: int = run["floor"]
	var r := RandomNumberGenerator.new()
	r.seed = int(room["seed"]) + 31
	var offer: Array = room.get("offer", [])
	if offer.is_empty() and (room["type"] == "shop" or room["type"] == "clinic" or (room["type"] == "relic" and room.get("relic", "") == "")):
		var pool: Array = []
		for k in Stack.MODS:
			if not k in run["mods"]:
				pool.append(k)
		pool.sort()
		var n := 1 if room["type"] == "relic" else 3
		while offer.size() < n and not pool.is_empty():
			var k: String = pool[r.randi() % pool.size()]
			pool.erase(k)
			offer.append(k)
		room["offer"] = offer
	var list: Array = []
	match room["type"]:
		"shop":
			var price := int(round((28 + 12 * fi) * (1.0 - 0.2 * up_level("contacts"))))
			for k in offer:
				list.append({"kind": "mod", "id": k, "price": price + (r.randi() % 3) * 5})
		"clinic":
			for k in offer:
				list.append({"kind": "mod", "id": k, "price": 0, "group": true})
		"relic":
			if room.get("relic", "") != "":
				list.append({"kind": "relic", "id": room["relic"], "price": 0})
			else:
				for k in offer:
					list.append({"kind": "mod", "id": k, "price": 0})
		"cache":
			list.append({"kind": "brass", "id": "", "price": 0, "amount": int(room.get("brass", 40))})
		"key":
			if room["cleared"] or enemies.is_empty():
				list.append({"kind": "key", "id": "", "price": 0})
	var sp := Stack.spots(list.size())
	for i in list.size():
		if i in room["taken"]:
			continue
		var pd: Dictionary = list[i]
		pd["p"] = sp[i]
		pd["i"] = i
		pd["hold"] = 0.0
		pedestals.append(pd)


func pedestal_name(pd: Dictionary) -> String:
	match pd["kind"]:
		"mod": return Stack.MODS[pd["id"]]["name"]
		"relic": return Stack.RELICS[pd["id"]]["name"]
		"key": return "KEYCARD"
	return "%d BRASS" % int(pd.get("amount", 0))


func pedestal_col(pd: Dictionary) -> Color:
	match pd["kind"]:
		"mod": return Color(Stack.MODS[pd["id"]]["col"])
		"relic": return Color(Stack.RELICS[pd["id"]]["col"])
		"key": return Color("#ffd23d")
	return Color("#e8c25a")


func _update_pedestals(dt: float) -> void:
	for pd in pedestals.duplicate():
		var near := player.alive and player.position.distance_to(pd["p"]) < 24.0
		if pd["kind"] == "brass" or pd["kind"] == "key":
			if near:
				_take(pd)
			continue
		var afford := int(pd["price"]) <= int(run["brass"])
		if near and afford:
			pd["hold"] = float(pd["hold"]) + dt
			if pd["hold"] >= 0.7:
				_take(pd)
		else:
			pd["hold"] = maxf(0.0, float(pd["hold"]) - dt * 2.0)


func _take(pd: Dictionary) -> void:
	var room := cur_room()
	pedestals.erase(pd)
	room["taken"].append(pd["i"])
	var col := pedestal_col(pd)
	var nm := pedestal_name(pd)
	var desc := ""
	match pd["kind"]:
		"mod":
			run["brass"] = int(run["brass"]) - int(pd["price"])
			add_mod(pd["id"])
			desc = Stack.MODS[pd["id"]]["desc"]
			if pd.get("group", false):
				# the clinic only does one job per visit
				for o in pedestals.duplicate():
					room["taken"].append(o["i"])
					burst(o["p"], Color(1, 1, 1, 0.6), 10, 120.0, 0.4, 2.0)
				pedestals = []
		"relic":
			meta["relics"][pd["id"]] = true
			run["relics_found"].append(pd["id"])
			if pd["id"] == "deadman":
				run["deadman"] = true
			desc = Stack.RELICS[pd["id"]]["desc"] + " For good."
			_save_best()
		"key":
			run["key"] = true
			desc = "The lift lobby door will open for you now."
		"brass":
			run["brass"] = int(run["brass"]) + int(pd["amount"])
			desc = "Spend it at the Fence."
	announce = "%s · %s" % [nm, desc]
	announce_t = 1.8 if pd["kind"] == "relic" else 1.3
	announce_col = col
	Sfx.play("tier" if pd["kind"] == "relic" or pd["kind"] == "mod" else "pick")
	rumble(0.4, 0.4, 0.2)
	burst(pd["p"], col, 24, 260.0, 0.5, 3.0)
	ripples.append({"p": pd["p"], "r": 90.0, "t": 0.0, "c": col})
	flash = maxf(flash, 0.2)


func _spawn_echo() -> void:
	var best_p := Vector2.ZERO
	var best_d := -1.0
	for i in 40:
		var c := Vector2i(rng.randi_range(2, COLS - 3), rng.randi_range(2, ROWS - 3))
		if grid[c.y][c.x] != 0 or astar.is_point_solid(c):
			continue
		var p := Vector2(c.x * T + T / 2.0, c.y * T + T / 2.0)
		var d := p.distance_to(player.position)
		if d > best_d:
			best_d = d
			best_p = p
	if best_d < 0.0:
		return
	var e := Enemy.new()
	e.game = self
	e.kind = "s"
	e.echo = true
	e.position = best_p
	ents.add_child(e)
	enemies.append(e)
	e.a = (player.position - best_p).angle()
	e.home_a = e.a
	e.look_a = e.a


## Walking out through an opening loads the room next door.
func _check_ways() -> void:
	var p := player.position
	var d := -1
	if p.y < T * 0.6:
		d = 0
	elif p.x > W - T * 0.6:
		d = 1
	elif p.y > H - T * 0.6:
		d = 2
	elif p.x < T * 0.6:
		d = 3
	if d < 0:
		return
	var room := cur_room()
	if room.is_empty() or not room["links"][d]:
		return
	if not player.has:
		player.position -= Vector2(Stack.DIRS[d]) * 6.0
		if gate_msg_t <= 0.0:
			toast("PICK UP YOUR ROUND FIRST")
			gate_msg_t = 1.5
		return
	run["item"] = player.item
	Sfx.play("door", -6.0)
	_enter_room(room["c"] + Stack.DIRS[d], (d + 2) % 4)
	set_state(S.PLAY)
	st = 0.2


func _stack_update(dt: float) -> void:
	gate_msg_t = maxf(0.0, gate_msg_t - dt)
	if not player.alive:
		return
	_update_pedestals(dt)
	# brushing against a laser grid
	if not lasers.is_empty() and gate_msg_t <= 0.0 and player.dash_t <= 0.0:
		for cell in lasers:
			var cp := Vector2(cell.x * T + T / 2.0, cell.y * T + T / 2.0)
			if player.position.distance_to(cp) < T * 0.5 + player.r + 3.0:
				if has_relic("phase"):
					toast("LASER GRID · DASH THROUGH IT (" + btn("SPACE", "A", "CROSS") + ")")
				else:
					toast("LASER GRID · A PHASE DASH COULD GET THROUGH")
					burst(cp, Color("#ff2442"), 6, 100.0, 0.2, 1.5)
				gate_msg_t = 2.5
				break
	_check_ways()


## Locked doors only give to the right tool. Returns true if this kick may open it.
func _lock_allows(cell: Vector2i, heavy: bool) -> bool:
	var lock: String = doors[cell].get("lock", "")
	if lock == "":
		return true
	var ok := false
	if lock == "steel":
		ok = heavy and has_relic("breach")
		if not ok and gate_msg_t <= 0.0:
			toast("STEEL SHUTTER · " + ("CHARGE A HEAVY" if has_relic("breach") else "SOMETHING HEAVIER COULD BREAK IT"))
	elif lock == "key":
		ok = bool(run.get("key", false))
		if not ok and gate_msg_t <= 0.0:
			toast("LOCKED · THE CREW BOSS ON THIS FLOOR HAS THE KEYCARD")
	if not ok:
		gate_msg_t = 2.0
		Sfx.play("thud", -6.0)
		shake = maxf(shake, 4.0)
		impact_sparks(Vector2(cell.x * T + T / 2.0, cell.y * T + T / 2.0), Vector2.UP, 0.8)
		return false
	# remember it's open for the rest of the floor
	var room := cur_room()
	if not room.is_empty():
		for d in 4:
			if cell in Stack.opening(d):
				room["open"][d] = true
	toast("SHUTTER BREACHED" if lock == "steel" else "KEYCARD ACCEPTED")
	return true


func _volatile(pos: Vector2) -> void:
	if not world:
		return
	ripples.append({"p": pos, "r": 120.0, "t": 0.0, "c": Color("#ff6a3d")})
	burst(pos, Color("#ff6a3d"), 30, 420.0, 0.45, 3.5)
	flash_light(pos, Color("#ff8a3d"), 260.0, 2.2, 0.3)
	Sfx.play("emp")
	shake = maxf(shake, 12.0)
	for e in enemies.duplicate():
		if not is_instance_valid(e):
			continue
		var d: float = e.position.distance_to(pos)
		if d < 64.0 and e.kind != "B" and e.kind != "b":
			register_kill(e.position, 100, "BLAST")
			kill(e, (e.position - pos).angle(), false, "blowback")
		elif d < 140.0:
			e.stun = maxf(e.stun, 1.2)
			e.knock = (e.position - pos).normalized() * 320.0


## A plate or the relic soaks a killing blow. Returns true if it did.
func _soak_hit() -> bool:
	var label := ""
	if int(run["armor"]) > 0:
		run["armor"] = int(run["armor"]) - 1
		label = "PLATE CRACKED"
	elif run["deadman"]:
		run["deadman"] = false
		label = "DEAD MAN'S HAND"
	else:
		return false
	player.inv = 1.1
	shake = 14.0
	flash = 0.7
	hitstop = maxf(hitstop, 0.12)
	rumble(0.7, 0.8, 0.3)
	Sfx.play("thud")
	ripples.append({"p": player.position, "r": 110.0, "t": 0.0, "c": Color("#7fffd4")})
	burst(player.position, Color("#c9d6e0"), 20, 300.0, 0.4, 2.5)
	pop(player.position + Vector2(0, -36), label, Color("#7fffd4"))
	for e in enemies:
		if is_instance_valid(e) and e.position.distance_to(player.position) < 90.0 and e.kind != "B":
			e.stun = maxf(e.stun, 0.8)
			e.knock = (e.position - player.position).normalized() * 380.0
	return true


func _stack_over(won: bool) -> void:
	var fi: int = run["floor"]
	var earned: int = 1 + int(run["floors_done"]) * 2 + int(run["kills"]) / 8 + (8 if won else 0)
	if won:
		earned += int(run["brass"]) / 25
		meta["wins"] = int(meta["wins"]) + 1
		meta["echo"] = {}
	else:
		# whatever you were carrying stays down there with your echo
		meta["echo"] = {"floor": fi, "brass": int(run["brass"])} if int(run["brass"]) > 0 and fi < 3 else {}
	meta["marks"] = int(meta["marks"]) + earned
	meta["best_floor"] = maxi(int(meta["best_floor"]), fi + (2 if won else 1))
	end_info = {"stack": true, "won": won, "floor": fi, "brass": int(run["brass"]), "marks": earned,
		"kills": int(run["kills"]), "time": run_t, "mods": run["mods"].duplicate(), "score": score,
		"relics": run["relics_found"].duplicate()}
	_save_best()


func _stack_exit() -> void:
	if exit_pos.x < 0.0 or not cleared or not player.has or player.position.distance_to(exit_pos) > 26.0:
		return
	Sfx.play("exit")
	if cur_room()["type"] == "boss":
		_stack_over(true)
		set_state(S.END)
		return
	run["floors_done"] = int(run["floors_done"]) + 1
	run["item"] = player.item
	_enter_floor(int(run["floor"]) + 1)


func _stack_kill(e: Enemy, finisher: bool) -> void:
	var gain: int = BRASS.get(e.kind, 3)
	if has_mod("gilded"):
		gain = int(ceil(gain * 1.5))
	if e.echo and not meta["echo"].is_empty():
		var back := int(meta["echo"]["brass"])
		gain += back
		meta["echo"] = {}
		run["echo_room"] = Vector2i(-1, -1)
		pop(e.position + Vector2(0, -60), "ECHO LAID TO REST", Color("#7fd6ff"))
		ripples.append({"p": e.position, "r": 140.0, "t": 0.0, "c": Color("#7fd6ff")})
		_save_best()
	run["brass"] = int(run["brass"]) + gain
	run["kills"] = int(run["kills"]) + 1
	pops.append({"p": e.position + Vector2(0, -44), "text": "+%d BRASS" % gain, "c": Color("#e8c25a"), "t": 0.0, "size": 13})
	if has_mod("leech") and (player.melee_t >= 0.0 or player.lunge_t > 0.0 or player.vis_t >= 0.0):
		player.dash_cd = 0.0
		combo_t = maxf(combo_t, COMBO_WINDOW)
	if has_mod("volatile") and finisher:
		_volatile.call_deferred(e.position)



# ---------------------------------------------------------------- frame pacing

## Never run uncapped. Vsync is asked for, but some drivers ignore it
## (notably OpenGL on laptops with two GPUs), and then the game would draw
## thousands of frames a second for nothing. That cooks the laptop and floods
## the driver with buffer churn until the whole machine stalls.
func _cap_frame_rate() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	var hz := DisplayServer.screen_get_refresh_rate()
	Engine.max_fps = clampi(int(round(hz)), 60, 165) if hz > 0.0 else 60
	_perf_log("start: adapter=%s / %s, api=%s, refresh=%.0f Hz, cap=%d fps" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_api_version(), hz, Engine.max_fps], true)


## A small log in the user folder (perf.log) so a player can send it in.
func _perf_log(line: String, fresh := false) -> void:
	var f := FileAccess.open("user://perf.log", FileAccess.WRITE if fresh else FileAccess.READ_WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line("[%7.1fs] %s" % [Time.get_ticks_msec() / 1000.0, line])


func perf_line() -> String:
	var P := Performance
	return "%d fps  %.1f ms  mem %.0f MB  vram %.0f MB  draws %d  objects %d" % [
		Engine.get_frames_per_second(), P.get_monitor(P.TIME_PROCESS) * 1000.0,
		P.get_monitor(P.MEMORY_STATIC) / 1048576.0, P.get_monitor(P.RENDER_VIDEO_MEM_USED) / 1048576.0,
		P.get_monitor(P.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), P.get_monitor(P.OBJECT_COUNT)]


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_perf_log("closed: " + perf_line())
