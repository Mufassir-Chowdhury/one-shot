class_name Tris
extends RefCounted
## A draw-call batcher. Speaks the same draw_* calls as a CanvasItem, but
## collects everything as coloured triangles and hands them to the renderer
## as ONE mesh in commit(). Shapes keep their painter's order.
## (A CanvasItem draws every polygon, circle and thick line as a separate
## draw call; a character alone used to cost ~80 of them.)

var pts := PackedVector2Array()
var cols := PackedColorArray()
var idx := PackedInt32Array()
var xf := Transform2D.IDENTITY
var has_xf := false
var cache_idx := true   # off for meshes that only ever grow (decals)


func draw_set_transform(p: Vector2, rot := 0.0, s := Vector2.ONE) -> void:
	xf = Transform2D(rot, s, 0.0, p)
	has_xf = p != Vector2.ZERO or rot != 0.0 or s != Vector2.ONE


func _add(p: Vector2, c: Color) -> void:
	pts.append(xf * p if has_xf else p)
	cols.append(c)


static var _fans := {}
static var _fan_at := {}


static func _fan_idx(n: int) -> PackedInt32Array:
	var t: PackedInt32Array = _fans.get(n, PackedInt32Array())
	if t.is_empty():
		for i in range(1, n - 1):
			t.append_array([0, i, i + 1])
		_fans[n] = t
	return t


## Appends vertices p (one colour) and triangle indices t that count from 0.
func _mesh(p: PackedVector2Array, c: Color, t: PackedInt32Array) -> void:
	var n := p.size()
	var b := pts.size()
	pts.append_array(xf * p if has_xf else p)
	var ca := PackedColorArray()
	ca.resize(n)
	ca.fill(c)
	cols.append_array(ca)
	var k := idx.size()
	idx.append_array(t)
	if b > 0:
		for i in range(k, idx.size()):
			idx[i] += b


## Convex polygon as a fan (cheapest path; most shapes are convex).
func fan(p: PackedVector2Array, c: Color) -> void:
	var n := p.size()
	if n < 3 or c.a <= 0.0:
		return
	var b := pts.size()
	pts.append_array(xf * p if has_xf else p)
	var ca := PackedColorArray()
	ca.resize(n)
	ca.fill(c)
	cols.append_array(ca)
	# index lists for a fan of n starting at vertex b are the same every
	# frame for the same figure, so they are built once and reused
	var key := n * 1048576 + b
	var t: PackedInt32Array = _fan_at.get(key, PackedInt32Array()) if cache_idx else PackedInt32Array()
	if t.is_empty():
		t = _fan_idx(n).duplicate()
		for i in t.size():
			t[i] += b
		if cache_idx and _fan_at.size() < 60000:
			_fan_at[key] = t
	idx.append_array(t)


static func is_convex(p: PackedVector2Array) -> bool:
	var n := p.size()
	if n <= 3:
		return true
	var sgn := 0.0
	for i in n:
		var a := p[i]
		var b := p[(i + 1) % n]
		var d := p[(i + 2) % n]
		var cr := (b - a).cross(d - b)
		if absf(cr) < 0.0001:
			continue
		if sgn == 0.0:
			sgn = signf(cr)
		elif signf(cr) != sgn:
			return false
	return true


func draw_colored_polygon(p: PackedVector2Array, c: Color, _uv = null, _tex = null) -> void:
	var n := p.size()
	if n < 3 or c.a <= 0.0:
		return
	if is_convex(p):
		fan(p, c)
		return
	var tri := Geometry2D.triangulate_polygon(p)
	if tri.is_empty():
		# folded (bow-tie) outline: fill its hull
		var h := Geometry2D.convex_hull(p)
		if h.size() >= 4:
			h.remove_at(h.size() - 1)
			fan(h, c)
		return
	_mesh(p, c, tri)


func quad(a: Vector2, b: Vector2, cc: Vector2, d: Vector2, c: Color) -> void:
	if c.a <= 0.0:
		return
	var s := pts.size()
	if has_xf:
		a = xf * a
		b = xf * b
		cc = xf * cc
		d = xf * d
	pts.append(a)
	pts.append(b)
	pts.append(cc)
	pts.append(d)
	cols.append(c)
	cols.append(c)
	cols.append(c)
	cols.append(c)
	var key := 4 * 1048576 + s
	var t: PackedInt32Array = _fan_at.get(key, PackedInt32Array())
	if t.is_empty():
		t = PackedInt32Array([s, s + 1, s + 2, s, s + 2, s + 3])
		if _fan_at.size() < 60000:
			_fan_at[key] = t
	idx.append_array(t)


func draw_line(a: Vector2, b: Vector2, c: Color, w := -1.0, _aa := false) -> void:
	var d := b - a
	if d.length_squared() < 0.000001:
		return
	var n := d.orthogonal().normalized() * (maxf(w, 1.0) * 0.5)
	quad(a + n, b + n, b - n, a - n, c)


func draw_polyline(p: PackedVector2Array, c: Color, w := -1.0, _aa := false) -> void:
	for i in p.size() - 1:
		draw_line(p[i], p[i + 1], c, w)


func draw_rect(r: Rect2, c: Color, filled := true, w := -1.0, _aa := false) -> void:
	if filled:
		quad(r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), c)
		return
	var a := r.position
	var b := Vector2(r.end.x, r.position.y)
	var d := Vector2(r.position.x, r.end.y)
	draw_polyline(PackedVector2Array([a, b, r.end, d, a]), c, w)


func draw_circle(p: Vector2, r: float, c: Color, filled := true, w := -1.0, _aa := false) -> void:
	if not filled:
		draw_arc(p, r, 0.0, TAU, 24, c, w)
		return
	fan(ellipse(p, r, r, clampi(int(r * 1.6), 8, 24)), c)


func draw_arc(p: Vector2, r: float, a0: float, a1: float, n: int, c: Color, w := -1.0, _aa := false) -> void:
	var line := PackedVector2Array()
	for i in n + 1:
		line.append(p + Vector2.from_angle(lerpf(a0, a1, float(i) / n)) * r)
	draw_polyline(line, c, w)


static func ellipse(p: Vector2, rx: float, ry: float, n := 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		var t := TAU * i / n
		out[i] = p + Vector2(cos(t) * rx, sin(t) * ry)
	return out


## Hands everything collected to the canvas item as a single draw call.
func commit(ci: CanvasItem) -> void:
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)
	pts = PackedVector2Array()
	cols = PackedColorArray()
	idx = PackedInt32Array()


## Raw triangles with per-vertex colours (smears, gradients).
func add_mesh(p: PackedVector2Array, cl: PackedColorArray, t: PackedInt32Array) -> void:
	var b := pts.size()
	pts.append_array(xf * p if has_xf else p)
	cols.append_array(cl)
	for i in t:
		idx.append(b + i)
