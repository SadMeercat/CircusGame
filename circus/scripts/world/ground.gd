extends Node2D
## Земля лагеря: трава, тропинки, опилки, ограда на заднем плане. Рисуется один раз.

const Art = preload("res://scripts/art/art.gd")

var map_rect := Rect2()
var fence_rect := Rect2()
var paths: Array = []
var ring_center := Vector2.ZERO

func _ready() -> void:
	z_index = -10

func _draw() -> void:
	var outer := map_rect.grow(900)
	draw_rect(outer, Color(0.19, 0.18, 0.14))
	var base := Color(0.44, 0.40, 0.28)
	draw_rect(fence_rect.grow(40), base)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	# пятна земли и травы
	for i in 420:
		var p := Vector2(rng.randf_range(outer.position.x, outer.end.x), rng.randf_range(outer.position.y, outer.end.y))
		var inside := fence_rect.grow(30).has_point(p)
		var c := Color(0.50, 0.45, 0.30) if rng.randf() < 0.5 else Color(0.36, 0.36, 0.24)
		if not inside:
			c = Color(0.15, 0.15, 0.12) if rng.randf() < 0.5 else Color(0.24, 0.22, 0.16)
		c.a = 0.35
		var ry := rng.randf_range(20, 60)
		draw_colored_polygon(Art.wob(Art.ell(p, rng.randf_range(40, 140), ry, 14), float(i), ry * 0.12), c)
	# опилки у шатра
	draw_colored_polygon(Art.wob(Art.ell(ring_center, 360, 140, 32), 5.0, 14.0), Color(0.60, 0.50, 0.34, 0.55))
	draw_colored_polygon(Art.wob(Art.ell(ring_center + Vector2(0, 20), 250, 90, 28), 6.0, 12.0), Color(0.68, 0.57, 0.38, 0.45))
	# тропинки
	for path in paths:
		var pts := PackedVector2Array(path)
		draw_polyline(pts, Color(0.36, 0.29, 0.20), 86.0, true)
		draw_polyline(pts, Color(0.56, 0.46, 0.32), 70.0, true)
		for p in pts:
			draw_circle(p, 35.0, Color(0.56, 0.46, 0.32))
		for k in range(pts.size() - 1):
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[k + 1]
			var n := int(a.distance_to(b) / 40.0)
			for j in n:
				var p2 := a.lerp(b, float(j) / maxf(1.0, float(n))) + Vector2(rng.randf_range(-26, 26), rng.randf_range(-20, 20))
				draw_circle(p2, rng.randf_range(2, 5), Color(0.40, 0.33, 0.24, 0.7))
	# травинки
	for i in 1400:
		var p := Vector2(rng.randf_range(outer.position.x, outer.end.x), rng.randf_range(outer.position.y, outer.end.y))
		var inside := fence_rect.has_point(p)
		var c := Color(0.28, 0.30, 0.18) if inside else Color(0.10, 0.11, 0.08)
		var hgt := rng.randf_range(7, 15)
		draw_line(p, p + Vector2(-4, -hgt), c, 2.0, true)
		draw_line(p, p + Vector2(1, -hgt * 1.2), c, 2.0, true)
		draw_line(p, p + Vector2(5, -hgt * 0.8), c, 2.0, true)
	# цветочки и камешки
	for i in 160:
		var p := Vector2(rng.randf_range(fence_rect.position.x, fence_rect.end.x), rng.randf_range(fence_rect.position.y, fence_rect.end.y))
		if rng.randf() < 0.5:
			draw_circle(p, 3.0, [Color(0.75, 0.68, 0.45), Color(0.62, 0.40, 0.45), Color(0.68, 0.70, 0.72)][i % 3])
			draw_circle(p, 1.2, Color(0.35, 0.25, 0.15))
		else:
			draw_colored_polygon(Art.ell(p, 4, 2.5, 8), Color(0.38, 0.36, 0.32))
	# задняя и боковые ограды
	var fr := fence_rect
	_fence_line(Vector2(fr.position.x, fr.position.y), Vector2(fr.end.x, fr.position.y))
	_fence_line(Vector2(fr.position.x, fr.position.y), Vector2(fr.position.x, fr.end.y))
	_fence_line(Vector2(fr.end.x, fr.position.y), Vector2(fr.end.x, fr.end.y))

func _fence_line(a: Vector2, b: Vector2) -> void:
	var n := int(a.distance_to(b) / 64.0)
	var dir := (b - a) / maxf(1.0, float(n))
	for i in n + 1:
		var p := a + dir * i
		Art.stroke(self, p, p + Vector2((Art.h(i) - 0.5) * 6.0, -46), 5.0, float(i), Art.WOOD_D)
	Art.stroke(self, a + Vector2(0, -34), b + Vector2(0, -34), 3.5, 1.0, Art.WOOD)
	Art.stroke(self, a + Vector2(0, -16), b + Vector2(0, -16), 3.5, 2.0, Art.WOOD)
