extends Control
## Основа номеров на манеже: тёмный шатёр, прожектор, зрители, счёт и таймер.

const Art = preload("res://scripts/art/art.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")

signal finished(score: int)

var title := ""
var hint := ""
var t := 0.0
var duration := 40.0
var score := 0
var running := false
var ended := false
var countdown := 3.0
var feedback: Array = [] # [text, pos, age, color]
var cheer := 0.0

func _base_ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE

func pop(text: String, pos: Vector2, col: Color = Color(1, 0.9, 0.6)) -> void:
	feedback.append([text, pos, 0.0, col])

func _process(delta: float) -> void:
	if ended:
		return
	if countdown > 0.0:
		countdown -= delta
		if countdown <= 0.0:
			running = true
	elif running:
		t += delta
		_tick(delta)
		if t >= duration:
			finish(true)
	for f in feedback:
		f[2] = float(f[2]) + delta
	feedback = feedback.filter(func(f): return float(f[2]) < 1.0)
	cheer = maxf(0.0, cheer - delta)
	_layout_buttons()
	queue_redraw()

func _tick(_delta: float) -> void:
	pass

func finish(_success: bool) -> void:
	if ended:
		return
	running = false
	ended = true
	Sound.play("cheer" if _success and score >= 100 else "fail")
	queue_redraw()
	await get_tree().create_timer(1.4).timeout
	finished.emit(score)

func draw_stage() -> void:
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.10, 0.06, 0.06))
	var n := 16
	for i in n:
		var x0 := s.x * float(i) / n
		var col := Color(0.32, 0.10, 0.09) if i % 2 == 0 else Color(0.22, 0.16, 0.12)
		draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.5, -40), Vector2(x0, s.y * 0.55), Vector2(x0 + s.x / n, s.y * 0.55)]), col)
	draw_rect(Rect2(0, s.y * 0.55, s.x, s.y * 0.45), Color(0.30, 0.20, 0.14))
	draw_colored_polygon(Art.ell(Vector2(s.x * 0.5, s.y * 0.78), s.x * 0.36, s.y * 0.16, 40), Color(0.55, 0.44, 0.30))
	var ring := Art.ell(Vector2(s.x * 0.5, s.y * 0.78), s.x * 0.36, s.y * 0.16, 48)
	ring.append(ring[0])
	draw_polyline(ring, Color(0.62, 0.20, 0.16), 10.0, true)
	# прожектор
	draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.5 - 30, 0), Vector2(s.x * 0.5 + 30, 0), Vector2(s.x * 0.5 + 220, s.y * 0.85), Vector2(s.x * 0.5 - 220, s.y * 0.85)]), Color(1, 0.95, 0.75, 0.07))
	draw_colored_polygon(Art.ell(Vector2(s.x * 0.5, s.y * 0.82), 210, 50, 32), Color(1, 0.95, 0.75, 0.12))

func draw_audience() -> void:
	var s := size
	var n := int(s.x / 46.0) + 2
	for row in 2:
		for i in n:
			var x := i * 46.0 + (23.0 if row == 1 else 0.0) - 20.0
			var jump := 0.0
			if cheer > 0.0:
				jump = absf(sin(t * 14.0 + i * 1.3)) * 10.0 * cheer
			var y := s.y - 30.0 + row * 34.0 - jump
			var col := Color(0.08, 0.06, 0.06) if row == 1 else Color(0.14, 0.10, 0.09)
			draw_circle(Vector2(x, y - 26), 15, col)
			draw_colored_polygon(Art.ell(Vector2(x, y + 12), 22, 28, 14), col)
			if row == 1 and cheer > 0.3 and (i % 3 == 0):
				draw_line(Vector2(x - 10, y - 10), Vector2(x - 18, y - 40 - jump), col, 6.0)
				draw_line(Vector2(x + 10, y - 10), Vector2(x + 18, y - 40 - jump), col, 6.0)

func draw_hud() -> void:
	var s := size
	Art.text_c(self, Vector2(s.x * 0.5, 34), title, 30, Color(0.95, 0.88, 0.7), 6)
	Art.text_c(self, Vector2(140, 34), "Очки: %d" % score, 26, Color(1, 0.85, 0.5), 6)
	if running or ended:
		Art.text_c(self, Vector2(s.x - 130, 34), "%d сек" % int(ceil(maxf(0.0, duration - t))), 26, Color(0.95, 0.88, 0.7), 6)
	if countdown > 0.0:
		var c := int(ceil(countdown))
		Art.text_c(self, s * 0.5 + Vector2(0, -60), str(c) if c > 0 else "Ап!", 90, Color(1, 0.9, 0.6), 10)
		Art.text_c(self, s * 0.5 + Vector2(0, 30), hint, 22, Color(0.95, 0.88, 0.7), 5)
	if ended:
		Art.text_c(self, s * 0.5 + Vector2(0, -60), "Финал! %d очков" % score, 56, Color(1, 0.85, 0.5), 8)
	for f in feedback:
		var a := 1.0 - float(f[2])
		var col: Color = f[3]
		Art.text_c(self, (f[1] as Vector2) + Vector2(0, -40 * float(f[2])), str(f[0]), 26, Color(col, a), 5)

var _buttons: Array = [] # [button, доля по горизонтали 0..1]

func big_button(txt: String, ax: float, sz: Vector2) -> Button:
	var b := Kit.button(txt, Callable(), 24)
	b.custom_minimum_size = sz
	b.modulate = Color(1, 1, 1, 0.9)
	add_child(b)
	_buttons.append([b, ax])
	return b

func _layout_buttons() -> void:
	for e in _buttons:
		var b: Button = e[0]
		b.size = b.custom_minimum_size
		b.position = Vector2(lerpf(20.0, size.x - b.size.x - 20.0, float(e[1])), size.y - b.size.y - 16.0)
