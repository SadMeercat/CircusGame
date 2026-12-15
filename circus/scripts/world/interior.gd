extends Node2D
## Внутренность фургона игрока: сетка для мебели, дверь, уют.

const Art = preload("res://scripts/art/art.gd")
const FurnScript = preload("res://scripts/world/furniture_node.gd")
const SpotScript = preload("res://scripts/world/spot.gd")

const TILE := 72
const WALL_H := 170.0

var cols := 6
var rows := 4
var actors: Node2D
var walls: StaticBody2D
var door: Node2D
var night := 0.0

func _ready() -> void:
	actors = Node2D.new()
	actors.y_sort_enabled = true
	add_child(actors)
	walls = StaticBody2D.new()
	walls.collision_layer = 1
	add_child(walls)
	door = SpotScript.new()
	door.setup(Vector2.ZERO, "Выйти на улицу", func(): Game.main.exit_interior(), 60.0)
	actors.add_child(door)
	rebuild()

func room_size() -> Vector2:
	return Vector2(cols * TILE, rows * TILE)

func rebuild() -> void:
	var sz: Vector2i = DB.WAGON_SIZES.get(Game.wagon_level, Vector2i(6, 4))
	cols = sz.x
	rows = sz.y
	for c in walls.get_children():
		c.queue_free()
	var w := room_size()
	for r in [Rect2(-200, -200, w.x + 400, 200), Rect2(-200, 0, 200, w.y), Rect2(w.x, 0, 200, w.y),
			Rect2(-200, w.y, w.x * 0.5 + 200 - 40, 200), Rect2(w.x * 0.5 + 40, w.y, w.x * 0.5 + 160, 200),
			Rect2(w.x * 0.5 - 40, w.y + 50, 80, 100)]:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r.size
		cs.shape = sh
		cs.position = r.get_center()
		walls.add_child(cs)
	door.position = Vector2(w.x * 0.5, w.y + 10)
	_place_unplaced()
	refresh_furniture()
	queue_redraw()

func _place_unplaced() -> void:
	# мебель, присланная в фургон (x = -1), ставим на свободное место
	for f in Game.furniture:
		if int(f["x"]) < 0:
			var spot := find_free(str(f["id"]), Vector2i(0, 0), f)
			if spot.x >= 0:
				f["x"] = spot.x
				f["y"] = spot.y

func refresh_furniture() -> void:
	for c in actors.get_children():
		if c != door and c != Game.player:
			c.queue_free()
	for i in Game.furniture.size():
		var f: Dictionary = Game.furniture[i]
		if int(f["x"]) < 0:
			continue
		var size: Vector2i = DB.item(str(f["id"])).get("size", Vector2i(1, 1))
		var pos := Vector2((int(f["x"]) + size.x * 0.5) * TILE, (int(f["y"]) + size.y) * TILE - 6)
		var n := FurnScript.new()
		n.setup(str(f["id"]), i, pos)
		actors.add_child(n)

func occupied(except: Dictionary = {}) -> Dictionary:
	var occ := {}
	for f in Game.furniture:
		if f == except or int(f["x"]) < 0:
			continue
		var size: Vector2i = DB.item(str(f["id"])).get("size", Vector2i(1, 1))
		var flat := bool(DB.item(str(f["id"])).get("flat", false))
		for dx in size.x:
			for dy in size.y:
				var key := Vector2i(int(f["x"]) + dx, int(f["y"]) + dy)
				occ[key] = "flat" if flat else "solid"
	return occ

func find_free(id: String, near: Vector2i, except: Dictionary = {}) -> Vector2i:
	var size: Vector2i = DB.item(id).get("size", Vector2i(1, 1))
	var flat := bool(DB.item(id).get("flat", false))
	var occ := occupied(except)
	var door_tile := Vector2i(cols / 2, rows - 1)
	var cands: Array = []
	for x in range(0, cols - size.x + 1):
		for y in range(0, rows - size.y + 1):
			cands.append(Vector2i(x, y))
	cands.sort_custom(func(a, b): return Vector2(a - near).length() < Vector2(b - near).length())
	for c in cands:
		var ok := true
		for dx in size.x:
			for dy in size.y:
				var k := Vector2i(c.x + dx, c.y + dy)
				if not flat and (k == door_tile or k == door_tile - Vector2i(1, 0)):
					ok = false
				if occ.has(k):
					if flat or occ[k] == "solid":
						ok = false
		if ok:
			return c
	return Vector2i(-1, -1)

func player_tile() -> Vector2i:
	var p: Vector2 = Game.player.global_position - global_position
	return Vector2i(clampi(int(p.x / TILE), 0, cols - 1), clampi(int((p.y - 20) / TILE), 0, rows - 1))

func place_item(id: String) -> bool:
	var spot := find_free(id, player_tile())
	if spot.x < 0:
		return false
	if not Game.remove_item(id):
		return false
	Game.furniture.append({"id": id, "x": spot.x, "y": spot.y})
	Sound.play("place")
	refresh_furniture()
	Game.changed.emit()
	Game.save_game()
	return true

func pick_up(index: int) -> void:
	if index < 0 or index >= Game.furniture.size():
		return
	var f: Dictionary = Game.furniture[index]
	if not Game.add_item(str(f["id"])):
		Game.say("Карманы полны — некуда убрать.")
		return
	Game.furniture.remove_at(index)
	Sound.play("pickup", 0.9)
	refresh_furniture()
	Game.changed.emit()
	Game.save_game()

func furniture_menu(node: Node) -> void:
	var idx: int = node.index
	var id: String = node.item_id
	var opts: Array = []
	if id == "f_bed":
		opts.append(["Лечь спать до утра", _sleep])
	if id == "f_gramophone":
		opts.append(["Завести пластинку", _play_record])
	opts.append(["Убрать в рюкзак", _pick_from_menu.bind(idx)])
	opts.append(["Оставить", Game.ui.dialog.close])
	Game.ui.dialog.show_item(id, DB.item_name(id) + ". " + str(DB.item(id).get("desc", "")), opts)

func _sleep() -> void:
	Game.ui.dialog.close()
	if Game.skip_to_morning():
		Game.ui.fade_flash("Ночь пролетела под скрип койки… Доброе утро!")
	else:
		Game.ui.flavor("Ты немного полежал, глядя в потолок. Время здесь идёт по-настоящему. В меню можно включить «быстрое время».")

func _play_record() -> void:
	Game.ui.dialog.close()
	Game.say("♪ Старый вальс заполняет фургон… ♪")

func _pick_from_menu(idx: int) -> void:
	Game.ui.dialog.close()
	pick_up(idx)

func spawn_point() -> Vector2:
	var w := room_size()
	return global_position + Vector2(w.x * 0.5, w.y - 24)

func view_center() -> Vector2:
	var w := room_size()
	return global_position + Vector2(w.x * 0.5, (w.y - WALL_H) * 0.5)

func view_size() -> Vector2:
	return room_size() + Vector2(160, WALL_H + 140)

func set_night(n: float) -> void:
	if absf(n - night) > 0.05:
		night = n
		queue_redraw()

func _draw() -> void:
	var w := room_size()
	# задняя стена
	draw_rect(Rect2(-40, -WALL_H - 20, w.x + 80, WALL_H + 20), Color(0.18, 0.12, 0.10))
	Art.box(self, Rect2(0, -WALL_H, w.x, WALL_H), Color(0.50, 0.30, 0.28), 1.0)
	var n := int(w.x / 36.0)
	for i in n:
		if i % 2 == 0:
			draw_rect(Rect2(i * 36.0, -WALL_H + 4, 18, WALL_H - 30), Color(0.56, 0.36, 0.32))
	Art.box(self, Rect2(0, -30, w.x, 30), Art.WOOD_D, 2.0)
	# окно
	var wc := Vector2(w.x * 0.3, -WALL_H * 0.58)
	var sky := Game.sky_color().lerp(Color(0.25, 0.3, 0.5), 0.3)
	Art.blob(self, wc, 34, 34, sky, 3.0, 4.0)
	if Game.is_night():
		draw_circle(wc + Vector2(10, -10), 7, Color(0.95, 0.92, 0.8))
		for i in 5:
			draw_circle(wc + Vector2(Art.h(i) * 40 - 20, Art.h(i + 5) * 40 - 20), 1.2, Color(1, 1, 0.9))
	Art.stroke(self, wc + Vector2(-34, 0), wc + Vector2(34, 0), 3.0, 4.0, Art.WOOD_D)
	Art.stroke(self, wc + Vector2(0, -34), wc + Vector2(0, 34), 3.0, 5.0, Art.WOOD_D)
	Art.poly(self, PackedVector2Array([wc + Vector2(-38, -34), wc + Vector2(-16, -34), wc + Vector2(-30, 30)]), Color(0.7, 0.25, 0.25), 6.0, 2.0, 0.6)
	# полка с мелочами
	var sx := w.x * 0.65
	Art.box(self, Rect2(sx, -WALL_H * 0.6, 120, 10), Art.WOOD, 7.0, 2.0)
	Art.blob(self, Vector2(sx + 20, -WALL_H * 0.6 - 10), 9, 10, Art.FACE, 8.0, 2.0)
	draw_circle(Vector2(sx + 22, -WALL_H * 0.6 - 9), 3.0, Art.RED)
	Art.box(self, Rect2(sx + 50, -WALL_H * 0.6 - 26, 10, 26), Color(0.3, 0.45, 0.5), 9.0, 1.5)
	Art.box(self, Rect2(sx + 62, -WALL_H * 0.6 - 22, 10, 22), Color(0.6, 0.5, 0.3), 10.0, 1.5)
	# пол
	Art.box(self, Rect2(0, 0, w.x, w.y), Color(0.42, 0.30, 0.20), 11.0)
	for y in range(1, rows * 2):
		Art.stroke(self, Vector2(4, y * TILE * 0.5), Vector2(w.x - 4, y * TILE * 0.5), 1.2, 12.0 + y, Color(Art.INK, 0.25))
	for y in rows * 2:
		for k in 3:
			var x := fposmod(Art.h(y * 3 + k) * w.x, w.x)
			Art.stroke(self, Vector2(x, y * TILE * 0.5), Vector2(x, (y + 1) * TILE * 0.5), 1.0, 30.0 + y, Color(Art.INK, 0.2))
	# дверь и коврик
	Art.box(self, Rect2(w.x * 0.5 - 40, w.y - 4, 80, 30), Color(0.10, 0.07, 0.06), 40.0, 2.5)
	Art.box(self, Rect2(w.x * 0.5 - 34, w.y - 30, 68, 22), Color(0.55, 0.45, 0.30), 41.0, 2.0)
	# боковые стены (обводка)
	draw_rect(Rect2(-40, -WALL_H - 20, 40, w.y + WALL_H + 50), Color(0.18, 0.12, 0.10))
	draw_rect(Rect2(w.x, -WALL_H - 20, 40, w.y + WALL_H + 50), Color(0.18, 0.12, 0.10))
	draw_rect(Rect2(-40, w.y + 26, w.x * 0.5 + 40 - 40, 40), Color(0.18, 0.12, 0.10))
	draw_rect(Rect2(w.x * 0.5 + 40, w.y + 26, w.x * 0.5, 40), Color(0.18, 0.12, 0.10))
	Art.text_c(self, Vector2(w.x * 0.5, -WALL_H - 4), "Уют: %d" % Game.cozy_score(), 16, Art.CREAM, 3)
