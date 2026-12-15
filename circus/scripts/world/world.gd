extends Node2D
## Цирковой лагерь. Постоянная часть — деревья, ограда, фургоны игрока и директора;
## изменяемая — постройки, участки и дома жителей, уличный декор (пересобирается по Game.world_changed).

const PropScript = preload("res://scripts/world/prop.gd")
const SpotScript = preload("res://scripts/world/spot.gd")
const NpcScript = preload("res://scripts/world/npc.gd")
const CollectScript = preload("res://scripts/world/collectible.gd")
const GroundScript = preload("res://scripts/world/ground.gd")

const MAP := Rect2(0, 0, 3000, 2200)
const FENCE := Rect2(140, 180, 2720, 1880)
const TENT_POS := Vector2(1500, 860)
const PLAYER_WAGON := Vector2(800, 1520)

var actors: Node2D
var ground: Node2D
var props: Array = []
var npcs: Dictionary = {}
var collectibles: Array = []
var obstacles: Array = []
var trees: Array = []
var _vis_t := 0.0

var PATHS: Array = [
	[Vector2(800, 1545), Vector2(1100, 1470), Vector2(1500, 1590), Vector2(1900, 1480), Vector2(2400, 1650)],
	[Vector2(1500, 1590), Vector2(1480, 1250), Vector2(1500, 890)],
	[Vector2(470, 1030), Vector2(800, 1110), Vector2(1200, 1000), Vector2(1500, 890), Vector2(1850, 940), Vector2(2200, 990), Vector2(2550, 990)],
	[Vector2(1060, 620), Vector2(1250, 770), Vector2(1500, 890)],
	[Vector2(2060, 580), Vector2(1800, 740), Vector2(1500, 890)],
]

const PlacerScript = preload("res://scripts/world/placer.gd")

const DIRECTOR_WAGON := Vector2(1180, 1230)
const STALL_POS := Vector2(1500, 1520)
const BOARD_POS := Vector2(1230, 950)
const CAROUSEL_POS := Vector2(2040, 1220)
## Места, зарезервированные под будущие постройки
const RESERVED := [Rect2(1350, 1400, 300, 160), Rect2(1160, 900, 140, 70), Rect2(1880, 1130, 320, 130)]

var static_obstacles: Array = []
var camp: Array = [] # узлы, которые пересобираются при изменении лагеря
var placer: Node2D = null
var placing := ""

func _ready() -> void:
	ground = GroundScript.new()
	ground.map_rect = MAP
	ground.fence_rect = FENCE
	ground.paths = PATHS
	ground.ring_center = TENT_POS + Vector2(0, 60)
	add_child(ground)
	actors = Node2D.new()
	actors.name = "Actors"
	actors.y_sort_enabled = true
	add_child(actors)
	_build_layout()
	_build_bounds()
	_build_trees()
	static_obstacles = obstacles.duplicate()
	_rebuild_camp()
	Game.day_changed.connect(_respawn_collectibles)
	Game.world_changed.connect(_rebuild_camp)
	Game.needs_changed.connect(_respawn_collectibles)
	_respawn_collectibles()

func add_prop(kind: String, pos: Vector2, opts: Dictionary = {}, dynamic: bool = false):
	var p := PropScript.new()
	p.setup(kind, pos, opts)
	actors.add_child(p)
	props.append(p)
	obstacles.append(p.footprint_rect())
	if dynamic:
		camp.append(p)
	return p

func add_spot(pos: Vector2, label: String, action: Callable, radius: float = 90.0, dynamic: bool = false):
	var s := SpotScript.new()
	s.setup(pos, label, action, radius)
	actors.add_child(s)
	if dynamic:
		camp.append(s)
	return s

## Постоянная часть лагеря: фургоны игрока и директора, указатель, мелочи
func _build_layout() -> void:
	add_prop("wagon", PLAYER_WAGON, {"variant": "player", "body": Color(0.52, 0.45, 0.32), "roof": Color(0.32, 0.30, 0.38), "trim": Color(0.75, 0.55, 0.35), "label": "", "sd": 3.0})
	add_spot(PLAYER_WAGON + Vector2(0, 26), "Войти в свой фургон", func(): Game.main.enter_interior(), 70.0)
	var dw = add_prop("wagon", DIRECTOR_WAGON, {"body": Color(0.50, 0.17, 0.15), "roof": Color(0.22, 0.18, 0.22), "trim": Color(0.85, 0.66, 0.25), "label": "ДИРЕКТОР", "sd": 11.0})
	dw.make_interactive("Постучать в фургон директора", func(): _knock("fortunato"), 70.0, Vector2(0, 26))
	add_prop("signpost", Vector2(1010, 1420))
	add_prop("lantern", PLAYER_WAGON + Vector2(150, 30), {"light_pos": Vector2(16, -80)})
	add_prop("lantern", DIRECTOR_WAGON + Vector2(-150, 30), {"light_pos": Vector2(16, -80)})
	add_prop("lantern", STALL_POS + Vector2(-170, 40), {"light_pos": Vector2(16, -80)})
	for d in [["crate", Vector2(960, 1560)], ["barrel", Vector2(1330, 1290)], ["hay", Vector2(560, 1450)],
			["rock", Vector2(400, 1700)], ["rock", Vector2(2600, 400)], ["rock", Vector2(1300, 1880)], ["rock", Vector2(2750, 1300)]]:
		add_prop(d[0], d[1])
	for i in 18:
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + i
		var p := _free_point(rng, 50.0)
		if p != Vector2.INF:
			add_prop("bush", p)
	# передняя ограда (рисуется поверх игрока, когда тот у края)
	add_prop("fence_row", Vector2(FENCE.position.x, FENCE.end.y), {"length": FENCE.size.x})

## Изменяемая часть: постройки, участки, дома жителей, уличный декор
func _rebuild_camp() -> void:
	for n in camp:
		if is_instance_valid(n):
			props.erase(n)
			n.queue_free()
	camp = []
	obstacles = static_obstacles.duplicate()
	# шатёр
	if Game.built.has("tent"):
		add_prop("big_tent", TENT_POS, {}, true)
		var entrance = add_spot(TENT_POS + Vector2(0, 34), "Войти в шатёр", func(): Game.ui.open_show_menu(), 95.0, true)
		entrance.label_func = func(): return "Войти в шатёр — представление!" if Game.is_show_time() else "Войти в шатёр — репетиция"
	else:
		add_prop("site", TENT_POS + Vector2(0, 60), {"w": 560.0, "label": "Здесь будет шатёр!"}, true)
		add_spot(TENT_POS + Vector2(-150, 70), "Осмотреть стройплощадку", func(): _site_info("tent", "q_tent"), 120.0, true)
	# лавка или тележка Шныря
	if Game.built.has("stall"):
		add_prop("stall", STALL_POS, {}, true)
	else:
		add_prop("cart", STALL_POS + Vector2(-10, 10), {}, true)
	# доска объявлений
	if Game.built.has("board"):
		var b = add_prop("board", BOARD_POS, {}, true)
		b.make_interactive("Читать доску объявлений", func(): Game.ui.show_board(), 80.0)
	# карусель
	var fixed := Game.built.has("carousel")
	var car = add_prop("carousel", CAROUSEL_POS, {"fixed": fixed, "light": fixed, "light_pos": Vector2(0, -190), "light_scale": 3.0}, true)
	if fixed:
		car.make_interactive("Прокатиться на карусели", func(): Game.ui.flavor("Ты делаешь круг на деревянной лошадке. Музыка играет, голова кружится, а на душе — праздник."), 150.0, Vector2(0, 30))
	else:
		car.make_interactive("Осмотреть старую карусель", func(): _site_info("carousel", "q_carousel"), 150.0, Vector2(0, 30))
	# участки и дома жителей
	for npc in Game.homes.keys():
		var h: Dictionary = Game.homes[npc]
		var pos := Vector2(float(h["x"]), float(h["y"]))
		if str(h["state"]) == "plot":
			add_prop("plot", pos, {"label": "Участок: " + DB.npc_name(npc)}, true)
			obstacles.append(Rect2(pos + PlacerScript.local_rect("plot_kit").position, PlacerScript.local_rect("plot_kit").size))
			var sp = add_spot(pos + Vector2(0, -20), "Осмотреть участок", func(): Game.ui.flavor("Колышки стоят ровно, верёвка натянута. Завтра утром сюда приедет новый житель!"), 90.0, true)
			sp.label_func = func(): return "Участок: " + DB.npc_name(npc)
		else:
			_home_of(npc, pos)
	# уличный декор
	for i in Game.decor.size():
		var d: Dictionary = Game.decor[i]
		var id := str(d["id"])
		var pr := str(DB.item(id).get("prop", "crate"))
		var opts := {"light_pos": Vector2(16, -80)} if pr == "lantern" else {}
		var dp = add_prop(pr, Vector2(float(d["x"]), float(d["y"])), opts, true)
		dp.make_interactive("Убрать в рюкзак: " + DB.item_name(id), _pick_decor.bind(i), 48.0, Vector2(0, 10))
	_spawn_npcs()
	set_night(Game.night_factor())

func _home_of(npc: String, pos: Vector2) -> void:
	var w: Dictionary = DB.NPCS[npc].get("wagon", {})
	if bool(w.get("tent", false)):
		var vt = add_prop("small_tent", pos, {}, true)
		vt.make_interactive("Шатёр гадалки", func(): _knock(npc), 80.0, Vector2(0, 30))
		return
	var opts := w.duplicate()
	opts["sd"] = pos.x * 0.01
	var wg = add_prop("wagon", pos, opts, true)
	wg.make_interactive("Постучать в фургон", func(): _knock(npc), 70.0, Vector2(0, 26))

func _pick_decor(i: int) -> void:
	var id := str(Game.decor[i]["id"]) if i < Game.decor.size() else ""
	if Game.pick_decor(i):
		Game.say("Убрано в рюкзак: " + DB.item_name(id))

func _site_info(project: String, quest: String) -> void:
	var nm := str(DB.PROJECTS[project]["name"])
	if Game.quest_state(quest) == "active":
		Game.ui.flavor("%s. %s" % [nm, Game.quest_progress(quest)])
	elif project == "carousel":
		Game.ui.flavor("Старая карусель скрипит на ветру. У лошадок облезла краска, а одного сегмента крыши нет. Фортунато говорит, когда-нибудь её починят.")
	else:
		Game.ui.flavor("Колышки, свёрнутая парусина и куча шестов. Фортунато мечтает поставить здесь большой шатёр — поговори с ним.")

func _knock(npc: String) -> void:
	Sound.play("knock")
	var n = npcs.get(npc)
	var nm := DB.npc_name(npc)
	if n != null and n.sleeping:
		Game.ui.flavor("Из-за двери доносится сонное сопение. %s спит." % nm)
	elif n != null and n.global_position.distance_to(Game.player.global_position) < 260.0:
		Game.ui.flavor("Тук-тук! %s стоит прямо рядом с тобой и удивлённо моргает." % nm)
	else:
		Game.ui.flavor("Тук-тук… Никого нет дома. %s где-то гуляет по лагерю." % nm)

# ---------------------------------------------------------------- расстановка

func begin_place(id: String) -> void:
	end_place()
	placing = id
	placer = PlacerScript.new()
	placer.item_id = id
	actors.add_child(placer)
	_update_placer()

func end_place() -> void:
	placing = ""
	if placer != null and is_instance_valid(placer):
		placer.queue_free()
	placer = null

func place_point() -> Vector2:
	var pl: Node2D = Game.player
	var dist := 185.0 if placing == "plot_kit" else 75.0
	return (pl.global_position + Vector2(float(pl.facing) * dist, 8.0)).round()

func can_place(id: String, pos: Vector2) -> bool:
	var lr: Rect2 = PlacerScript.local_rect(id)
	var r := Rect2(pos + lr.position, lr.size)
	if not FENCE.grow(-50).encloses(r):
		return false
	var margin := 22.0 if id == "plot_kit" else 6.0
	for o in obstacles:
		if (o as Rect2).grow(margin).intersects(r):
			return false
	for o in RESERVED:
		if (o as Rect2).intersects(r):
			return false
	if Rect2(TENT_POS.x - 340, TENT_POS.y - 260, 680, 360).intersects(r):
		return false
	if Rect2(PLAYER_WAGON.x - 70, PLAYER_WAGON.y - 10, 140, 70).intersects(r):
		return false
	if Rect2(DIRECTOR_WAGON.x - 70, DIRECTOR_WAGON.y - 10, 140, 90).intersects(r):
		return false
	var pl: Node2D = Game.player
	if r.grow(8).has_point(pl.global_position):
		return false
	return true

func _update_placer() -> void:
	if placer == null:
		return
	var p := place_point()
	placer.position = p
	placer.valid = can_place(placing, p)

func confirm_place() -> void:
	if placer == null:
		return
	var id := placing
	var p := place_point()
	if not can_place(id, p):
		Game.say("Здесь не получится — мешает что-то рядом. Отойди на свободное место.")
		Sound.play("error")
		return
	var ok := false
	if id == "plot_kit":
		ok = Game.place_plot(p)
	else:
		ok = Game.place_decor(id, p)
	if not ok:
		end_place()
		Game.ui.end_place()
		return
	if id != "plot_kit" and Game.count(id) > 0:
		begin_place(id) # можно ставить ещё такие же
		Game.ui.update_place_bar()
	else:
		end_place()
		Game.ui.end_place()
func _build_bounds() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	for r in [Rect2(FENCE.position.x - 200, FENCE.position.y - 200, FENCE.size.x + 400, 200),
			Rect2(FENCE.position.x - 200, FENCE.end.y - 10, FENCE.size.x + 400, 200),
			Rect2(FENCE.position.x - 200, FENCE.position.y, 200, FENCE.size.y),
			Rect2(FENCE.end.x, FENCE.position.y, 200, FENCE.size.y)]:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r.size
		cs.shape = sh
		cs.position = r.get_center()
		body.add_child(cs)
	add_child(body)

func _near_path(p: Vector2, dist: float) -> bool:
	for path in PATHS:
		for k in range(path.size() - 1):
			var c := Geometry2D.get_closest_point_to_segment(p, path[k], path[k + 1])
			if c.distance_to(p) < dist:
				return true
	return false

func _blocked(p: Vector2, margin: float) -> bool:
	for r in obstacles:
		if (r as Rect2).grow(margin).has_point(p):
			return true
	if p.distance_to(TENT_POS) < 330.0 and p.y < TENT_POS.y + 20.0:
		return true
	for r in RESERVED:
		if (r as Rect2).grow(margin).has_point(p):
			return true
	return false

func _free_point(rng: RandomNumberGenerator, margin: float, inset: float = 80.0) -> Vector2:
	for attempt in 40:
		var p := Vector2(rng.randf_range(FENCE.position.x + inset, FENCE.end.x - inset), rng.randf_range(FENCE.position.y + inset, FENCE.end.y - inset))
		if _blocked(p, margin) or _near_path(p, 50.0):
			continue
		return p
	return Vector2.INF

func _build_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# деревья внутри лагеря — их можно трясти
	var idx := 0
	for i in 26:
		var p := _free_point(rng, 70.0, 60.0)
		if p == Vector2.INF:
			continue
		var tr = add_prop("tree", p, {"sd": float(i) * 3.7 + 1.0})
		var tree_id := idx
		idx += 1
		tr.make_interactive("Потрясти дерево", func(): _shake_tree(tree_id, tr), 70.0, Vector2(0, 16))
		tr.label_func = func(): return "" if Game.shaken.has(tree_id) else "Потрясти дерево"
		trees.append(tr)
	# лес за оградой (декор)
	for i in 150:
		var p := Vector2(rng.randf_range(-200, MAP.end.x + 200), rng.randf_range(-100, MAP.end.y + 300))
		if FENCE.grow(40).has_point(p):
			continue
		var tr2 := PropScript.new()
		tr2.setup("tree", p, {"sd": float(i) * 5.3, "footprint": Vector2.ZERO})
		actors.add_child(tr2)

func _shake_tree(tree_id: int, tr) -> void:
	if Game.shaken.has(tree_id):
		return
	Game.shaken.append(tree_id)
	Sound.play("shake", randf_range(0.9, 1.1))
	var tw: Tween = tr.create_tween()
	tw.tween_property(tr, "rotation", 0.04, 0.06)
	tw.tween_property(tr, "rotation", -0.04, 0.08)
	tw.tween_property(tr, "rotation", 0.02, 0.08)
	tw.tween_property(tr, "rotation", 0.0, 0.06)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Game.day_id + str(tree_id) + "tree")
	# сначала — шанс уронить то, чего не хватает для заданий
	var need := Game.needed_items()
	var want := _pick_needed(rng, need)
	if want != "" and rng.randf() < quest_drop_chance(want):
		var cheap := int(DB.item(want).get("price", 10)) < 40
		var qty := mini(int(need[want]), rng.randi_range(1, 2) if cheap else 1)
		if Game.add_item(want, qty):
			var many := " × %d" % qty if qty > 1 else ""
			Game.say("С дерева упало: %s%s — как раз для задания «%s»!" % [DB.item_name(want), many, Game.quest_needing(want)])
			Sound.play("pickup")
		else:
			Game.say("Что-то упало, но карманы полны…")
		Game.save_game()
		return
	var roll := rng.randf()
	if roll < 0.30:
		var c := rng.randi_range(3, 12) * 10
		Game.add_coins(c)
		Game.say("С дерева упал кошелёк! +%d монет." % c)
	elif roll < 0.62:
		var it: String = ["button", "feather", "ticket", "balloon", "confetti"][rng.randi() % 5]
		if Game.add_item(it):
			Game.say("С дерева упало: " + DB.item_name(it))
		else:
			Game.say("Что-то упало, но карманы полны…")
	elif roll < 0.68:
		if Game.add_item("horseshoe"):
			Game.say("Ого! С дерева упала подкова. Как она туда попала?")
	elif roll < 0.80:
		Game.say("С дерева с возмущённым писком спрыгнула белка.")
	else:
		Game.say("Посыпались сухие листья. Больше ничего.")
	Game.save_game()

func _spawn_npcs() -> void:
	for id in DB.NPCS.keys():
		if not Game.is_resident(id) or npcs.has(id):
			continue
		var n := NpcScript.new()
		n.setup(id)
		actors.add_child(n)
		npcs[id] = n

func _respawn_collectibles() -> void:
	for c in collectibles:
		if is_instance_valid(c):
			c.queue_free()
	collectibles = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Game.day_id + "spawn")
	var list: Array = []
	for i in 20:
		list.append(_weighted(rng, DB.SPAWN_DAY))
	for i in 7:
		list.append(_weighted(rng, DB.SPAWN_NIGHT))
	for i in list.size():
		var p := _free_point(rng, 30.0)
		if p == Vector2.INF or Game.collected.has(i):
			continue
		var c := CollectScript.new()
		c.setup(list[i], i, p)
		actors.add_child(c)
		collectibles.append(c)
	_spawn_quest_finds()

## Бонусный шанс найти предмет для задания: дешёвые чаще, дорогие реже;
## умножается на Game.quest_boost — он падает к нулю, если нужное продавать.
static func quest_drop_chance(id: String) -> float:
	var base := 0.5 if int(DB.item(id).get("price", 10)) < 40 else 0.25
	return base * Game.quest_boost(id)

## Случайный недостающий для заданий предмет, который может появиться сейчас (ночные — только ночью)
func _pick_needed(rng: RandomNumberGenerator, need: Dictionary) -> String:
	var opts: Array = []
	for id in need.keys():
		var when := str(DB.item(id).get("time", ""))
		if (when == "night" and not Game.is_night()) or (when == "day" and Game.is_night()):
			continue
		opts.append(id)
	if opts.is_empty():
		return ""
	opts.sort()
	return str(opts[rng.randi() % opts.size()])

## Дополнительные находки на земле для недостающих предметов заданий
func _spawn_quest_finds() -> void:
	var need := Game.needed_items()
	var ids: Array = need.keys()
	ids.sort()
	var order: Array = DB.ITEMS.keys()
	for id in ids:
		var chance := 0.8 * Game.quest_boost(id)
		for k in mini(int(need[id]), 3):
			var idx := 100 + order.find(id) * 10 + k
			var r := RandomNumberGenerator.new()
			r.seed = hash(Game.day_id + str(id) + str(k) + "quest")
			if r.randf() >= chance or Game.collected.has(idx):
				continue
			var p := _free_point(r, 30.0)
			if p == Vector2.INF:
				continue
			var c := CollectScript.new()
			c.setup(str(id), idx, p)
			actors.add_child(c)
			collectibles.append(c)

func _weighted(rng: RandomNumberGenerator, table: Array) -> String:
	var total := 0
	for e in table:
		total += int(e[1])
	var r := rng.randi_range(0, total - 1)
	for e in table:
		r -= int(e[1])
		if r < 0:
			return str(e[0])
	return str(table[0][0])

func set_night(n: float) -> void:
	for p in props:
		p.set_night(n)

func _process(delta: float) -> void:
	if placer != null:
		_update_placer()
	_vis_t += delta
	if _vis_t > 1.0:
		_vis_t = 0.0
		for c in collectibles:
			if is_instance_valid(c):
				c.update_visibility()

func player_door() -> Vector2:
	return PLAYER_WAGON + Vector2(0, 40)
