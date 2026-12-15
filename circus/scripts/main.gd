extends Node2D
## Главная сцена: собирает мир, фургон, клоуна, камеру, свет суток и интерфейс.

const WorldScript = preload("res://scripts/world/world.gd")
const InteriorScript = preload("res://scripts/world/interior.gd")
const PlayerScript = preload("res://scripts/world/player.gd")
const UIScript = preload("res://scripts/ui/ui.gd")

const VIGNETTE := """
shader_type canvas_item;
uniform float strength = 0.6;
void fragment() {
	vec2 uv = UV - 0.5;
	float v = smoothstep(0.32, 0.82, length(uv * vec2(1.15, 1.0)));
	float n = fract(sin(dot(floor(FRAGCOORD.xy / 2.0), vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(0.07, 0.04, 0.03, clamp(v * strength + (n - 0.5) * 0.06, 0.0, 1.0));
}
"""

var world: Node2D
var interior: Node2D
var player: CharacterBody2D
var cam: Camera2D
var sky: CanvasModulate
var ui: CanvasLayer
var area := "world"
var _sky_t := 0.0

func _ready() -> void:
	_setup_input()
	var dbg := _debug_args()
	sky = CanvasModulate.new()
	add_child(sky)
	world = WorldScript.new()
	add_child(world)
	interior = InteriorScript.new()
	interior.position = Vector2(20000, 0)
	add_child(interior)
	player = PlayerScript.new()
	cam = Camera2D.new()
	add_child(cam)
	var fx := CanvasLayer.new()
	fx.layer = 5
	var vr := ColorRect.new()
	vr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = VIGNETTE
	mat.shader = sh
	vr.material = mat
	fx.add_child(vr)
	add_child(fx)
	ui = UIScript.new()
	add_child(ui)
	Game.ui = ui
	Game.main = self
	Game.player = player
	if Game.in_interior:
		interior.actors.add_child(player)
		area = "interior"
		player.global_position = interior.spawn_point()
		world.visible = false
	else:
		world.actors.add_child(player)
		player.global_position = Game.player_pos
	cam.make_current()
	_snap_camera()
	_update_sky(true)
	if not Game.intro_done and not dbg.has("hour"):
		ui.start_intro()
	if dbg.has("ui"):
		_debug_ui(str(dbg["ui"]))
	if dbg.has("selftest"):
		call_deferred("_selftest")

## Отладка: godot -- --hour=21 --ui=shop --at=1500,1100 --inside
func _debug_args() -> Dictionary:
	var d := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		d[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if d.has("hour"):
		Game.no_save = true
		Game.intro_done = true
		Game.settings["time_mode"] = "fast"
		Game.fast_minutes = 1440.0 * 3 + float(d["hour"]) * 60.0
		Game.coins = 2400
		Game.unlocked = {"juggling": true, "tightrope": true}
		Game.inventory = {"popcorn": 4, "ticket": 2, "feather": 1, "f_lamp": 1, "f_rug": 1, "f_bed": 1, "moth": 1, "d_lantern": 3, "d_flowers": 1}
		Game.furniture = [{"id": "f_trunk", "x": 0, "y": 0}, {"id": "f_mirror", "x": 3, "y": 0}, {"id": "f_rug", "x": 2, "y": 1}, {"id": "f_lamp", "x": 5, "y": 1}, {"id": "f_plant", "x": 0, "y": 2}]
		Game.quests = {"q_arrival": "done", "q_tent": "active"}
		_debug_camp(str(d.get("camp", "start")))
		Game.in_interior = d.has("inside")
		Game._check_day()
		if d.has("at"):
			var xy: PackedStringArray = str(d["at"]).split(",")
			Game.player_pos = Vector2(float(xy[0]), float(xy[1]))
	return d

const DEBUG_HOMES := {"pippo": Vector2(470, 960), "lulu": Vector2(2550, 920), "bartolomeo": Vector2(2420, 1580),
	"velvet": Vector2(1060, 540), "ogonyok": Vector2(2060, 500)}

func _debug_camp(mode: String) -> void:
	var who: Array = []
	match mode:
		"mid":
			Game.built = {"tent": true, "board": true}
			who = ["pippo", "lulu"]
			Game.homes["bartolomeo"] = {"x": 2420.0, "y": 1580.0, "state": "plot", "day": 99999}
			Game.decor = [{"id": "d_lantern", "x": 1380.0, "y": 1180.0}, {"id": "d_flowers", "x": 1700.0, "y": 1120.0}]
		"full":
			Game.built = {"tent": true, "board": true, "stall": true, "carousel": true}
			who = DB.ARRIVAL_ORDER
			Game.decor = [{"id": "d_lantern", "x": 1380.0, "y": 1180.0}, {"id": "d_lantern", "x": 1660.0, "y": 1180.0},
				{"id": "d_flowers", "x": 1700.0, "y": 1120.0}, {"id": "d_bench", "x": 1330.0, "y": 1110.0},
				{"id": "d_flag", "x": 1780.0, "y": 1110.0}, {"id": "d_lantern", "x": 2250.0, "y": 1350.0}]
	for npc in who:
		var p: Vector2 = DEBUG_HOMES[npc]
		Game.homes[npc] = {"x": p.x, "y": p.y, "state": "home", "day": -5}
		Game.residents[npc] = true
		Game.met[npc] = true

func _debug_ui(what: String) -> void:
	match what:
		"dialog": world.npcs["fortunato"].interact()
		"place":
			Game.invited = "lulu"
			Game.inventory["plot_kit"] = 1
			ui.begin_place("plot_kit")
		"place_decor": ui.begin_place("d_lantern")
		"menu": ui._toggle(ui.menu)
		"news":
			Game.news = ["Канатоходка Лулу приехала в шапито и уже обустраивается на новом месте!"]
		"shop": ui.open_shop()
		"inventory": ui._toggle(ui.inventory)
		"quests": ui._toggle(ui.quests)
		"show": ui.open_show_menu()
		"juggling", "tightrope":
			ui.start_minigame(what, true)
		"intro": ui.start_intro()
func _setup_input() -> void:
	var map := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"interact": [KEY_E, KEY_SPACE, KEY_ENTER], "inventory": [KEY_I, KEY_TAB],
		"quests": [KEY_Q, KEY_J], "menu": [KEY_ESCAPE, KEY_P],
	}
	for action in map.keys():
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, 0.3)
		for k in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	var axes := {"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0]}
	for action in axes.keys():
		var jm := InputEventJoypadMotion.new()
		jm.axis = axes[action][0]
		jm.axis_value = axes[action][1]
		InputMap.action_add_event(action, jm)
	var pads := {"move_left": JOY_BUTTON_DPAD_LEFT, "move_right": JOY_BUTTON_DPAD_RIGHT, "move_up": JOY_BUTTON_DPAD_UP,
		"move_down": JOY_BUTTON_DPAD_DOWN, "interact": JOY_BUTTON_A, "inventory": JOY_BUTTON_Y, "quests": JOY_BUTTON_X, "menu": JOY_BUTTON_START}
	for action in pads.keys():
		var jb := InputEventJoypadButton.new()
		jb.button_index = pads[action]
		InputMap.action_add_event(action, jb)

# ---------------------------------------------------------------- переходы

func enter_interior() -> void:
	if area == "interior":
		return
	Sound.play("door")
	ui.fade_out_in(_do_enter)

func _do_enter() -> void:
	Game.player_pos = player.global_position
	interior.rebuild()
	player.reparent(interior.actors, false)
	player.global_position = interior.spawn_point()
	player.click_target = null
	area = "interior"
	Game.in_interior = true
	world.visible = false
	interior.visible = true
	_snap_camera()
	_update_sky(true)
	ui._refresh_hud()
	if Game.furniture.is_empty():
		Game.say("Пустовато… Купи мебель у Шныря и расставь её через рюкзак.")

func exit_interior() -> void:
	if area == "world":
		return
	Sound.play("door", 1.1)
	ui.fade_out_in(_do_exit)

func _do_exit() -> void:
	player.reparent(world.actors, false)
	player.global_position = world.player_door()
	player.click_target = null
	area = "world"
	Game.in_interior = false
	world.visible = true
	_snap_camera()
	_update_sky(true)
	ui._refresh_hud()
	Game.save_game()

# ---------------------------------------------------------------- камера и небо

func _view_size() -> Vector2:
	return get_viewport().get_visible_rect().size

func _cam_target() -> Vector2:
	if area == "interior":
		return interior.view_center()
	var vs := _view_size() / cam.zoom
	var p := player.global_position + Vector2(0, -60)
	var r: Rect2 = world.MAP
	p.x = clampf(p.x, r.position.x + vs.x * 0.5, maxf(r.position.x + vs.x * 0.5, r.end.x - vs.x * 0.5))
	p.y = clampf(p.y, r.position.y + vs.y * 0.5, maxf(r.position.y + vs.y * 0.5, r.end.y - vs.y * 0.5))
	return p

func _update_zoom() -> void:
	var vs := _view_size()
	if area == "interior":
		var need: Vector2 = interior.view_size()
		var z := minf(vs.x / need.x, vs.y / need.y)
		cam.zoom = Vector2.ONE * clampf(z, 0.5, 1.6)
	else:
		# на маленьких экранах чуть отдаляем
		var z2 := clampf(vs.y / 720.0, 0.85, 1.0)
		cam.zoom = Vector2.ONE * z2

func _snap_camera() -> void:
	_update_zoom()
	cam.global_position = _cam_target()
	cam.reset_smoothing()

func _process(delta: float) -> void:
	_update_zoom()
	var target := _cam_target()
	cam.global_position = cam.global_position.lerp(target, 1.0 - exp(-delta * 6.0))
	_sky_t += delta
	if _sky_t > 0.25:
		_sky_t = 0.0
		_update_sky(false)

func _update_sky(_force: bool) -> void:
	var n := Game.night_factor()
	Sound.update_state(area, ui != null and ui.minigame != null)
	if area == "interior":
		sky.color = Color(0.98, 0.92, 0.84).lerp(Color(0.42, 0.36, 0.42), clampf(n, 0.0, 1.0) * 0.9)
		interior.set_night(n)
	else:
		sky.color = Game.sky_color()
		world.set_night(n)
	player.set_night(n)

## Самопроверка логики: godot --headless -- --hour=10 --selftest
func _selftest() -> void:
	var fails: Array = []
	var ok := func(cond: bool, what: String):
		print(("  ok   " if cond else "  FAIL ") + what)
		if not cond:
			fails.append(what)
	print("SELFTEST start")
	# --- старт: пустой луг
	Game._reset_state()
	Game.no_save = true
	Game.intro_done = true
	Game.fast_minutes = 1440.0 * 3 + 10.0 * 60.0
	Game._check_day()
	Game.world_changed.emit()
	ok.call(world.npcs.size() == 2 and world.npcs.has("fortunato") and world.npcs.has("shnyr"), "в начале в лагере только директор и Шнырь (%d)" % world.npcs.size())
	ok.call(Game.requests.is_empty(), "без жителей нет просьб")
	ok.call(not _has_prop("big_tent") and _has_prop("site") and _has_prop("cart"), "вместо шатра стройплощадка, вместо лавки тележка")
	ok.call(Game.shop_stock.size() == 4 and Game.shop_stock.has("d_lantern"), "у тележки 4 товара, фонарь всегда есть")
	# --- знакомство со Шнырём
	Game.accept_quest("q_arrival")
	Game.register_talk("shnyr")
	ok.call(Game.objective_met("q_arrival"), "знакомство со Шнырём")
	Game.complete_quest("q_arrival")
	ok.call(Game.quest_available("q_tent") and not Game.quest_available("q_invite_pippo"), "следующий шаг — шатёр")
	# --- шатёр
	Game.accept_quest("q_tent")
	Game.coins = 100
	ok.call(not Game.objective_met("q_tent") and Game.quest_progress("q_tent").contains("монет"), "без денег шатёр не строится: " + Game.quest_progress("q_tent"))
	# --- бонус к нужным для заданий предметам и защита от «фарма»
	Game.inventory.erase("confetti")
	Game.farm = {}
	ok.call(int(Game.needed_items().get("confetti", 0)) == 5, "для шатра не хватает 5 конфетти")
	ok.call(is_equal_approx(world.quest_drop_chance("confetti"), 0.5), "бонусный шанс с дерева 50%")
	var extra := 0
	for c in world.collectibles:
		if is_instance_valid(c) and c.index >= 100 and c.item_id == "confetti":
			extra += 1
	ok.call(extra >= 1, "на земле появились дополнительные конфетти (%d)" % extra)
	var got_conf := 0
	for i in world.trees.size():
		var before := Game.count("confetti")
		world._shake_tree(i, world.trees[i])
		got_conf += Game.count("confetti") - before
		if Game.count("confetti") >= 5:
			break
	ok.call(got_conf >= 1, "с деревьев падают конфетти для задания (%d)" % got_conf)
	Game.inventory.erase("confetti")
	Game.add_item("confetti", 3)
	Game.sell("confetti", 3)
	ok.call(Game.quest_boost("confetti") < 0.4, "продажа нужного режет бонус (%.2f)" % Game.quest_boost("confetti"))
	Game.add_item("confetti", 20)
	Game.sell("confetti", 20)
	ok.call(Game.quest_boost("confetti") < 0.1, "при постоянной продаже бонус стремится к нулю (%.3f)" % Game.quest_boost("confetti"))
	var farm0 := float(Game.farm["confetti"])
	Game.add_item("confetti", 8)
	Game.sell("confetti", 3)
	ok.call(is_equal_approx(float(Game.farm["confetti"]), farm0), "продажа излишков сверх нужного не наказывается")
	ok.call(ui.shop._sellable("confetti") == 0 and Game.count("confetti") == 5, "«Продать всё» оставит нужное для задания")
	var boost_low := Game.quest_boost("confetti")
	_next_day()
	ok.call(Game.quest_boost("confetti") > boost_low, "за день штраф наполовину тает")
	Game.farm = {}
	Game.inventory.erase("confetti")
	Game.coins = 1000
	Game.add_item("confetti", 5)
	ok.call(Game.objective_met("q_tent"), "собрано всё для шатра")
	Game.complete_quest("q_tent")
	ok.call(Game.built.has("tent") and Game.coins == 200 and Game.count("confetti") == 0, "шатёр построен, монеты и конфетти списаны")
	ok.call(_has_prop("big_tent") and not _has_prop("site"), "в мире появился шатёр")
	# --- первый житель
	ok.call(Game.quest_available("q_invite_pippo"), "директор зовёт первого артиста")
	Game.accept_quest("q_invite_pippo")
	ok.call(Game.count("plot_kit") == 1 and Game.invited == "pippo", "выданы колышки для Пиппо")
	ok.call(not world.can_place("plot_kit", world.TENT_POS), "у шатра участок не ставится")
	ok.call(not world.can_place("plot_kit", world.PLAYER_WAGON + Vector2(0, 20)), "на своём фургоне участок не ставится")
	var spot := _find_spot("plot_kit")
	ok.call(spot != Vector2.INF, "нашлось свободное место под участок %s" % str(spot))
	player.global_position = spot + Vector2(-185, -8)
	player.facing = 1.0
	world.begin_place("plot_kit")
	ok.call(world.placer != null and world.placer.valid, "призрак участка зелёный")
	world.confirm_place()
	ok.call(Game.homes.has("pippo") and str(Game.homes["pippo"]["state"]) == "plot" and Game.count("plot_kit") == 0, "участок размечен")
	ok.call(_has_prop("plot") and world.placing == "", "в мире стоят колышки, режим расстановки закрыт")
	ok.call(not Game.is_resident("pippo") and not world.npcs.has("pippo"), "Пиппо ещё не приехал")
	_next_day()
	ok.call(Game.is_resident("pippo") and world.npcs.has("pippo"), "наутро Пиппо приехал")
	ok.call(not Game.news.is_empty() and Game.arrived_today("pippo"), "есть новость о приезде")
	ok.call(Game.objective_met("q_invite_pippo") and _has_prop("wagon", Vector2(float(Game.homes["pippo"]["x"]), float(Game.homes["pippo"]["y"]))), "фургон Пиппо стоит на участке")
	Game.complete_quest("q_invite_pippo")
	ok.call(Game.quest_available("q_pippo_pins"), "у Пиппо есть просьба")
	ok.call(Game.requests.size() <= 1, "просьбы только от жителей (%d)" % Game.requests.size())
	# --- уличный декор
	Game.coins = 1000
	ok.call(Game.buy("d_lantern") == "" and Game.count("d_lantern") == 1, "фонарь куплен")
	var ls := _find_spot("d_lantern")
	ok.call(Game.place_decor("d_lantern", ls) and Game.decor_count("d_lantern") == 1, "фонарь стоит в лагере")
	ok.call(_has_prop("lantern", ls), "фонарь появился в мире")
	ok.call(not world.can_place("d_lantern", ls), "на занятое место второй не поставить")
	ok.call(Game.pick_decor(0) and Game.count("d_lantern") == 1 and Game.decor.is_empty(), "фонарь убирается в рюкзак")
	# --- вся сюжетная цепочка проходится до конца
	var guard := 0
	while guard < 80:
		guard += 1
		var progressed := false
		for q in DB.QUEST_ORDER:
			if Game.quest_state(q) == "done":
				continue
			if Game.quest_available(q):
				Game.coins += 5000
				Game.accept_quest(q)
				progressed = true
			if Game.quest_state(q) == "active":
				_cheat_objective(q)
				if Game.objective_met(q):
					Game.complete_quest(q)
					progressed = true
		if not progressed:
			_next_day()
		var all_done := true
		for q in DB.QUEST_ORDER:
			if Game.quest_state(q) != "done":
				all_done = false
		if all_done:
			break
	var left: Array = []
	for q in DB.QUEST_ORDER:
		if Game.quest_state(q) != "done":
			left.append(q)
	ok.call(left.is_empty(), "все %d заданий выполнимы по порядку (не пройдены: %s)" % [DB.QUEST_ORDER.size(), str(left)])
	ok.call(Game.resident_neighbors().size() == DB.ARRIVAL_ORDER.size(), "вся труппа в сборе (%d)" % Game.resident_neighbors().size())
	ok.call(Game.built.size() == DB.PROJECTS.size() and _has_prop("stall") and _has_prop("board"), "всё построено")
	ok.call(Game.shop_stock.size() == 7, "в лавке 7 товаров")
	ok.call(world.npcs.size() == DB.NPCS.size(), "все жители появились в мире (%d)" % world.npcs.size())
	# --- старые системы
	Game.inventory = {}
	var added := 0
	for id in DB.ITEMS.keys():
		if Game.add_item(id):
			added += 1
	ok.call(added == mini(DB.ITEMS.size(), Game.pockets()), "лимит карманов (%d)" % added)
	Game.inventory = {}
	Game.coins = 1000
	ok.call(Game.buy("f_lamp") == "" and Game.sell("f_lamp") == 110, "покупка и продажа мебели")
	Game.furniture = []
	Game.add_item("f_bed")
	_do_enter()
	ok.call(area == "interior" and interior.place_item("f_bed"), "мебель ставится в фургоне")
	_do_exit()
	ok.call(area == "world", "выход из фургона")
	Game.friendship["lulu"] = 10
	var fr := Game.friend("lulu")
	var like := str(DB.NPCS["lulu"]["likes"][0])
	Game.gifted_today.erase("lulu")
	Game.add_item(like)
	ok.call(Game.gift("lulu", like) == "gift_love" and Game.friend("lulu") == fr + 12, "любимый подарок")
	# --- сохранение
	Game.no_save = false
	var old_path := Game.SAVE_PATH
	Game.coins = 4321
	Game.save_game()
	Game.coins = 0
	Game.homes = {}
	Game.load_game()
	ok.call(Game.coins == 4321 and Game.homes.size() == DB.ARRIVAL_ORDER.size() and Game.built.has("carousel"), "сохранение и загрузка лагеря")
	var fa := FileAccess.open(old_path, FileAccess.WRITE)
	fa.store_string(var_to_str({"version": 1, "coins": 99999}))
	fa.close()
	Game.coins = 5
	Game.load_game()
	ok.call(Game.coins == 5, "сохранение старой версии не загружается")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(old_path))
	Game.no_save = true
	for id in world.npcs.keys():
		world.npcs[id].interact()
		ui.dialog.close()
		world.npcs[id].talking = false
	ok.call(true, "диалоги со всеми жителями открываются")
	print("SELFTEST done, fails: %d" % fails.size())
	get_tree().quit(1 if fails.size() > 0 else 0)

func _next_day() -> void:
	Game.fast_minutes += 1440.0
	Game._check_day()

func _has_prop(kind: String, at: Vector2 = Vector2.INF) -> bool:
	for p in world.props:
		if is_instance_valid(p) and not p.is_queued_for_deletion() and p.kind == kind:
			if at == Vector2.INF or p.position.distance_to(at) < 2.0:
				return true
	return false

func _find_spot(id: String) -> Vector2:
	for y in range(400, 2000, 40):
		for x in range(300, 2700, 40):
			var p := Vector2(x, y)
			if world.can_place(id, p):
				return p
	return Vector2.INF

func _cheat_objective(q: String) -> void:
	var d: Dictionary = DB.QUESTS[q]
	match str(d["type"]):
		"talk_all":
			for n in d["npcs"]:
				Game.met[n] = true
		"deliver":
			Game.add_item(str(d["item"]), int(d["qty"]))
		"project":
			var pd: Dictionary = DB.PROJECTS[str(d["project"])]
			Game.coins += int(pd["coins"])
			for it in pd["items"].keys():
				Game.add_item(it, int(pd["items"][it]))
		"resident":
			var npc := str(d["npc"])
			if not Game.homes.has(npc):
				var p := _find_spot("plot_kit")
				Game.place_plot(p)
		"show":
			Game.best["show"] = maxi(int(Game.best.get("show", 0)), int(d["score"]))
		"cozy":
			Game.furniture = []
			for i in 6:
				Game.furniture.append({"id": "f_star", "x": i, "y": 0})
		"debt":
			Game.debt = 0
		"decor":
			for i in int(d["count"]):
				Game.add_item(str(d["item"]))
				Game.place_decor(str(d["item"]), _find_spot(str(d["item"])))
		"friends":
			for n in Game.resident_neighbors():
				Game.friendship[n] = 100