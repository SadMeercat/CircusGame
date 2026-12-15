extends RefCounted
## Процедурная графика в духе мрачной рисованной сказки:
## дрожащие чернильные контуры, приглушённые цвета, вытянутые силуэты.

const INK := Color(0.10, 0.075, 0.06)
const SHADOW := Color(0.0, 0.0, 0.0, 0.25)
const SKIN := Color(0.88, 0.76, 0.63)
const FACE := Color(0.93, 0.89, 0.80)
const WOOD := Color(0.45, 0.32, 0.20)
const WOOD_D := Color(0.30, 0.21, 0.14)
const RED := Color(0.60, 0.18, 0.15)
const CREAM := Color(0.86, 0.80, 0.65)
const GOLD := Color(0.85, 0.66, 0.25)
const LAMP := Color(1.0, 0.82, 0.45)

# ------------------------------------------------------------ примитивы

static func h(x: float) -> float:
	return fposmod(sin(x * 12.9898 + 78.233) * 43758.5453, 1.0)

static func wob(pts: PackedVector2Array, sd: float, amp: float) -> PackedVector2Array:
	if amp <= 0.0:
		return pts
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in pts.size():
		out[i] = pts[i] + Vector2(h(sd + i * 1.371) - 0.5, h(sd + i * 2.713 + 3.1) - 0.5) * 2.0 * amp
	return out

static func ell(c: Vector2, rx: float, ry: float, n: int = 16) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		p.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return p

static func arc_pts(c: Vector2, rx: float, ry: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / float(n))
		p.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return p

static func poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color, sd: float = 0.0, w: float = 2.5, amp: float = 1.0) -> void:
	if pts.size() < 3:
		return
	var p := wob(pts, sd, amp)
	if fill.a > 0.0:
		if Geometry2D.triangulate_polygon(p).is_empty():
			p = pts
		if not Geometry2D.triangulate_polygon(p).is_empty():
			ci.draw_colored_polygon(p, fill)
	if w > 0.0:
		var c := PackedVector2Array(p)
		c.append(p[0])
		ci.draw_polyline(c, INK, w, true)

static func blob(ci: CanvasItem, c: Vector2, rx: float, ry: float, fill: Color, sd: float = 0.0, w: float = 2.5) -> void:
	var n := clampi(int((rx + ry) * 0.6), 10, 32)
	poly(ci, ell(c, rx, ry, n), fill, sd, w, minf(rx, ry) * 0.06)

static func quad(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, d: Vector2, fill: Color, sd: float = 0.0, w: float = 2.5) -> void:
	var pts := PackedVector2Array([a, a.lerp(b, 0.5), b, b.lerp(c, 0.5), c, c.lerp(d, 0.5), d, d.lerp(a, 0.5)])
	var side := minf(a.distance_to(b), b.distance_to(c))
	poly(ci, pts, fill, sd, w, clampf(side * 0.08, 0.0, 1.0))

static func box(ci: CanvasItem, r: Rect2, fill: Color, sd: float = 0.0, w: float = 2.5) -> void:
	quad(ci, r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), fill, sd, w)

static func stroke(ci: CanvasItem, a: Vector2, b: Vector2, w: float = 2.5, sd: float = 0.0, col: Color = INK) -> void:
	var d := a.distance_to(b)
	if d < 0.01:
		return
	var m := a.lerp(b, 0.5) + (b - a).orthogonal().normalized() * (h(sd) - 0.5) * minf(5.0, d * 0.08)
	ci.draw_polyline(PackedVector2Array([a, m, b]), col, w, true)

static func shadow(ci: CanvasItem, c: Vector2, rx: float, ry: float) -> void:
	ci.draw_colored_polygon(ell(c, rx, ry, 20), SHADOW)

static func tf(ci: CanvasItem, pos: Vector2, sc: float, flip: float = 1.0) -> void:
	ci.draw_set_transform(pos, 0.0, Vector2(sc * flip, sc))

static func reset(ci: CanvasItem) -> void:
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, width: float = -1.0) -> void:
	var f := ThemeDB.fallback_font
	if width > 0.0:
		ci.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_CENTER, width, size, col)
	else:
		ci.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

static func text_c(ci: CanvasItem, center: Vector2, s: String, size: int, col: Color, outline: int = 0) -> void:
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := center + Vector2(-w * 0.5, size * 0.35)
	if outline > 0:
		ci.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, INK)
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

static func lit(base: Color, night: float) -> Color:
	return base.lerp(LAMP, clampf(night, 0.0, 1.0))

# ------------------------------------------------------------ персонажи

static func character(ci: CanvasItem, kind: String, pos: Vector2, sc: float, t: float, facing: float, moving: bool, sleeping: bool = false, extra: Dictionary = {}) -> void:
	tf(ci, pos, sc)
	var big := kind == "bear"
	shadow(ci, Vector2.ZERO, 30.0 if big else 20.0, 8.0 if big else 6.0)
	tf(ci, pos, sc, -1.0 if facing < 0.0 else 1.0)
	var b := sin(t * 2.2) * 1.2
	var sw := 0.0
	if moving:
		b = -absf(sin(t * 11.0)) * 3.5
		sw = sin(t * 11.0) * 7.0
	match kind:
		"clown": _clown(ci, b, sw, t, sleeping, extra)
		"ringmaster": _ringmaster(ci, b, sw, sleeping)
		"old_clown": _old_clown(ci, b, sw, sleeping)
		"acrobat": _acrobat(ci, b, sw, t, sleeping)
		"bear": _bear(ci, b, sw, sleeping)
		"fortune": _fortune(ci, b, sw, t, sleeping)
		"fire": _fire(ci, b, sw, t, sleeping)
		"merchant": _merchant(ci, b, sw, sleeping)
	reset(ci)

static func _legs(ci: CanvasItem, hip_y: float, sw: float, w: float = 4.0, spread: float = 6.0, col: Color = INK) -> void:
	stroke(ci, Vector2(-spread, hip_y), Vector2(-spread - 2.0 + sw, -3.0), w, 1.0, col)
	stroke(ci, Vector2(spread, hip_y), Vector2(spread + 2.0 - sw, -3.0), w, 2.0, col)

static func _shoes(ci: CanvasItem, sw: float, col: Color, size: float = 1.0) -> void:
	blob(ci, Vector2(-8.0 + sw + 4.0 * size, -3.0), 8.0 * size, 4.5, col, 3.0, 2.0)
	blob(ci, Vector2(8.0 - sw + 4.0 * size, -3.0), 8.0 * size, 4.5, col, 4.0, 2.0)

static func _eyes(ci: CanvasItem, c: Vector2, gap: float, sleeping: bool, r: float = 3.0) -> void:
	for s in [-1.0, 1.0]:
		var p: Vector2 = c + Vector2(gap * s, 0.0)
		if sleeping:
			ci.draw_line(p + Vector2(-r, 0), p + Vector2(r, 1), INK, 2.0, true)
		else:
			ci.draw_colored_polygon(ell(p, r * 0.8, r * 1.35, 10), INK)
			ci.draw_circle(p + Vector2(0.7, -1.3), r * 0.28, Color(1, 1, 1, 0.9))

static func _clown(ci: CanvasItem, y: float, sw: float, t: float, sl: bool, extra: Dictionary) -> void:
	var suit := Color(0.76, 0.58, 0.24)
	_legs(ci, -36.0, sw)
	_shoes(ci, sw, Color(0.68, 0.16, 0.13), 1.4)
	stroke(ci, Vector2(-12, -66 + y), Vector2(-21 - sw * 0.6, -44 + y), 4.0, 5.0)
	blob(ci, Vector2(-21 - sw * 0.6, -43 + y), 5, 5, FACE, 6.0, 2.0)
	quad(ci, Vector2(-15, -74 + y), Vector2(15, -74 + y), Vector2(21, -34 + y), Vector2(-21, -34 + y), suit, 7.0)
	poly(ci, PackedVector2Array([Vector2(7, -62 + y), Vector2(13, -54 + y), Vector2(7, -46 + y), Vector2(1, -54 + y)]), Color(0.33, 0.47, 0.58), 8.0, 1.8, 0.5)
	blob(ci, Vector2(-6, -64 + y), 3.5, 3.5, Color(0.80, 0.25, 0.20), 9.0, 1.5)
	blob(ci, Vector2(-6, -52 + y), 3.5, 3.5, Color(0.30, 0.50, 0.60), 9.5, 1.5)
	stroke(ci, Vector2(-19, -40 + y), Vector2(19, -40 + y), 1.5, 10.0, Color(INK, 0.5))
	stroke(ci, Vector2(12, -66 + y), Vector2(22 + sw * 0.6, -44 + y), 4.0, 11.0)
	blob(ci, Vector2(22 + sw * 0.6, -43 + y), 5, 5, FACE, 12.0, 2.0)
	for i in 6:
		blob(ci, Vector2(-15 + i * 6, -75 + y), 5, 4, FACE, 13.0 + i, 1.5)
	var hc := Vector2(2, -98 + y)
	var hair := Color(0.82, 0.40, 0.16)
	blob(ci, hc + Vector2(-19, -2), 9, 8, hair, 14.0)
	blob(ci, hc + Vector2(-17, -12), 7, 6, hair, 15.0)
	blob(ci, hc, 21, 20, FACE, 16.0)
	blob(ci, hc + Vector2(19, -2), 7, 7, hair, 17.0)
	ci.draw_circle(hc + Vector2(-9, 7), 4.5, Color(0.9, 0.45, 0.45, 0.45))
	ci.draw_circle(hc + Vector2(15, 7), 4.0, Color(0.9, 0.45, 0.45, 0.45))
	_eyes(ci, hc + Vector2(3, -4), 7.0, sl)
	if not sl:
		ci.draw_arc(hc + Vector2(-4, -12), 4, PI * 1.15, PI * 1.85, 6, INK, 1.6, true)
		ci.draw_arc(hc + Vector2(10, -12), 4, PI * 1.15, PI * 1.85, 6, INK, 1.6, true)
	ci.draw_arc(hc + Vector2(5, 9), 7, 0.35, PI - 0.35, 10, INK, 2.0, true)
	var nose := GOLD if bool(extra.get("gold_nose", false)) else Color(0.84, 0.13, 0.10)
	blob(ci, hc + Vector2(9, 3), 6, 6, nose, 18.0, 2.0)
	ci.draw_circle(hc + Vector2(7, 1), 1.6, Color(1, 1, 1, 0.7))
	var hat := Color(0.26, 0.33, 0.26)
	blob(ci, hc + Vector2(-3, -24), 11, 8, hat, 19.0, 2.0)
	stroke(ci, hc + Vector2(-17, -18), hc + Vector2(12, -20), 3.5, 20.0)
	blob(ci, hc + Vector2(7, -27), 3, 3, Color(0.85, 0.3, 0.3), 21.0, 1.2)

static func _ringmaster(ci: CanvasItem, y: float, sw: float, sl: bool) -> void:
	_legs(ci, -44.0, sw, 5.0, 7.0)
	_shoes(ci, sw, Color(0.12, 0.10, 0.10), 1.0)
	var coat := Color(0.52, 0.12, 0.12)
	stroke(ci, Vector2(-12, -76 + y), Vector2(-20 - sw * 0.5, -48 + y), 5.0, 1.0, coat.darkened(0.2))
	poly(ci, PackedVector2Array([Vector2(-16, -82 + y), Vector2(18, -82 + y), Vector2(20, -40 + y), Vector2(8, -40 + y), Vector2(-4, -22 + y), Vector2(-22, -26 + y)]), coat, 2.0)
	poly(ci, PackedVector2Array([Vector2(-5, -82 + y), Vector2(8, -82 + y), Vector2(2, -58 + y)]), FACE, 3.0, 1.5, 0.4)
	for i in 3:
		blob(ci, Vector2(10, -64 + i * 9 + y), 2.5, 2.5, GOLD, 4.0 + i, 1.2)
	stroke(ci, Vector2(12, -76 + y), Vector2(22 + sw * 0.5, -50 + y), 5.0, 5.0, coat.darkened(0.1))
	blob(ci, Vector2(22 + sw * 0.5, -49 + y), 5, 5, FACE, 6.0, 2.0)
	var hc := Vector2(3, -100 + y)
	blob(ci, hc, 16, 19, SKIN, 7.0)
	_eyes(ci, hc + Vector2(3, -5), 6.0, sl, 2.6)
	ci.draw_arc(hc + Vector2(9, -5), 5.5, 0, TAU, 14, GOLD, 1.8, true)
	stroke(ci, hc + Vector2(13, -2), hc + Vector2(12, 14), 1.0, 8.0, GOLD)
	var mus := Color(0.20, 0.13, 0.09)
	blob(ci, hc + Vector2(-2, 8), 8, 3, mus, 9.0, 1.5)
	blob(ci, hc + Vector2(12, 8), 8, 3, mus, 10.0, 1.5)
	ci.draw_arc(hc + Vector2(-10, 5), 3.5, 0.0, PI * 1.5, 8, mus, 2.5, true)
	ci.draw_arc(hc + Vector2(20, 5), 3.5, -PI * 0.5, PI, 8, mus, 2.5, true)
	blob(ci, hc + Vector2(7, 3), 3.5, 3, SKIN.darkened(0.15), 11.0, 1.5)
	var hat := Color(0.12, 0.10, 0.10)
	box(ci, Rect2(hc.x - 12, hc.y - 52, 25, 36), hat, 12.0)
	box(ci, Rect2(hc.x - 12, hc.y - 25, 25, 6), RED, 13.0, 1.5)
	stroke(ci, hc + Vector2(-20, -16), hc + Vector2(21, -17), 5.0, 14.0)

static func _old_clown(ci: CanvasItem, y: float, sw: float, sl: bool) -> void:
	_legs(ci, -32.0, sw * 0.6)
	_shoes(ci, sw * 0.6, Color(0.55, 0.30, 0.26), 1.4)
	var suit := Color(0.40, 0.47, 0.56)
	stroke(ci, Vector2(20, -48 + y), Vector2(27, -2), 3.0, 1.0, WOOD_D)
	blob(ci, Vector2(2, -52 + y), 20, 22, suit, 2.0)
	for p in [Vector2(-8, -60), Vector2(6, -44), Vector2(-4, -40), Vector2(10, -62), Vector2(-12, -48)]:
		ci.draw_circle((p as Vector2) + Vector2(0, y), 2.6, Color(0.85, 0.8, 0.6, 0.8))
	box(ci, Rect2(-10, -48 + y, 9, 8), Color(0.62, 0.45, 0.3), 3.0, 1.5)
	stroke(ci, Vector2(10, -62 + y), Vector2(20, -48 + y), 4.0, 4.0)
	blob(ci, Vector2(20, -47 + y), 5, 5, FACE, 5.0, 2.0)
	for i in 5:
		blob(ci, Vector2(-6 + i * 6, -72 + y), 5, 3.5, CREAM, 6.0 + i, 1.5)
	var hc := Vector2(9, -86 + y)
	var hair := Color(0.80, 0.80, 0.77)
	blob(ci, hc + Vector2(-17, 0), 9, 9, hair, 7.0)
	blob(ci, hc, 17, 17, FACE, 8.0)
	blob(ci, hc + Vector2(16, -3), 6, 7, hair, 9.0)
	_eyes(ci, hc + Vector2(3, -3), 6.0, sl, 2.6)
	if not sl:
		stroke(ci, hc + Vector2(-6, -8), hc + Vector2(1, -6), 1.8, 10.0)
		stroke(ci, hc + Vector2(6, -6), hc + Vector2(13, -8), 1.8, 11.0)
	blob(ci, hc + Vector2(8, 3), 5, 5, Color(0.74, 0.36, 0.30), 12.0, 2.0)
	ci.draw_arc(hc + Vector2(4, 9), 5, 0.4, PI - 0.4, 8, INK, 1.8, true)
	poly(ci, PackedVector2Array([hc + Vector2(-8, -14), hc + Vector2(6, -16), hc + Vector2(-4, -36)]), Color(0.62, 0.52, 0.32), 13.0, 2.0, 0.6)
	blob(ci, hc + Vector2(-4, -37), 3.5, 3.5, CREAM, 14.0, 1.5)

static func _acrobat(ci: CanvasItem, y: float, sw: float, t: float, sl: bool) -> void:
	_legs(ci, -50.0, sw, 3.5, 5.0)
	_shoes(ci, sw, Color(0.80, 0.55, 0.58), 0.8)
	var top := Color(0.28, 0.52, 0.52)
	var arm := sin(t * 1.5) * 3.0
	stroke(ci, Vector2(-7, -76 + y), Vector2(-22, -88 + y + arm), 3.0, 1.0, SKIN.darkened(0.2))
	quad(ci, Vector2(-8, -80 + y), Vector2(8, -80 + y), Vector2(10, -50 + y), Vector2(-10, -50 + y), top, 2.0)
	var tutu := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		var r := 1.0 if i % 2 == 0 else 0.82
		tutu.append(Vector2(cos(a) * 25.0 * r, -50 + y + sin(a) * 8.0 * r))
	poly(ci, tutu, Color(0.84, 0.56, 0.60), 3.0, 2.0, 0.6)
	stroke(ci, Vector2(7, -76 + y), Vector2(22, -90 + y - arm), 3.0, 4.0, SKIN.darkened(0.1))
	var hc := Vector2(1, -95 + y)
	var hair := Color(0.26, 0.15, 0.10)
	blob(ci, hc + Vector2(-3, -4), 15, 15, hair, 5.0)
	blob(ci, hc + Vector2(2, 1), 12, 14, SKIN, 6.0)
	blob(ci, hc + Vector2(-8, -16), 8, 7, hair, 7.0)
	poly(ci, PackedVector2Array([hc + Vector2(-9, -20), hc + Vector2(-4, -40), hc + Vector2(3, -42), hc + Vector2(-4, -22)]), Color(0.92, 0.86, 0.62), 8.0, 1.8, 0.5)
	_eyes(ci, hc + Vector2(5, -2), 5.0, sl, 2.5)
	ci.draw_circle(hc + Vector2(-1, 6), 3.0, Color(0.9, 0.45, 0.45, 0.45))
	ci.draw_arc(hc + Vector2(6, 7), 3, 0.3, PI - 0.3, 6, INK, 1.6, true)

static func _bear(ci: CanvasItem, y: float, sw: float, sl: bool) -> void:
	var fur := Color(0.40, 0.27, 0.17)
	blob(ci, Vector2(-12 + sw * 0.5, -10), 9, 11, fur, 1.0)
	blob(ci, Vector2(12 - sw * 0.5, -10), 9, 11, fur, 2.0)
	blob(ci, Vector2(-26, -56 + y), 10, 17, fur.darkened(0.1), 3.0)
	blob(ci, Vector2(0, -48 + y), 30, 34, fur, 4.0)
	quad(ci, Vector2(-20, -74 + y), Vector2(20, -74 + y), Vector2(24, -30 + y), Vector2(-24, -30 + y), Color(0.62, 0.20, 0.18), 5.0)
	quad(ci, Vector2(-22, -62 + y), Vector2(22, -62 + y), Vector2(23, -54 + y), Vector2(-23, -54 + y), CREAM, 6.0, 1.5)
	quad(ci, Vector2(-23, -46 + y), Vector2(23, -46 + y), Vector2(24, -38 + y), Vector2(-24, -38 + y), CREAM, 7.0, 1.5)
	blob(ci, Vector2(27, -54 + y), 10, 17, fur, 8.0)
	var hc := Vector2(5, -93 + y)
	blob(ci, hc + Vector2(-15, -17), 8, 8, fur, 9.0)
	blob(ci, hc + Vector2(15, -18), 8, 8, fur, 10.0)
	ci.draw_circle(hc + Vector2(-15, -17), 3.5, Color(0.6, 0.45, 0.35))
	blob(ci, hc, 24, 21, fur, 11.0)
	blob(ci, hc + Vector2(11, 7), 11, 8, Color(0.66, 0.52, 0.37), 12.0, 2.0)
	blob(ci, hc + Vector2(19, 3), 4, 3, INK, 13.0, 1.0)
	_eyes(ci, hc + Vector2(4, -5), 7.0, sl, 2.4)
	ci.draw_arc(hc + Vector2(6, 13), 4, PI, TAU, 6, INK, 2.0, true)
	ci.draw_arc(hc + Vector2(16, 13), 4, PI, TAU, 6, INK, 2.0, true)

static func _fortune(ci: CanvasItem, y: float, sw: float, t: float, sl: bool) -> void:
	var skirt := Color(0.32, 0.18, 0.36)
	blob(ci, Vector2(-6 + sw * 0.4, -3), 6, 3.5, INK, 1.0, 1.0)
	blob(ci, Vector2(8 - sw * 0.4, -3), 6, 3.5, INK, 2.0, 1.0)
	quad(ci, Vector2(-14, -58 + y), Vector2(14, -58 + y), Vector2(26, -4), Vector2(-26, -4), skirt, 3.0)
	for i in 6:
		stroke(ci, Vector2(-20 + i * 8, -20), Vector2(-21 + i * 8, -6), 1.2, 4.0 + i, Color(INK, 0.4))
	var shawl := Color(0.46, 0.16, 0.30)
	poly(ci, PackedVector2Array([Vector2(-17, -86 + y), Vector2(17, -86 + y), Vector2(22, -56 + y), Vector2(0, -46 + y), Vector2(-22, -56 + y)]), shawl, 5.0)
	for i in 7:
		stroke(ci, Vector2(-20 + i * 3.5, -54 + y + i * 1.3), Vector2(-21 + i * 3.5, -47 + y + i * 1.3), 1.2, 6.0 + i)
	var glow := 0.75 + sin(t * 3.0) * 0.15
	ci.draw_circle(Vector2(19, -62 + y), 15, Color(0.6, 0.8, 1.0, 0.15 * glow))
	blob(ci, Vector2(19, -62 + y), 9, 9, Color(0.70, 0.85, 0.92, glow), 7.0, 2.0)
	ci.draw_circle(Vector2(16, -65 + y), 2.5, Color(1, 1, 1, 0.8))
	blob(ci, Vector2(12, -56 + y), 4, 4, SKIN, 8.0, 1.5)
	var hc := Vector2(2, -99 + y)
	var scarf := Color(0.22, 0.12, 0.28)
	blob(ci, hc + Vector2(-4, -3), 17, 17, scarf, 9.0)
	poly(ci, PackedVector2Array([hc + Vector2(-16, 0), hc + Vector2(-26, 22), hc + Vector2(-12, 16)]), scarf, 10.0, 2.0, 0.5)
	blob(ci, hc + Vector2(3, 2), 12, 14, SKIN.lerp(Color(0.85, 0.8, 0.8), 0.4), 11.0)
	for i in 5:
		ci.draw_circle(hc + Vector2(-12 + i * 5, -12 + absf(i - 2) * 1.5), 1.8, GOLD)
	ci.draw_arc(hc + Vector2(-8, 9), 4.5, 0, TAU, 12, GOLD, 1.8, true)
	if not sl:
		ci.draw_colored_polygon(ell(hc + Vector2(7, -4), 5, 3.5, 10), Color(0.45, 0.25, 0.5, 0.6))
	_eyes(ci, hc + Vector2(7, -3), 4.5, sl, 2.4)
	ci.draw_colored_polygon(ell(hc + Vector2(8, 8), 2.6, 1.6, 8), Color(0.6, 0.15, 0.2))

static func _fire(ci: CanvasItem, y: float, sw: float, t: float, sl: bool) -> void:
	_legs(ci, -44.0, sw, 4.0, 6.0)
	_shoes(ci, sw, Color(0.15, 0.12, 0.12), 1.0)
	var tan := Color(0.78, 0.60, 0.45)
	quad(ci, Vector2(-11, -48 + y), Vector2(11, -48 + y), Vector2(11, -30), Vector2(-11, -30), Color(0.18, 0.16, 0.18), 1.0, 2.0)
	stroke(ci, Vector2(-10, -76 + y), Vector2(-20 - sw * 0.5, -52 + y), 5.0, 2.0, tan.darkened(0.2))
	quad(ci, Vector2(-12, -80 + y), Vector2(12, -80 + y), Vector2(11, -46 + y), Vector2(-11, -46 + y), Color(0.76, 0.36, 0.14), 3.0)
	stroke(ci, Vector2(10, -76 + y), Vector2(20, -62 + y), 5.0, 4.0, tan)
	stroke(ci, Vector2(20, -62 + y), Vector2(25, -86 + y), 3.5, 5.0, WOOD_D)
	var fl := PackedVector2Array()
	var fc := Vector2(25, -94 + y)
	for i in 10:
		var a := TAU * float(i) / 10.0 - PI * 0.5
		var r := 9.0 + sin(t * 17.0 + i * 1.7) * 2.5
		if i == 0:
			r = 16.0 + sin(t * 13.0) * 3.0
		fl.append(fc + Vector2(cos(a) * r * 0.75, sin(a) * r))
	ci.draw_circle(fc, 22, Color(1.0, 0.6, 0.2, 0.12))
	poly(ci, fl, Color(0.95, 0.45, 0.12), 6.0, 2.0, 0.5)
	ci.draw_colored_polygon(ell(fc + Vector2(0, 2), 4, 6, 10), Color(1.0, 0.88, 0.4))
	var hc := Vector2(2, -98 + y)
	var mo := PackedVector2Array([hc + Vector2(-12, -10), hc + Vector2(-12, -24), hc + Vector2(-5, -16), hc + Vector2(-2, -32),
		hc + Vector2(4, -17), hc + Vector2(10, -28), hc + Vector2(11, -12)])
	poly(ci, mo, Color(0.80, 0.24, 0.12), 7.0, 2.0, 0.6)
	blob(ci, hc, 14, 16, tan, 8.0)
	stroke(ci, hc + Vector2(-2, -9), hc + Vector2(6, -8), 2.5, 9.0)
	stroke(ci, hc + Vector2(9, -8), hc + Vector2(14, -9), 2.5, 10.0)
	_eyes(ci, hc + Vector2(6, -3), 4.5, sl, 2.4)
	ci.draw_arc(hc + Vector2(6, 6), 5, 0.2, PI - 0.2, 8, INK, 2.0, true)

static func _merchant(ci: CanvasItem, y: float, sw: float, sl: bool) -> void:
	var cloak := Color(0.36, 0.32, 0.27)
	blob(ci, Vector2(-8 + sw * 0.4, -3), 6, 3.5, INK, 1.0, 1.0)
	blob(ci, Vector2(8 - sw * 0.4, -3), 6, 3.5, INK, 2.0, 1.0)
	blob(ci, Vector2(-22, -62 + y), 16, 22, Color(0.62, 0.52, 0.36), 3.0)
	stroke(ci, Vector2(-30, -82 + y), Vector2(-18, -84 + y), 2.0, 4.0)
	quad(ci, Vector2(-15, -86 + y), Vector2(14, -86 + y), Vector2(23, -4), Vector2(-23, -4), cloak, 5.0)
	box(ci, Rect2(-14, -40, 9, 10), Color(0.50, 0.42, 0.30), 6.0, 1.5)
	box(ci, Rect2(6, -62 + y, 8, 8), Color(0.30, 0.36, 0.30), 7.0, 1.5)
	blob(ci, Vector2(16, -56 + y), 4.5, 4.5, Color(0.74, 0.70, 0.58), 8.0, 1.5)
	blob(ci, Vector2(20, -58 + y), 4, 4, GOLD, 9.0, 1.5)
	var hc := Vector2(3, -98 + y)
	blob(ci, hc, 18, 19, cloak.darkened(0.25), 10.0)
	blob(ci, hc + Vector2(5, 3), 10, 11, Color(0.76, 0.72, 0.60), 11.0)
	poly(ci, PackedVector2Array([hc + Vector2(11, -1), hc + Vector2(27, 7), hc + Vector2(11, 6)]), Color(0.76, 0.66, 0.56), 12.0, 1.8, 0.4)
	if sl:
		_eyes(ci, hc + Vector2(5, -3), 4.0, true, 2.0)
	else:
		ci.draw_circle(hc + Vector2(2, -3), 2.2, INK)
		ci.draw_circle(hc + Vector2(9, -3), 2.2, INK)
		ci.draw_circle(hc + Vector2(2.7, -3.6), 0.8, Color(1, 0.9, 0.4))
		ci.draw_circle(hc + Vector2(9.7, -3.6), 0.8, Color(1, 0.9, 0.4))
	ci.draw_arc(hc + Vector2(7, 9), 4, 0.2, PI - 0.6, 6, INK, 1.6, true)
	box(ci, Rect2(hc.x + 6, hc.y + 9, 2.5, 3), FACE, 13.0, 0.8)

# ------------------------------------------------------------ постройки

static func tent(ci: CanvasItem, t: float, night: float, r: float, wall_h: float, apex_h: float, ca: Color, cb: Color, n: int, door_w: float, label: String, sd: float) -> void:
	shadow(ci, Vector2(0, -12), r + 20, r * 0.16 + 10)
	var bulge := r * 0.1
	var apex := Vector2(0, -apex_h)
	var tops: Array = []
	var bots: Array = []
	for i in n + 1:
		var x := -r + 2.0 * r * float(i) / float(n)
		var e := sqrt(maxf(0.0, 1.0 - pow(x / r, 2.0)))
		bots.append(Vector2(x, -bulge + bulge * e))
		tops.append(Vector2(x, -bulge - wall_h + bulge * e))
	for i in n:
		poly(ci, PackedVector2Array([tops[i], tops[i + 1], apex]), ca if i % 2 == 0 else cb, sd + i, 2.0, 0.6)
	for i in n:
		quad(ci, tops[i], tops[i + 1], bots[i + 1], bots[i], (ca if i % 2 == 1 else cb).darkened(0.08), sd + 40 + i, 2.0)
	for i in n:
		var m: Vector2 = (tops[i] as Vector2).lerp(tops[i + 1], 0.5)
		var rr: float = (tops[i + 1].x - tops[i].x) * 0.5
		var sc := arc_pts(m, rr, rr * 0.6, 0.0, PI, 8)
		poly(ci, sc, (ca if i % 2 == 0 else cb), sd + 80 + i, 1.8, 0.3)
	var dh := wall_h * 0.72
	var door := PackedVector2Array([Vector2(-door_w, 0)])
	door.append_array(arc_pts(Vector2(0, -dh * 0.7), door_w, dh * 0.3, PI, TAU, 10))
	door.append(Vector2(door_w, 0))
	poly(ci, door, Color(0.10, 0.06, 0.05), sd + 120, 2.5, 0.5)
	if night > 0.05:
		var inner := PackedVector2Array([Vector2(-door_w * 0.6, 0)])
		inner.append_array(arc_pts(Vector2(0, -dh * 0.6), door_w * 0.6, dh * 0.22, PI, TAU, 8))
		inner.append(Vector2(door_w * 0.6, 0))
		ci.draw_colored_polygon(inner, Color(1.0, 0.65, 0.3, 0.55 * night))
	poly(ci, PackedVector2Array([Vector2(-door_w - 4, -dh), Vector2(-door_w * 0.2, -dh * 0.85), Vector2(-door_w - 2, -dh * 0.35)]), ca, sd + 130, 2.0, 0.5)
	poly(ci, PackedVector2Array([Vector2(door_w + 4, -dh), Vector2(door_w * 0.2, -dh * 0.85), Vector2(door_w + 2, -dh * 0.35)]), ca, sd + 131, 2.0, 0.5)
	stroke(ci, apex, apex + Vector2(0, -r * 0.2), 3.0, sd + 140)
	var fy := apex + Vector2(0, -r * 0.2)
	var wave := sin(t * 3.0) * 4.0
	poly(ci, PackedVector2Array([fy, fy + Vector2(r * 0.12, 6 + wave), fy + Vector2(0, r * 0.07)]), ca, sd + 150, 2.0, 0.3)
	for side in [-1.0, 1.0]:
		var end: Vector2 = tops[0] if side < 0.0 else tops[n]
		var pts := PackedVector2Array()
		for k in 9:
			var f := float(k) / 8.0
			pts.append(apex.lerp(end, f) + Vector2(0, sin(f * PI) * r * 0.12))
		ci.draw_polyline(pts, INK, 1.5, true)
		for k in range(1, 8):
			var col := LAMP if (k % 2 == 0) else Color(0.9, 0.4, 0.3)
			if night > 0.1:
				ci.draw_circle(pts[k], 7.0, Color(col, 0.25 * night))
			ci.draw_circle(pts[k], 3.0, col.lerp(Color(0.4, 0.35, 0.3), 1.0 - minf(1.0, night + 0.4)))
	if label != "":
		var sy := -bulge - wall_h + bulge - 8.0
		box(ci, Rect2(-r * 0.32, sy - 30, r * 0.64, 30), Color(0.20, 0.14, 0.10), sd + 160, 2.5)
		text_c(ci, Vector2(0, sy - 15), label, int(clampf(r * 0.06, 12, 22)), lit(CREAM, night * 0.6))

static func big_tent(ci: CanvasItem, t: float, night: float) -> void:
	tent(ci, t, night, 300.0, 175.0, 470.0, RED, CREAM, 14, 56.0, "ШАПИТО", 100.0)

static func small_tent(ci: CanvasItem, t: float, night: float) -> void:
	tent(ci, t, night, 115.0, 85.0, 240.0, Color(0.36, 0.20, 0.42), Color(0.16, 0.12, 0.20), 8, 26.0, "ГАДАНИЕ", 300.0)

static func wheel(ci: CanvasItem, c: Vector2, r: float, sd: float) -> void:
	ci.draw_arc(c, r, 0, TAU, 24, WOOD_D, 6.0, true)
	ci.draw_arc(c, r + 3, 0, TAU, 24, INK, 1.5, true)
	for i in 8:
		var a := TAU * float(i) / 8.0 + sd
		stroke(ci, c, c + Vector2(cos(a), sin(a)) * (r - 2), 2.0, sd + i, WOOD_D)
	blob(ci, c, 5, 5, WOOD, sd, 1.5)

static func wagon(ci: CanvasItem, t: float, night: float, o: Dictionary) -> void:
	var w := float(o.get("w", 220.0))
	var hw := w * 0.5
	var body: Color = o.get("body", Color(0.36, 0.45, 0.36))
	var roof: Color = o.get("roof", Color(0.45, 0.20, 0.18))
	var trim: Color = o.get("trim", GOLD)
	var sd := float(o.get("sd", 1.0))
	var variant := str(o.get("variant", "plain"))
	var level := int(o.get("level", 2))
	shadow(ci, Vector2(0, -6), hw + 14, 18)
	box(ci, Rect2(-hw + 6, -48, w - 12, 9), WOOD_D, sd)
	box(ci, Rect2(-hw, -152, w, 108), body, sd + 1)
	for i in range(1, 5):
		stroke(ci, Vector2(-hw + 4, -152 + i * 22), Vector2(hw - 4, -152 + i * 22), 1.2, sd + i, Color(INK, 0.3))
	var rp := PackedVector2Array()
	for i in 13:
		var f := float(i) / 12.0
		rp.append(Vector2(lerpf(-hw - 10, hw + 10, f), -150 - 38 * sin(PI * f)))
	rp.append(Vector2(hw + 10, -142))
	rp.append(Vector2(-hw - 10, -142))
	poly(ci, rp, roof, sd + 2, 2.5, 1.0)
	box(ci, Rect2(hw * 0.45, -206, 12, 26), Color(0.2, 0.18, 0.17), sd + 3, 2.0)
	for k in 3:
		var ph := fposmod(t * 0.35 + k * 0.33 + sd, 1.0)
		ci.draw_circle(Vector2(hw * 0.45 + 6 + sin(ph * 6.0 + sd) * 6.0, -212 - ph * 50), 5 + ph * 7, Color(0.75, 0.72, 0.68, 0.35 * (1.0 - ph)))
	var wave := PackedVector2Array()
	for i in 21:
		var f := float(i) / 20.0
		wave.append(Vector2(lerpf(-hw + 4, hw - 4, f), -146 + sin(f * PI * 10.0) * 3.0))
	ci.draw_polyline(wave, trim, 3.0, true)
	box(ci, Rect2(-22, -128, 44, 82), body.darkened(0.35), sd + 4)
	ci.draw_circle(Vector2(-14, -86), 2.5, GOLD)
	var lit_c := Color(0.32, 0.42, 0.48).lerp(LAMP, clampf(night * 1.2, 0, 1) * float(o.get("lit", 1.0)))
	for wx in [-hw * 0.6, hw * 0.6]:
		var wc := Vector2(wx, -102)
		if night > 0.1 and float(o.get("lit", 1.0)) > 0.0:
			ci.draw_circle(wc, 28, Color(1, 0.75, 0.4, 0.18 * night))
		blob(ci, wc, 17, 17, lit_c, sd + wx, 2.5)
		stroke(ci, wc + Vector2(-16, 0), wc + Vector2(16, 0), 2.0, sd + 5)
		stroke(ci, wc + Vector2(0, -16), wc + Vector2(0, 16), 2.0, sd + 6)
		poly(ci, PackedVector2Array([wc + Vector2(-16, -6), wc + Vector2(-6, -15), wc + Vector2(-12, 6)]), Color(0.75, 0.3, 0.3), sd + 7, 1.5, 0.3)
	if variant == "cage":
		for i in 9:
			var x := -hw + 12 + i * (w - 24) / 8.0
			if absf(x) < 26:
				continue
			stroke(ci, Vector2(x, -150), Vector2(x, -48), 4.0, sd + 20 + i, Color(0.22, 0.2, 0.2))
	if variant == "player":
		if level <= 1:
			box(ci, Rect2(-hw + 20, -70, 26, 18), Color(0.55, 0.48, 0.3), sd + 30, 1.8)
			box(ci, Rect2(hw - 50, -140, 22, 16), Color(0.5, 0.35, 0.35), sd + 31, 1.8)
			stroke(ci, Vector2(hw - 40, -60), Vector2(hw - 12, -80), 2.0, sd + 32)
		if level >= 2:
			box(ci, Rect2(-hw * 0.6 - 22, -80, 44, 12), WOOD, sd + 33, 2.0)
			for k in 4:
				ci.draw_circle(Vector2(-hw * 0.6 - 15 + k * 10, -84), 4, [Color(0.85, 0.3, 0.3), CREAM, Color(0.9, 0.7, 0.3), Color(0.6, 0.4, 0.7)][k])
		if level >= 3:
			var pts := PackedVector2Array()
			for k in 9:
				var f := float(k) / 8.0
				pts.append(Vector2(lerpf(-hw - 8, hw + 8, f), -186 + sin(f * PI) * 26))
			ci.draw_polyline(pts, INK, 1.5, true)
			for k in 8:
				var a: Vector2 = pts[k]
				var b2: Vector2 = pts[k + 1]
				ci.draw_colored_polygon(PackedVector2Array([a, b2, a.lerp(b2, 0.5) + Vector2(0, 14)]), [RED, CREAM, GOLD, Color(0.3, 0.5, 0.6)][k % 4])
	box(ci, Rect2(-26, -44, 52, 9), WOOD, sd + 8, 2.0)
	box(ci, Rect2(-20, -35, 40, 9), WOOD, sd + 9, 2.0)
	for wx in [-hw * 0.64, hw * 0.64]:
		wheel(ci, Vector2(wx, -27), 25, sd + wx * 0.01)
	var label := str(o.get("label", ""))
	if label != "":
		box(ci, Rect2(-46, -146, 92, 18), Color(0.18, 0.13, 0.10), sd + 10, 2.0)
		text_c(ci, Vector2(0, -137), label, 12, CREAM)

static func stall(ci: CanvasItem, t: float, night: float) -> void:
	shadow(ci, Vector2(0, -6), 120, 16)
	box(ci, Rect2(-98, -182, 196, 112), WOOD_D, 1.0)
	for i in 3:
		stroke(ci, Vector2(-92, -150 + i * 28), Vector2(92, -150 + i * 28), 3.0, 2.0 + i, WOOD)
	for i in 5:
		box(ci, Rect2(-86 + i * 13, -176, 10, 24), [RED, Color(0.3, 0.45, 0.5), CREAM, Color(0.4, 0.5, 0.3), GOLD][i], 3.0 + i, 1.5)
	blob(ci, Vector2(40, -134), 14, 12, Color(0.5, 0.52, 0.55), 8.0)
	stroke(ci, Vector2(28, -138), Vector2(18, -144), 3.0, 9.0)
	box(ci, Rect2(-40, -130, 12, 26), Color(0.30, 0.45, 0.35, 0.85), 10.0, 1.5)
	box(ci, Rect2(-24, -124, 10, 20), Color(0.55, 0.30, 0.25, 0.85), 11.0, 1.5)
	stroke(ci, Vector2(-96, -72), Vector2(-96, -196), 6.0, 12.0, WOOD)
	stroke(ci, Vector2(96, -72), Vector2(96, -196), 6.0, 13.0, WOOD)
	box(ci, Rect2(-104, -74, 208, 72), WOOD, 14.0)
	for i in range(1, 6):
		stroke(ci, Vector2(-104 + i * 34.6, -70), Vector2(-104 + i * 34.6, -6), 1.5, 15.0 + i, Color(INK, 0.35))
	blob(ci, Vector2(-60, -84), 12, 10, Color(0.55, 0.45, 0.30), 16.0)
	blob(ci, Vector2(10, -82), 9, 8, Color(0.62, 0.55, 0.45), 17.0)
	box(ci, Rect2(44, -96, 26, 20), Color(0.45, 0.25, 0.20), 18.0, 2.0)
	var n := 8
	for i in n:
		var x0 := -116.0 + 232.0 * i / n
		var x1 := -116.0 + 232.0 * (i + 1) / n
		var col := Color(0.30, 0.42, 0.32) if i % 2 == 0 else CREAM
		quad(ci, Vector2(x0 * 0.9, -210), Vector2(x1 * 0.9, -210), Vector2(x1, -178), Vector2(x0, -178), col, 20.0 + i, 2.0)
		poly(ci, arc_pts(Vector2((x0 + x1) * 0.5, -178), (x1 - x0) * 0.5, 9, 0, PI, 6), col, 30.0 + i, 1.8, 0.3)
	box(ci, Rect2(-66, -240, 132, 28), Color(0.20, 0.14, 0.10), 40.0)
	text_c(ci, Vector2(0, -226), "ЛАВКА ШНЫРЯ", 15, lit(CREAM, night * 0.5))
	stroke(ci, Vector2(86, -178), Vector2(86, -166), 1.5, 41.0)
	if night > 0.1:
		ci.draw_circle(Vector2(86, -156), 22, Color(1, 0.75, 0.4, 0.25 * night))
	box(ci, Rect2(80, -166, 12, 16), lit(Color(0.5, 0.45, 0.35), night), 42.0, 1.8)

static func tree(ci: CanvasItem, sd: float, night: float) -> void:
	var pine := h(sd + 7.0) > 0.55
	var hgt := 150.0 + h(sd) * 100.0
	shadow(ci, Vector2(0, -2), 34, 10)
	if pine:
		box(ci, Rect2(-6, -40, 12, 40), WOOD_D, sd, 2.0)
		var dark := Color(0.17, 0.24, 0.19).lerp(Color(0.25, 0.3, 0.22), h(sd + 2.0))
		for k in 4:
			var by := -30.0 - k * hgt * 0.2
			var wdt := 52.0 - k * 10.0
			var pts := PackedVector2Array([Vector2(-wdt, by), Vector2(-wdt * 0.55, by - 10), Vector2(-wdt * 0.7, by - 6),
				Vector2(0, by - hgt * 0.32), Vector2(wdt * 0.7, by - 6), Vector2(wdt * 0.55, by - 10), Vector2(wdt, by)])
			poly(ci, pts, dark.lightened(k * 0.04), sd + k * 3.0, 2.5, 2.0)
		return
	var lean := (h(sd + 1.0) - 0.5) * 50.0
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 7:
		var f := float(i) / 6.0
		var cx := lean * f * f + sin(f * 4.0 + sd) * 7.0
		var wd := lerpf(13.0, 2.5, f)
		left.append(Vector2(cx - wd, -hgt * f))
		right.append(Vector2(cx + wd, -hgt * f))
	right.reverse()
	left.append_array(right)
	var bark := Color(0.24, 0.19, 0.15)
	var tips: Array = []
	for k in 5:
		var f := 0.4 + 0.11 * k
		var base := Vector2(lean * f * f + sin(f * 4.0 + sd) * 7.0, -hgt * f)
		var dir := -1.0 if k % 2 == 0 else 1.0
		var tip := base + Vector2(dir * (30.0 + h(sd + k) * 30.0), -20.0 - h(sd + k * 2.0) * 30.0)
		stroke(ci, base, tip, 4.0 - k * 0.5, sd + k, bark)
		stroke(ci, tip, tip + Vector2(dir * 12.0, -14.0), 1.8, sd + k + 0.5, bark)
		tips.append(tip)
	poly(ci, left, bark, sd + 9.0, 2.5, 1.0)
	var leaf := Color(0.30, 0.33, 0.22).lerp(Color(0.42, 0.30, 0.18), h(sd + 4.0))
	for k in tips.size():
		if h(sd + k * 5.0) > 0.35:
			blob(ci, tips[k], 18 + h(sd + k) * 10, 13 + h(sd + k + 1) * 6, leaf, sd + 20 + k, 2.0)
	blob(ci, left[6] + Vector2(0, -8), 24, 18, leaf.darkened(0.05), sd + 30, 2.0)

static func bush(ci: CanvasItem, sd: float) -> void:
	shadow(ci, Vector2(0, -2), 30, 8)
	var c := Color(0.24, 0.30, 0.20).lerp(Color(0.32, 0.30, 0.18), h(sd))
	blob(ci, Vector2(-14, -14), 16, 13, c, sd)
	blob(ci, Vector2(14, -14), 15, 12, c.darkened(0.05), sd + 1)
	blob(ci, Vector2(0, -24), 17, 15, c.lightened(0.05), sd + 2)
	if h(sd + 5.0) > 0.5:
		for i in 4:
			ci.draw_circle(Vector2(-12 + i * 8, -20 + h(sd + i) * 10), 2.6, Color(0.7, 0.18, 0.2))

static func lantern(ci: CanvasItem, night: float, sd: float) -> void:
	shadow(ci, Vector2(0, -2), 10, 4)
	stroke(ci, Vector2(0, 0), Vector2(0, -96), 4.0, sd, Color(0.18, 0.16, 0.15))
	stroke(ci, Vector2(0, -92), Vector2(16, -94), 3.0, sd + 1, Color(0.18, 0.16, 0.15))
	if night > 0.05:
		ci.draw_circle(Vector2(16, -78), 26, Color(1, 0.75, 0.4, 0.22 * night))
	box(ci, Rect2(9, -90, 14, 20), lit(Color(0.42, 0.40, 0.35), night * 1.3), sd + 2, 2.0)
	poly(ci, PackedVector2Array([Vector2(7, -90), Vector2(25, -90), Vector2(16, -98)]), Color(0.18, 0.16, 0.15), sd + 3, 1.5, 0.3)

static func crate(ci: CanvasItem, sd: float) -> void:
	shadow(ci, Vector2(0, -2), 28, 8)
	box(ci, Rect2(-24, -42, 48, 42), WOOD, sd)
	stroke(ci, Vector2(-22, -40), Vector2(22, -2), 2.0, sd + 1, WOOD_D)
	stroke(ci, Vector2(22, -40), Vector2(-22, -2), 2.0, sd + 2, WOOD_D)

static func barrel(ci: CanvasItem, sd: float) -> void:
	shadow(ci, Vector2(0, -2), 22, 7)
	var pts := PackedVector2Array([Vector2(-15, 0), Vector2(-19, -22), Vector2(-15, -44), Vector2(15, -44), Vector2(19, -22), Vector2(15, 0)])
	poly(ci, pts, Color(0.48, 0.33, 0.20), sd, 2.5, 0.6)
	stroke(ci, Vector2(-18, -12), Vector2(18, -12), 2.5, sd + 1, Color(0.25, 0.22, 0.22))
	stroke(ci, Vector2(-18, -32), Vector2(18, -32), 2.5, sd + 2, Color(0.25, 0.22, 0.22))
	blob(ci, Vector2(0, -44), 15, 4, Color(0.38, 0.26, 0.16), sd + 3, 2.0)

static func hay(ci: CanvasItem, sd: float) -> void:
	shadow(ci, Vector2(0, -2), 40, 9)
	blob(ci, Vector2(0, -20), 36, 20, Color(0.72, 0.60, 0.32), sd)
	for i in 9:
		var x := -28.0 + i * 7.0
		stroke(ci, Vector2(x, -30 + h(sd + i) * 8), Vector2(x + 5, -10 - h(sd + i + 3) * 6), 1.2, sd + i, Color(0.5, 0.4, 0.2))

static func rock(ci: CanvasItem, sd: float) -> void:
	shadow(ci, Vector2(0, -1), 24, 7)
	var pts := PackedVector2Array([Vector2(-22, 0), Vector2(-18, -16), Vector2(-4, -24), Vector2(14, -20), Vector2(22, -6), Vector2(18, 0)])
	poly(ci, pts, Color(0.45, 0.43, 0.40).lerp(Color(0.38, 0.36, 0.40), h(sd)), sd, 2.5, 1.5)
	stroke(ci, Vector2(-6, -18), Vector2(4, -10), 1.5, sd + 1, Color(INK, 0.4))

static func board(ci: CanvasItem, sd: float, night: float) -> void:
	shadow(ci, Vector2(0, -2), 44, 8)
	stroke(ci, Vector2(-34, 0), Vector2(-34, -100), 5.0, sd, WOOD_D)
	stroke(ci, Vector2(34, 0), Vector2(34, -100), 5.0, sd + 1, WOOD_D)
	box(ci, Rect2(-44, -98, 88, 58), WOOD, sd + 2)
	poly(ci, PackedVector2Array([Vector2(-52, -98), Vector2(0, -122), Vector2(52, -98)]), Color(0.35, 0.22, 0.18), sd + 3, 2.0, 0.6)
	box(ci, Rect2(-36, -90, 26, 30), CREAM, sd + 4, 1.5)
	box(ci, Rect2(-4, -92, 30, 22), Color(0.85, 0.75, 0.6), sd + 5, 1.5)
	box(ci, Rect2(2, -66, 32, 20), Color(0.82, 0.66, 0.55), sd + 6, 1.5)
	for i in 3:
		stroke(ci, Vector2(-32, -84 + i * 8), Vector2(-14, -84 + i * 8), 1.0, sd + 7 + i, Color(INK, 0.5))

static func signpost(ci: CanvasItem, sd: float) -> void:
	shadow(ci, Vector2(0, -2), 12, 5)
	stroke(ci, Vector2(0, 0), Vector2(0, -110), 5.0, sd, WOOD_D)
	poly(ci, PackedVector2Array([Vector2(-4, -104), Vector2(60, -104), Vector2(72, -94), Vector2(60, -84), Vector2(-4, -84)]), WOOD, sd + 1, 2.0, 0.6)
	poly(ci, PackedVector2Array([Vector2(4, -78), Vector2(-60, -78), Vector2(-72, -68), Vector2(-60, -58), Vector2(4, -58)]), WOOD, sd + 2, 2.0, 0.6)
	text(ci, Vector2(4, -89), "Шатёр", 13, CREAM)
	text(ci, Vector2(-62, -63), "Лавка", 13, CREAM)

static func carousel(ci: CanvasItem, t: float, night: float, fixed: bool = false) -> void:
	shadow(ci, Vector2(0, -10), 140, 30)
	blob(ci, Vector2(0, -22), 128, 30, WOOD_D, 1.0)
	blob(ci, Vector2(0, -30), 124, 28, WOOD, 2.0)
	stroke(ci, Vector2(0, -30), Vector2(0, -205), 8.0, 3.0, GOLD.darkened(0.3) if not fixed else GOLD)
	if fixed:
		# лошадки кружатся и покачиваются
		for k in 4:
			var a := t * 0.6 + TAU * k / 4.0
			var x := cos(a) * 95.0
			var front := sin(a) > 0.0
			if front:
				continue
			var y := -74.0 + sin(t * 2.4 + k) * 8.0
			stroke(ci, Vector2(x, -36), Vector2(x * 0.95, -190), 3.0, k, GOLD)
			_horse(ci, Vector2(x, y), 1.0 if cos(a + 0.01) < cos(a) else -1.0, 5.0 + k)
		for k in 4:
			var a := t * 0.6 + TAU * k / 4.0
			if sin(a) <= 0.0:
				continue
			var x := cos(a) * 110.0
			var y := -62.0 + sin(t * 2.4 + k) * 8.0
			stroke(ci, Vector2(x, -30), Vector2(x * 0.95, -190), 3.0, k + 10, GOLD)
			_horse(ci, Vector2(x, y), 1.0 if cos(a + 0.01) < cos(a) else -1.0, 5.0 + k)
	else:
		for x in [-90.0, -40.0, 50.0, 95.0]:
			stroke(ci, Vector2(x, -36), Vector2(x * 0.95, -190), 3.0, x, GOLD.darkened(0.2))
		_horse(ci, Vector2(-40, -70), 1.0, 5.0)
		_horse(ci, Vector2(50, -78), -1.0, 6.0)
	var n := 10
	var apex := Vector2(0, -270)
	for i in n:
		var a0 := PI + PI * float(i) / n
		var a1 := PI + PI * float(i + 1) / n
		if i == 6 and not fixed:
			continue
		var p0 := Vector2(cos(a0) * 135, -196 - sin(a0) * -26)
		var p1 := Vector2(cos(a1) * 135, -196 - sin(a1) * -26)
		poly(ci, PackedVector2Array([p0, p1, apex]), RED if i % 2 == 0 else CREAM, 10.0 + i, 2.0, 0.6)
	stroke(ci, Vector2(-135, -196), Vector2(135, -196), 3.0, 30.0)
	if fixed:
		for i in 9:
			var x := -120.0 + i * 30.0
			var on := night > 0.1 and int(t * 3.0 + i) % 2 == 0
			if on:
				ci.draw_circle(Vector2(x, -192), 12, Color(1, 0.8, 0.45, 0.3 * night))
			ci.draw_circle(Vector2(x, -192), 3.5, LAMP if on else CREAM.darkened(0.2))
		_star(ci, apex + Vector2(0, -10), 12, GOLD, 31.0)
	else:
		_horse(ci, Vector2(120, -6), 1.0, 7.0, PI * 0.45)

## Стройплощадка: колышки, сложенные шесты, ящики и табличка
static func site(ci: CanvasItem, w: float, label: String, sd: float) -> void:
	var hw := w * 0.5
	for i in 12:
		var a := TAU * i / 12.0
		var p := Vector2(cos(a) * hw, sin(a) * hw * 0.28 - hw * 0.28)
		stroke(ci, p, p + Vector2(0, -22), 3.5, sd + i, WOOD_D)
		var a2 := TAU * (i + 1) / 12.0
		var p2 := Vector2(cos(a2) * hw, sin(a2) * hw * 0.28 - hw * 0.28)
		stroke(ci, p + Vector2(0, -16), p2 + Vector2(0, -16), 1.2, sd + i + 50, Color(0.85, 0.8, 0.65))
	for k in 5:
		var y := -hw * 0.28 + 10.0 + k * 7.0
		stroke(ci, Vector2(-hw * 0.6 + k * 6, y), Vector2(-hw * 0.05 + k * 4, y - 14), 7.0, sd + 20 + k, WOOD)
	for p in [Vector2(hw * 0.25, -hw * 0.2), Vector2(hw * 0.42, -hw * 0.16)]:
		shadow(ci, p + Vector2(0, -2), 28, 8)
		box(ci, Rect2(p.x - 24, p.y - 42, 48, 42), WOOD, sd + p.x)
		stroke(ci, p + Vector2(-22, -40), p + Vector2(22, -2), 2.0, sd + p.x + 1, WOOD_D)
	var roll := Vector2(hw * 0.05, -hw * 0.12)
	blob(ci, roll + Vector2(0, -14), 44, 16, RED.darkened(0.15), sd + 40)
	stroke(ci, roll + Vector2(-30, -20), roll + Vector2(30, -12), 2.0, sd + 41, CREAM)
	_sign(ci, Vector2(-hw * 0.55, -hw * 0.02), label, sd + 60)

static func _sign(ci: CanvasItem, p: Vector2, label: String, sd: float) -> void:
	stroke(ci, p, p + Vector2(0, -70), 4.0, sd, WOOD_D)
	var f := ThemeDB.fallback_font
	var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 18.0
	box(ci, Rect2(p.x - tw * 0.5, p.y - 92, tw, 26), Color(0.80, 0.72, 0.55), sd + 1, 2.0)
	text_c(ci, p + Vector2(0, -79), label, 13, INK)

## Тележка старьёвщика
static func cart(ci: CanvasItem, t: float, night: float) -> void:
	shadow(ci, Vector2(0, -6), 80, 12)
	stroke(ci, Vector2(60, -40), Vector2(110, -20), 4.0, 1.0, WOOD_D)
	box(ci, Rect2(-66, -86, 132, 50), WOOD, 2.0)
	for i in 3:
		stroke(ci, Vector2(-62, -76 + i * 14), Vector2(62, -76 + i * 14), 1.5, 3.0 + i, Color(INK, 0.35))
	blob(ci, Vector2(-34, -94), 16, 12, Color(0.55, 0.45, 0.30), 6.0)
	box(ci, Rect2(-10, -108, 22, 24), Color(0.45, 0.25, 0.20), 7.0, 2.0)
	blob(ci, Vector2(34, -96), 12, 10, Color(0.5, 0.52, 0.55), 8.0)
	stroke(ci, Vector2(-62, -86), Vector2(-62, -150), 4.0, 9.0, WOOD_D)
	stroke(ci, Vector2(62, -86), Vector2(62, -150), 4.0, 10.0, WOOD_D)
	var sway := sin(t * 1.3) * 1.5
	for i in 6:
		var x0 := -72.0 + 144.0 * i / 6.0
		var x1 := -72.0 + 144.0 * (i + 1) / 6.0
		var col := Color(0.30, 0.42, 0.32) if i % 2 == 0 else CREAM
		quad(ci, Vector2(x0 * 0.85, -170), Vector2(x1 * 0.85, -170), Vector2(x1, -146 + sway), Vector2(x0, -146 + sway), col, 11.0 + i, 2.0)
	wheel(ci, Vector2(-40, -26), 24, 12.0)
	wheel(ci, Vector2(40, -26), 24, 13.0)
	box(ci, Rect2(-40, -192, 80, 20), Color(0.20, 0.14, 0.10), 14.0, 2.0)
	text_c(ci, Vector2(0, -182), "ШНЫРЬ", 13, lit(CREAM, night * 0.5))
	if night > 0.1:
		ci.draw_circle(Vector2(66, -138), 18, Color(1, 0.75, 0.4, 0.25 * night))
	box(ci, Rect2(60, -146, 12, 14), lit(Color(0.5, 0.45, 0.35), night), 15.0, 1.8)

## Размеченный участок под фургон нового жителя
static func plot(ci: CanvasItem, label: String, sd: float, ghost: Color = Color(0, 0, 0, 0)) -> void:
	var r := Rect2(-120, -60, 240, 66)
	if ghost.a > 0.0:
		ci.draw_colored_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), ghost)
	else:
		ci.draw_colored_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), Color(0.35, 0.27, 0.18, 0.35))
	var cs := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		stroke(ci, cs[i] + Vector2(0, -10), cs[(i + 1) % 4] + Vector2(0, -10), 1.5, sd + i, Color(0.88, 0.82, 0.66))
	for i in 4:
		stroke(ci, cs[i], cs[i] + Vector2(0, -24), 4.0, sd + 10 + i, WOOD_D)
		ci.draw_circle(cs[i] + Vector2(0, -12), 3.0, RED)
	if label != "":
		_sign(ci, Vector2(0, -60), label, sd + 20)

static func flowers(ci: CanvasItem, sd: float) -> void:
	shadow(ci, Vector2(0, -2), 34, 9)
	blob(ci, Vector2(0, -8), 32, 11, Color(0.32, 0.24, 0.16), sd)
	var cols := [RED, Color(0.85, 0.75, 0.35), Color(0.7, 0.45, 0.7), CREAM]
	for i in 9:
		var p := Vector2(-24 + i * 6, -12 - h(sd + i) * 14)
		stroke(ci, Vector2(p.x, -6), p, 1.5, sd + i, Color(0.28, 0.4, 0.22))
		blob(ci, p, 5, 4.5, cols[i % 4], sd + i + 20, 1.5)
		ci.draw_circle(p, 1.4, INK)

static func bench(ci: CanvasItem, sd: float) -> void:
	shadow(ci, Vector2(0, -2), 56, 9)
	for x in [-44.0, 44.0]:
		stroke(ci, Vector2(x, 0), Vector2(x, -24), 4.0, sd + x, WOOD_D)
	box(ci, Rect2(-56, -30, 112, 10), WOOD, sd)
	box(ci, Rect2(-56, -56, 112, 10), Color(0.45, 0.25, 0.20), sd + 1)
	for x in [-44.0, 44.0]:
		stroke(ci, Vector2(x, -30), Vector2(x, -56), 3.0, sd + x + 3, WOOD_D)

static func flag(ci: CanvasItem, t: float, sd: float) -> void:
	shadow(ci, Vector2(0, -2), 12, 5)
	stroke(ci, Vector2(0, 0), Vector2(0, -150), 4.0, sd, WOOD_D)
	ci.draw_circle(Vector2(0, -152), 4.0, GOLD)
	var pts := PackedVector2Array()
	for i in 6:
		var f := float(i) / 5.0
		pts.append(Vector2(f * 56.0, -146 + sin(t * 3.0 - f * 4.0) * 4.0 * f))
	for i in 6:
		var f := 1.0 - float(i) / 5.0
		pts.append(Vector2(f * 56.0, -120 + sin(t * 3.0 - f * 4.0) * 4.0 * f - f * 10.0))
	poly(ci, pts, RED, sd + 1, 2.0, 0.0)
	_star(ci, Vector2(20, -136), 6, GOLD, sd + 2)

## Колышки — значок
static func stakes_icon(ci: CanvasItem) -> void:
	for i in 3:
		var x := -10.0 + i * 10.0
		poly(ci, PackedVector2Array([Vector2(x - 3, -14), Vector2(x + 3, -14), Vector2(x + 3, 6), Vector2(x, 14), Vector2(x - 3, 6)]), WOOD, 40.0 + i, 1.8, 0.2)
	stroke(ci, Vector2(-14, -6), Vector2(14, -2), 1.5, 44.0, CREAM)
	stroke(ci, Vector2(-14, -2), Vector2(14, -10), 1.5, 45.0, CREAM)

## Уличный декор по виду реквизита
static func decor(ci: CanvasItem, prop: String, t: float, night: float, sd: float) -> void:
	match prop:
		"lantern": lantern(ci, night, sd)
		"crate": crate(ci, sd)
		"barrel": barrel(ci, sd)
		"hay": hay(ci, sd)
		"bush": bush(ci, sd)
		"flowers": flowers(ci, sd)
		"bench": bench(ci, sd)
		"flag": flag(ci, t, sd)

static func _horse(ci: CanvasItem, c: Vector2, dir: float, sd: float, rot: float = 0.0) -> void:
	ci.draw_set_transform(c, rot, Vector2(dir, 1))
	blob(ci, Vector2(0, 0), 22, 11, CREAM, sd)
	blob(ci, Vector2(22, -14), 8, 12, CREAM, sd + 1)
	blob(ci, Vector2(28, -22), 9, 6, CREAM, sd + 2)
	stroke(ci, Vector2(-12, 8), Vector2(-14, 24), 3.0, sd + 3)
	stroke(ci, Vector2(12, 8), Vector2(14, 24), 3.0, sd + 4)
	poly(ci, PackedVector2Array([Vector2(16, -24), Vector2(22, -30), Vector2(10, -8)]), RED, sd + 5, 1.5, 0.3)
	ci.draw_circle(Vector2(28, -24), 1.6, INK)
	reset(ci)

static func fence_row(ci: CanvasItem, length: float, sd: float) -> void:
	var n := int(length / 64.0)
	for i in n + 1:
		var x := i * 64.0
		stroke(ci, Vector2(x, 0), Vector2(x + (h(sd + i) - 0.5) * 6.0, -46), 5.0, sd + i, WOOD_D)
	stroke(ci, Vector2(0, -34), Vector2(n * 64.0, -34), 3.5, sd + 100, WOOD)
	stroke(ci, Vector2(0, -16), Vector2(n * 64.0, -16), 3.5, sd + 101, WOOD)

# ------------------------------------------------------------ предметы

static func icon(ci: CanvasItem, id: String, pos: Vector2, sc: float, t: float = 0.0) -> void:
	if id.begins_with("f_"):
		furniture(ci, id, pos + Vector2(0, 18 * sc), sc * 0.42, t, 0.0, true)
		return
	if id.begins_with("d_"):
		var pr := str(DB.item(id).get("prop", ""))
		var k := 0.17 if pr in ["lantern", "flag"] else 0.32
		tf(ci, pos + Vector2(0, 16 * sc), sc * k)
		decor(ci, pr, t, 0.0, 3.0)
		reset(ci)
		return
	if id == "plot_kit":
		tf(ci, pos, sc)
		stakes_icon(ci)
		reset(ci)
		return
	tf(ci, pos, sc)
	match id:
		"popcorn":
			for p in [Vector2(-6, -10), Vector2(3, -12), Vector2(9, -8), Vector2(-2, -15), Vector2(-9, -6)]:
				blob(ci, p, 5, 4.5, Color(0.95, 0.88, 0.62), p.x, 1.5)
			quad(ci, Vector2(-11, -6), Vector2(11, -6), Vector2(8, 15), Vector2(-8, 15), CREAM, 1.0, 2.0)
			for x in [-5.0, 0.5, 6.0]:
				stroke(ci, Vector2(x, -4), Vector2(x * 0.75, 13), 3.0, x, Color(0.75, 0.2, 0.18))
		"confetti":
			var cols := [RED, Color(0.3, 0.5, 0.65), GOLD, Color(0.45, 0.6, 0.35), Color(0.7, 0.4, 0.65), CREAM]
			for i in 7:
				var c := Vector2(h(i) * 26 - 13, h(i + 9) * 24 - 12)
				var a := h(i + 3) * PI
				var d := Vector2(cos(a), sin(a))
				var e := d.orthogonal()
				ci.draw_colored_polygon(PackedVector2Array([c - d * 4 - e * 2.5, c + d * 4 - e * 2.5, c + d * 4 + e * 2.5, c - d * 4 + e * 2.5]), cols[i % 6])
		"balloon":
			stroke(ci, Vector2(0, 4), Vector2(4, 16), 1.5, 2.0)
			var pts := PackedVector2Array([Vector2(-12, -2), Vector2(-8, -12), Vector2(0, -9), Vector2(6, -14), Vector2(12, -4), Vector2(8, 4), Vector2(-4, 6)])
			poly(ci, pts, Color(0.75, 0.22, 0.2), 3.0, 2.0, 0.6)
		"button":
			blob(ci, Vector2.ZERO, 13, 13, Color(0.30, 0.52, 0.58), 4.0)
			ci.draw_arc(Vector2.ZERO, 9, 0, TAU, 16, Color(INK, 0.5), 1.5, true)
			for p in [Vector2(-3, -3), Vector2(3, -3), Vector2(-3, 3), Vector2(3, 3)]:
				ci.draw_circle(p, 1.8, INK)
		"ticket":
			box(ci, Rect2(-16, -9, 32, 18), CREAM, 5.0, 2.0)
			box(ci, Rect2(-16, -9, 9, 18), RED, 6.0, 1.5)
			for i in 3:
				stroke(ci, Vector2(-3, -4 + i * 4), Vector2(12, -4 + i * 4), 1.0, 7.0 + i, Color(INK, 0.5))
		"feather":
			var pts := PackedVector2Array([Vector2(-12, 12), Vector2(-8, 0), Vector2(0, -10), Vector2(10, -15), Vector2(6, -4), Vector2(-2, 6)])
			poly(ci, pts, Color(0.86, 0.62, 0.70), 8.0, 2.0, 0.6)
			stroke(ci, Vector2(-14, 15), Vector2(9, -13), 1.5, 9.0)
		"horseshoe":
			ci.draw_arc(Vector2(0, -2), 10, -0.1 * PI, 1.1 * PI, 14, INK, 9.0, true)
			ci.draw_arc(Vector2(0, -2), 10, -0.1 * PI, 1.1 * PI, 14, Color(0.6, 0.6, 0.62), 5.5, true)
			for a in [0.2, 0.5, 0.8]:
				ci.draw_circle(Vector2(0, -2) + Vector2(cos(a * PI), sin(a * PI)) * 10, 1.2, INK)
		"old_pin":
			ci.draw_set_transform(pos, 0.5, Vector2(sc, sc))
			var pts := PackedVector2Array([Vector2(-2, -16), Vector2(2, -16), Vector2(3, -6), Vector2(7, 4), Vector2(6, 13), Vector2(-6, 13), Vector2(-7, 4), Vector2(-3, -6)])
			poly(ci, pts, CREAM, 10.0, 2.0, 0.4)
			stroke(ci, Vector2(-6, 6), Vector2(6, 6), 3.0, 11.0, RED)
			blob(ci, Vector2(0, -17), 3, 3, RED, 12.0, 1.5)
		"glow_mushroom":
			var g := 0.7 + sin(t * 2.5) * 0.2
			ci.draw_circle(Vector2(0, -4), 16, Color(0.5, 1.0, 0.6, 0.15 * g))
			quad(ci, Vector2(-3, -4), Vector2(3, -4), Vector2(4, 12), Vector2(-4, 12), CREAM, 13.0, 1.8)
			poly(ci, arc_pts(Vector2(0, -3), 12, 10, PI, TAU, 10), Color(0.45, 0.85, 0.55, 0.95), 14.0, 2.0, 0.4)
			ci.draw_circle(Vector2(-4, -8), 1.8, Color(0.9, 1, 0.9))
			ci.draw_circle(Vector2(4, -7), 1.4, Color(0.9, 1, 0.9))
		"moth":
			var flap := 0.6 + absf(sin(t * 9.0)) * 0.4
			for s in [-1.0, 1.0]:
				blob(ci, Vector2(8 * s * flap, -3), 8 * flap, 6, Color(0.86, 0.84, 0.74), 15.0 + s, 1.5)
				blob(ci, Vector2(6 * s * flap, 5), 5 * flap, 4, Color(0.78, 0.76, 0.68), 16.0 + s, 1.5)
				ci.draw_circle(Vector2(8 * s * flap, -3), 1.8, Color(0.4, 0.35, 0.5))
			stroke(ci, Vector2(0, -8), Vector2(0, 8), 3.0, 17.0)
		"rose":
			stroke(ci, Vector2(0, 0), Vector2(-3, 16), 2.0, 18.0, Color(0.25, 0.4, 0.22))
			blob(ci, Vector2(-5, 8), 4, 2.5, Color(0.3, 0.45, 0.25), 19.0, 1.2)
			blob(ci, Vector2(0, -4), 9, 8, Color(0.70, 0.14, 0.18), 20.0, 2.0)
			ci.draw_arc(Vector2(0, -4), 4, 0, PI * 1.6, 8, INK, 1.4, true)
		_:
			blob(ci, Vector2.ZERO, 10, 10, CREAM, 21.0)
	reset(ci)

# ------------------------------------------------------------ мебель

static func furniture(ci: CanvasItem, id: String, pos: Vector2, sc: float, t: float = 0.0, night: float = 0.0, as_icon: bool = false) -> void:
	tf(ci, pos, sc)
	if not as_icon:
		var size: Vector2i = DB.item(id).get("size", Vector2i(1, 1))
		if not bool(DB.item(id).get("flat", false)):
			shadow(ci, Vector2(0, -4), size.x * 30.0, 9)
	match id:
		"f_stool":
			blob(ci, Vector2(0, -40), 24, 8, RED, 1.0)
			quad(ci, Vector2(-24, -40), Vector2(24, -40), Vector2(22, -4), Vector2(-22, -4), RED, 2.0)
			var zz := PackedVector2Array()
			for i in 9:
				zz.append(Vector2(-22 + i * 5.5, -28 + (6 if i % 2 == 0 else -6)))
			ci.draw_polyline(zz, CREAM, 3.0, true)
			blob(ci, Vector2(0, -40), 23, 7, Color(0.75, 0.3, 0.25), 3.0, 2.0)
		"f_table":
			quad(ci, Vector2(-26, -46), Vector2(26, -46), Vector2(24, -4), Vector2(-24, -4), Color(0.28, 0.40, 0.55), 1.0)
			for i in 5:
				stroke(ci, Vector2(-24 + i * 12, -44), Vector2(-24 + ((i + 1) * 12 % 60), -6), 1.5, 2.0 + i, GOLD)
			blob(ci, Vector2(0, -46), 27, 9, CREAM, 3.0)
			blob(ci, Vector2(6, -52), 6, 5, Color(0.9, 0.9, 0.85), 4.0, 1.5)
		"f_plant":
			quad(ci, Vector2(-12, -30), Vector2(12, -30), Vector2(10, -2), Vector2(-10, -2), Color(0.55, 0.65, 0.62, 0.8), 1.0, 2.0)
			for i in 5:
				var a := -PI * 0.5 + (i - 2) * 0.35
				var tip := Vector2(0, -30) + Vector2(cos(a), sin(a)) * (30 + h(i) * 14)
				stroke(ci, Vector2(0, -28), tip, 1.8, 2.0 + i, Color(0.45, 0.38, 0.22))
				blob(ci, tip, 5, 4, [Color(0.7, 0.45, 0.3), Color(0.6, 0.5, 0.35), Color(0.65, 0.35, 0.4)][i % 3], 3.0 + i, 1.5)
		"f_poster":
			stroke(ci, Vector2(-18, 0), Vector2(-10, -80), 3.0, 1.0, WOOD_D)
			stroke(ci, Vector2(18, 0), Vector2(10, -80), 3.0, 2.0, WOOD_D)
			box(ci, Rect2(-24, -92, 48, 62), CREAM, 3.0)
			blob(ci, Vector2(0, -70), 11, 11, FACE, 4.0, 1.8)
			ci.draw_circle(Vector2(0, -68), 3.5, RED)
			box(ci, Rect2(-18, -50, 36, 12), RED, 5.0, 1.5)
		"f_lamp":
			var g := 0.85 + sin(t * 5.0) * 0.05
			if not as_icon:
				ci.draw_circle(Vector2(0, -50), 30, Color(1, 0.78, 0.4, 0.15 * g))
			quad(ci, Vector2(-16, -24), Vector2(16, -24), Vector2(12, -2), Vector2(-12, -2), WOOD, 1.0, 2.0)
			blob(ci, Vector2(0, -30), 10, 7, GOLD.darkened(0.2), 2.0, 2.0)
			quad(ci, Vector2(-8, -36), Vector2(8, -36), Vector2(10, -62), Vector2(-10, -62), Color(1, 0.85, 0.55, 0.85 * g), 3.0, 2.0)
			blob(ci, Vector2(0, -64), 8, 4, GOLD.darkened(0.3), 4.0, 1.8)
		"f_rug":
			var pts := PackedVector2Array([Vector2(-66, -4), Vector2(66, -4), Vector2(58, -128), Vector2(-58, -128)])
			poly(ci, pts, Color(0.55, 0.22, 0.2), 1.0, 2.5, 1.0)
			for i in 5:
				var f := (i + 0.5) / 5.0
				var y := lerpf(-10, -122, f)
				var hw := lerpf(64, 56, f)
				stroke(ci, Vector2(-hw, y), Vector2(hw, y), 7.0, 2.0 + i, CREAM if i % 2 == 0 else GOLD.darkened(0.1))
		"f_trunk":
			box(ci, Rect2(-56, -46, 112, 44), Color(0.45, 0.28, 0.18), 1.0)
			poly(ci, arc_pts(Vector2(0, -46), 56, 18, PI, TAU, 10), Color(0.50, 0.32, 0.2), 2.0, 2.5, 0.6)
			for x in [-50.0, 50.0]:
				box(ci, Rect2(x - 6, -60, 12, 58), Color(0.35, 0.33, 0.32), x, 1.8)
			box(ci, Rect2(-8, -50, 16, 14), GOLD, 3.0, 1.8)
		"f_bed":
			box(ci, Rect2(-62, -44, 124, 30), WOOD_D, 1.0)
			stroke(ci, Vector2(-60, -14), Vector2(-60, -2), 4.0, 2.0, WOOD_D)
			stroke(ci, Vector2(60, -14), Vector2(60, -2), 4.0, 3.0, WOOD_D)
			box(ci, Rect2(-62, -74, 10, 60), WOOD_D, 4.0, 2.0)
			box(ci, Rect2(-52, -56, 110, 16), CREAM, 5.0, 2.0)
			blob(ci, Vector2(-38, -60), 13, 7, Color(0.92, 0.9, 0.85), 6.0, 2.0)
			for i in 4:
				box(ci, Rect2(-20 + i * 19, -62, 19, 20), [RED, Color(0.3, 0.45, 0.55), GOLD, Color(0.4, 0.55, 0.35)][i], 7.0 + i, 1.5)
		"f_mirror":
			box(ci, Rect2(-56, -46, 112, 44), WOOD, 1.0)
			box(ci, Rect2(-40, -112, 80, 62), WOOD_D, 2.0)
			box(ci, Rect2(-32, -104, 64, 48), Color(0.62, 0.70, 0.74), 3.0, 1.8)
			stroke(ci, Vector2(-20, -96), Vector2(-4, -70), 2.0, 4.0, Color(1, 1, 1, 0.5))
			for i in 8:
				var a := PI + PI * float(i) / 7.0
				var p := Vector2(0, -80) + Vector2(cos(a) * 42, sin(a) * 34)
				ci.draw_circle(p, 3.2, LAMP)
			blob(ci, Vector2(30, -50), 6, 4, RED, 5.0, 1.5)
		"f_unicycle":
			wheel(ci, Vector2(0, -20), 18, 1.0)
			stroke(ci, Vector2(0, -20), Vector2(2, -70), 3.5, 2.0, Color(0.5, 0.5, 0.52))
			blob(ci, Vector2(2, -72), 12, 5, RED, 3.0, 2.0)
		"f_wardrobe":
			box(ci, Rect2(-56, -140, 112, 138), Color(0.38, 0.24, 0.18), 1.0)
			box(ci, Rect2(-50, -132, 48, 122), Color(0.45, 0.30, 0.22), 2.0, 2.0)
			box(ci, Rect2(4, -132, 48, 122), Color(0.45, 0.30, 0.22), 3.0, 2.0)
			poly(ci, PackedVector2Array([Vector2(-2, -120), Vector2(14, -110), Vector2(10, -60), Vector2(-2, -64)]), Color(0.8, 0.4, 0.6), 4.0, 1.5, 0.4)
			ci.draw_circle(Vector2(-8, -70), 3, GOLD)
			ci.draw_circle(Vector2(10, -70), 3, GOLD)
			poly(ci, PackedVector2Array([Vector2(-60, -140), Vector2(0, -156), Vector2(60, -140)]), Color(0.32, 0.2, 0.15), 5.0, 2.0, 0.5)
		"f_gramophone":
			box(ci, Rect2(-24, -32, 48, 30), WOOD, 1.0)
			stroke(ci, Vector2(8, -32), Vector2(12, -58), 3.0, 2.0, GOLD.darkened(0.2))
			var horn := PackedVector2Array([Vector2(10, -56), Vector2(4, -84), Vector2(18, -98), Vector2(36, -94), Vector2(40, -78), Vector2(16, -56)])
			poly(ci, horn, GOLD, 3.0, 2.5, 0.8)
			blob(ci, Vector2(-6, -34), 15, 4, INK.lightened(0.1), 4.0, 1.5)
			if not as_icon:
				var ph := fposmod(t * 0.5, 1.0)
				text(ci, Vector2(40 + ph * 20, -100 - ph * 30), "♪", 18, Color(INK, 1.0 - ph))
		"f_cannon":
			wheel(ci, Vector2(-26, -22), 20, 1.0)
			var barrel := PackedVector2Array([Vector2(-40, -36), Vector2(50, -76), Vector2(58, -60), Vector2(-34, -20)])
			poly(ci, barrel, Color(0.55, 0.20, 0.18), 2.0, 2.5, 0.8)
			blob(ci, Vector2(54, -68), 7, 10, Color(0.25, 0.2, 0.2), 3.0, 2.0)
			_star(ci, Vector2(6, -46), 8, GOLD, 4.0)
			wheel(ci, Vector2(22, -22), 20, 5.0)
		"f_kettlebell":
			ci.draw_arc(Vector2(0, -44), 13, PI, TAU, 12, INK, 8.0, true)
			ci.draw_arc(Vector2(0, -44), 13, PI, TAU, 12, Color(0.25, 0.24, 0.24), 4.0, true)
			blob(ci, Vector2(0, -22), 22, 20, Color(0.22, 0.21, 0.21), 1.0)
			text_c(ci, Vector2(0, -22), "100", 13, CREAM)
		"f_crystal":
			var g := 0.75 + sin(t * 3.0) * 0.2
			quad(ci, Vector2(-16, -14), Vector2(16, -14), Vector2(20, -2), Vector2(-20, -2), Color(0.3, 0.18, 0.32), 1.0, 2.0)
			if not as_icon:
				ci.draw_circle(Vector2(0, -34), 34, Color(0.6, 0.8, 1, 0.15 * g))
			blob(ci, Vector2(0, -34), 19, 19, Color(0.68, 0.84, 0.92, 0.9), 2.0)
			ci.draw_circle(Vector2(-6, -40), 4, Color(1, 1, 1, 0.7))
			ci.draw_arc(Vector2(2, -32), 8, t, t + PI, 8, Color(0.5, 0.4, 0.8, 0.6), 2.0, true)
		"f_torch":
			stroke(ci, Vector2(0, -2), Vector2(0, -70), 5.0, 1.0, WOOD_D)
			blob(ci, Vector2(0, -2), 14, 4, WOOD_D, 2.0, 2.0)
			var fl := PackedVector2Array()
			for i in 9:
				var a := TAU * float(i) / 9.0 - PI * 0.5
				var r := 9.0 + sin(t * 15.0 + i * 2.0) * 2.0
				if i == 0:
					r = 18.0 + sin(t * 11.0) * 3.0
				fl.append(Vector2(0, -80) + Vector2(cos(a) * r * 0.7, sin(a) * r))
			if not as_icon:
				ci.draw_circle(Vector2(0, -80), 30, Color(1, 0.6, 0.2, 0.15))
			poly(ci, fl, Color(0.95, 0.5, 0.15), 3.0, 2.0, 0.3)
			ci.draw_colored_polygon(ell(Vector2(0, -78), 4, 6, 10), Color(1, 0.9, 0.5))
		"f_star":
			stroke(ci, Vector2(0, -2), Vector2(0, -50), 4.0, 1.0, WOOD_D)
			box(ci, Rect2(-16, -12, 32, 10), WOOD, 2.0, 2.0)
			if not as_icon:
				ci.draw_circle(Vector2(0, -74), 36, Color(1, 0.85, 0.3, 0.12 + sin(t * 2.0) * 0.04))
			_star(ci, Vector2(0, -74), 28, GOLD, 3.0)
		_:
			box(ci, Rect2(-20, -40, 40, 38), CREAM, 9.0)
	reset(ci)

static func _star(ci: CanvasItem, c: Vector2, r: float, col: Color, sd: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + TAU * float(i) / 10.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	poly(ci, pts, col, sd, 2.5, 0.5)

static func heart(ci: CanvasItem, c: Vector2, s: float, fill: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		var x := 16.0 * pow(sin(a), 3.0)
		var y := -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))
		pts.append(c + Vector2(x, y) * s / 16.0)
	ci.draw_colored_polygon(pts, fill)
	var cl := PackedVector2Array(pts)
	cl.append(pts[0])
	ci.draw_polyline(cl, INK, 1.5, true)
