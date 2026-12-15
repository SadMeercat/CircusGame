extends "res://scripts/minigames/minigame_base.gd"
## Канат: держи равновесие против порывов ветра и дойди до конца.
## Клавиши A/← и D/→ (или геймпад). Тач и мышь — удерживай кнопки внизу.

var angle := 0.0
var ang_vel := 0.0
var wind := 0.0
var wind_t := 0.0
var progress := 0.0
var steady := 0.0
var hold_left := false
var hold_right := false
var fallen := false

func _ready() -> void:
	_base_ready()
	title = "Канат"
	hint = "Наклоняйся против ветра! Не дай шесту перевесить."
	duration = 32.0
	var l := big_button("◀ Влево", 0.0, Vector2(260, 100))
	l.button_down.connect(func(): hold_left = true)
	l.button_up.connect(func(): hold_left = false)
	var r := big_button("Вправо ▶", 1.0, Vector2(260, 100))
	r.button_down.connect(func(): hold_right = true)
	r.button_up.connect(func(): hold_right = false)

func _tick(delta: float) -> void:
	wind_t -= delta
	if wind_t <= 0.0:
		wind_t = randf_range(1.2, 3.0)
		var strength := 0.5 + t * 0.03
		wind = randf_range(-1.0, 1.0) * strength
		if absf(wind) > 0.35:
			Sound.play("whoosh", randf_range(0.8, 1.2), -6.0 + absf(wind) * 6.0)
		if absf(wind) > 0.6:
			pop("Порыв ветра!", Vector2(size.x * 0.5 + signf(wind) * 200, size.y * 0.25), Color(0.7, 0.85, 1.0))
	var input := 0.0
	if hold_left or Input.is_action_pressed("move_left"):
		input -= 1.0
	if hold_right or Input.is_action_pressed("move_right"):
		input += 1.0
	var acc := sin(angle) * 2.6 + wind * 0.9 + input * 3.2
	ang_vel += acc * delta
	ang_vel *= pow(0.35, delta)
	angle += ang_vel * delta
	progress = clampf(t / duration, 0.0, 1.0)
	if absf(angle) < 0.18:
		steady += delta
		score = int(progress * 400.0 + steady * 9.0)
		if fposmod(t, 4.0) < delta:
			cheer = 0.8
	else:
		score = int(progress * 400.0 + steady * 9.0)
	if absf(angle) > 1.05:
		fallen = true
		pop("Ой! Падение в сетку!", size * 0.5, Color(1, 0.5, 0.4))
		finish(false)

func finish(success: bool) -> void:
	if success and not fallen and not ended:
		score += 200
		cheer = 1.5
		pop("До конца каната! +200", size * 0.5 + Vector2(0, -100))
	super.finish(success)

func _draw() -> void:
	draw_stage()
	var s := size
	var y := s.y * 0.52
	var x0 := s.x * 0.12
	var x1 := s.x * 0.88
	# столбы и сетка
	Art.stroke(self, Vector2(x0, y), Vector2(x0, s.y * 0.95), 8.0, 1.0, Art.WOOD_D)
	Art.stroke(self, Vector2(x1, y), Vector2(x1, s.y * 0.95), 8.0, 2.0, Art.WOOD_D)
	for i in 12:
		var xx := lerpf(x0, x1, float(i) / 11.0)
		draw_line(Vector2(xx, s.y * 0.78), Vector2(xx + 30, s.y * 0.86), Color(0.8, 0.75, 0.6, 0.25), 1.5)
	draw_line(Vector2(x0, y), Vector2(x1, y), Art.INK, 5.0, true)
	draw_line(Vector2(x0, y), Vector2(x1, y), Color(0.75, 0.65, 0.45), 2.5, true)
	# флажок финиша
	Art.poly(self, PackedVector2Array([Vector2(x1, y - 90), Vector2(x1 + 40, y - 78), Vector2(x1, y - 66)]), Art.RED, 3.0, 2.0, 0.3)
	Art.stroke(self, Vector2(x1, y), Vector2(x1, y - 92), 3.0, 4.0, Art.WOOD_D)
	# канатоходец
	var px := lerpf(x0 + 40, x1 - 40, progress)
	var fall_off := 0.0
	if fallen and ended:
		fall_off = 160.0
	var feet := Vector2(px, y + fall_off)
	var walking := running and not fallen
	_draw_walker(feet, walking)
	# индикатор равновесия
	var cx := s.x * 0.5
	var by := 120.0
	draw_rect(Rect2(cx - 200, by - 10, 400, 20), Color(0, 0, 0, 0.4))
	draw_rect(Rect2(cx - 36, by - 10, 72, 20), Color(0.5, 0.8, 0.5, 0.35))
	var mark := cx + clampf(angle / 1.05, -1.0, 1.0) * 200.0
	draw_rect(Rect2(mark - 5, by - 16, 10, 32), Color(1, 0.85, 0.5) if absf(angle) < 0.6 else Color(1, 0.4, 0.3))
	Art.text_c(self, Vector2(cx, by + 30), "равновесие", 16, Color(0.95, 0.88, 0.7), 3)
	if absf(wind) > 0.05 and running:
		var arrow := "→" if wind > 0 else "←"
		Art.text_c(self, Vector2(cx, by + 58), "ветер " + arrow.repeat(1 + int(absf(wind) * 3.0)), 20, Color(0.7, 0.85, 1.0), 4)
	draw_audience()
	draw_hud()

func _draw_walker(feet: Vector2, walking: bool) -> void:
	# клоун, повёрнутый на угол наклона, с шестом
	var sc := 1.5
	var tt := t * 0.6
	draw_set_transform(feet, angle, Vector2(sc, sc))
	var pole_l := Vector2(-110, -70)
	var pole_r := Vector2(110, -70)
	Art.stroke(self, pole_l + Vector2(0, 8), pole_r + Vector2(0, 8), 4.0, 1.0, Art.WOOD_D)
	draw_circle(pole_l + Vector2(0, 8), 6, Art.RED)
	draw_circle(pole_r + Vector2(0, 8), 6, Art.RED)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# сам клоун рисуется функцией персонажа, но с поворотом — через отдельную ноду невозможно,
	# поэтому имитируем наклон смещением головы
	var lean := Vector2(sin(angle), -cos(angle))
	var hip := feet
	Art.stroke(self, hip + Vector2(-6, 0), hip + Vector2(-6, 0) + lean * 38 * sc, 4.0 * sc, 5.0)
	Art.stroke(self, hip + Vector2(6, 0), hip + Vector2(6, 0) + lean * 38 * sc, 4.0 * sc, 6.0)
	var c := feet + lean * 55.0 * sc
	draw_set_transform(c, angle, Vector2(sc, sc))
	Art.quad(self, Vector2(-15, -20), Vector2(15, -20), Vector2(21, 20), Vector2(-21, 20), Color(0.76, 0.58, 0.24), 7.0)
	for i in 6:
		Art.blob(self, Vector2(-15 + i * 6, -21), 5, 4, Art.FACE, 13.0 + i, 1.5)
	Art.stroke(self, Vector2(-12, -14), Vector2(-60, -6), 4.0, 8.0)
	Art.stroke(self, Vector2(12, -14), Vector2(60, -6), 4.0, 9.0)
	var hc := Vector2(2, -44)
	Art.blob(self, hc + Vector2(-19, -2), 9, 8, Color(0.82, 0.40, 0.16), 14.0)
	Art.blob(self, hc, 21, 20, Art.FACE, 16.0)
	Art.blob(self, hc + Vector2(19, -2), 7, 7, Color(0.82, 0.40, 0.16), 17.0)
	var worried := absf(angle) > 0.5
	for sx in [-1.0, 1.0]:
		var e: Vector2 = hc + Vector2(3 + sx * 7, -4)
		if worried:
			draw_circle(e, 4.0, Art.FACE)
			draw_arc(e, 4.0, 0, TAU, 10, Art.INK, 1.5, true)
			draw_circle(e, 1.5, Art.INK)
		else:
			draw_colored_polygon(Art.ell(e, 2.4, 4.0, 10), Art.INK)
	if worried:
		draw_arc(hc + Vector2(4, 11), 4, PI + 0.3, TAU - 0.3, 8, Art.INK, 2.0, true)
	else:
		draw_arc(hc + Vector2(5, 9), 7, 0.35, PI - 0.35, 10, Art.INK, 2.0, true)
	var nose := Art.GOLD if Game.unlocked.has("gold_nose") else Color(0.84, 0.13, 0.10)
	Art.blob(self, hc + Vector2(9, 3), 6, 6, nose, 18.0, 2.0)
	Art.blob(self, hc + Vector2(-3, -24), 11, 8, Color(0.26, 0.33, 0.26), 19.0, 2.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if walking and absf(angle) < 0.3:
		var step := sin(tt * 18.0) * 4.0
		draw_circle(feet + Vector2(step, -2), 6, Color(0.68, 0.16, 0.13))
		draw_circle(feet + Vector2(-step, -2), 6, Color(0.68, 0.16, 0.13))
