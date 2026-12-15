extends "res://scripts/minigames/minigame_base.gd"
## Жонглирование: булавы падают по трём дорожкам, лови в зоне рук.
## Клавиши: A/←, S/↓/W/↑/Пробел, D/→ (или 1, 2, 3). Тач и мышь — три кнопки внизу.

var pins: Array = [] # {lane, y, rot}
var spawn_t := 0.5
var combo := 0
var best_combo := 0
var drops := 0
var max_drops := 5
var hand_flash := [0.0, 0.0, 0.0]

func _ready() -> void:
	_base_ready()
	title = "Жонглирование"
	hint = "Лови булавы, когда они в светлой зоне у рук!"
	duration = 40.0
	var names := ["◀ Левая", "▲ Центр", "Правая ▶"]
	var presets := [0.0, 0.5, 1.0]
	for i in 3:
		var b := big_button(names[i], presets[i], Vector2(220, 90))
		b.button_down.connect(_catch.bind(i))

func lane_x(i: int) -> float:
	return size.x * (0.5 + (i - 1) * 0.16)

func hit_y() -> float:
	return size.y * 0.62

func _tick(delta: float) -> void:
	var speed := 230.0 + t * 7.0
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = maxf(0.36, 1.05 - t * 0.017) * randf_range(0.8, 1.2)
		pins.append({"lane": randi() % 3, "y": -30.0, "rot": randf() * TAU})
	for p in pins:
		p["y"] = float(p["y"]) + speed * delta
		p["rot"] = float(p["rot"]) + delta * 8.0
	for p in pins.duplicate():
		if float(p["y"]) > hit_y() + 70.0:
			pins.erase(p)
			drops += 1
			combo = 0
			pop("Упала!", Vector2(lane_x(p["lane"]), hit_y() + 40), Color(1, 0.5, 0.4))
			Sound.play("thud", randf_range(0.9, 1.1))
			if drops >= max_drops:
				finish(false)
	for i in 3:
		hand_flash[i] = maxf(0.0, hand_flash[i] - delta * 4.0)
	if running:
		if Input.is_action_just_pressed("move_left"):
			_catch(0)
		if Input.is_action_just_pressed("move_down") or Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("interact"):
			_catch(1)
		if Input.is_action_just_pressed("move_right"):
			_catch(2)

func _unhandled_key_input(e: InputEvent) -> void:
	if not running or not (e is InputEventKey) or not e.pressed or e.echo:
		return
	match e.physical_keycode:
		KEY_1: _catch(0)
		KEY_2: _catch(1)
		KEY_3: _catch(2)

func _catch(lane: int) -> void:
	if not running:
		return
	hand_flash[lane] = 1.0
	var best = null
	var bd := INF
	for p in pins:
		if int(p["lane"]) == lane:
			var d := absf(float(p["y"]) - hit_y())
			if d < bd:
				bd = d
				best = p
	var pos := Vector2(lane_x(lane), hit_y() - 60)
	if best != null and bd < 34.0:
		Sound.play("catch", 0.9 + lane * 0.12 + minf(combo, 10) * 0.02)
		combo += 1
		var pts := int(10 * (1.0 + minf(combo, 20) / 10.0))
		score += pts
		pins.erase(best)
		pop("Отлично! +%d" % pts, pos)
		cheer = 1.0
	elif best != null and bd < 70.0:
		Sound.play("catch", 0.85 + lane * 0.12, -4.0)
		combo += 1
		var pts2 := int(6 * (1.0 + minf(combo, 20) / 10.0))
		score += pts2
		pins.erase(best)
		pop("Хорошо +%d" % pts2, pos, Color(0.9, 0.95, 0.7))
		cheer = maxf(cheer, 0.5)
	else:
		combo = 0
		pop("Мимо", pos, Color(0.8, 0.75, 0.7))
	best_combo = maxi(best_combo, combo)

func _draw() -> void:
	draw_stage()
	var hy := hit_y()
	for i in 3:
		var x := lane_x(i)
		draw_line(Vector2(x, 70), Vector2(x, hy + 60), Color(1, 1, 1, 0.05), 50.0)
		draw_colored_polygon(Art.ell(Vector2(x, hy), 52, 26, 20), Color(1, 0.9, 0.55, 0.12 + hand_flash[i] * 0.3))
		draw_arc(Vector2(x, hy), 52, 0, TAU, 24, Color(1, 0.9, 0.6, 0.35), 2.0, true)
	Art.character(self, "clown", Vector2(size.x * 0.5, size.y * 0.84), 2.0, t * 2.0, 1.0, false, false, {"gold_nose": Game.unlocked.has("gold_nose")})
	for i in 3:
		var hp := Vector2(lane_x(i), hy + 10)
		Art.blob(self, hp, 11 + hand_flash[i] * 3, 10, Art.FACE, float(i), 2.5)
	for p in pins:
		_draw_pin(Vector2(lane_x(p["lane"]), float(p["y"])), float(p["rot"]))
	draw_audience()
	draw_hud()
	if running:
		Art.text_c(self, Vector2(size.x * 0.5, 76), "Комбо: %d   ·   Уронено: %d / %d" % [combo, drops, max_drops], 20, Color(0.95, 0.88, 0.7), 4)

func _draw_pin(c: Vector2, rot: float) -> void:
	draw_set_transform(c, rot, Vector2(1.6, 1.6))
	var pts := PackedVector2Array([Vector2(-2, -16), Vector2(2, -16), Vector2(3, -6), Vector2(7, 4), Vector2(6, 13), Vector2(-6, 13), Vector2(-7, 4), Vector2(-3, -6)])
	Art.poly(self, pts, Art.CREAM, 1.0, 2.0, 0.3)
	Art.stroke(self, Vector2(-6, 6), Vector2(6, 6), 3.0, 2.0, Art.RED)
	draw_circle(Vector2(0, -17), 3, Art.RED)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
