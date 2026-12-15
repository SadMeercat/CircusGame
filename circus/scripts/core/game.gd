extends Node
## Состояние игры, время суток, задания и сохранение.

signal changed
signal toast(text: String)
signal day_changed
signal world_changed # постройки, участки, декор
signal needs_changed # изменилось, какие предметы нужны для заданий

const SAVE_PATH := "user://circus_save.txt"
const SAVE_VERSION := 2
const POCKETS := 24
const STACK := 99
const FAST_SPEED := 1.0 # игровых минут в реальную секунду в «быстром» режиме

const SAVE_KEYS := ["player_name", "coins", "debt", "fame", "wagon_level", "inventory", "furniture",
	"friendship", "met", "talked_today", "gifted_today", "quests", "unlocked", "day_id", "day_count",
	"collected", "shaken", "requests", "shop_stock", "show_done_today", "best", "settings",
	"fast_minutes", "player_pos", "in_interior", "intro_done", "stats",
	"residents", "homes", "decor", "built", "invited", "news", "farm"]

# ссылки, которые выставляет main
var ui: Node = null
var main: Node = null
var player: Node = null

var player_name := "Клёпа"
var coins := 150
var debt := 1500
var fame := 0
var wagon_level := 1
var inventory: Dictionary = {}
var furniture: Array = [] # [{id, x, y}]
var friendship: Dictionary = {}
var met: Dictionary = {}
var talked_today: Dictionary = {}
var gifted_today: Dictionary = {}
var quests: Dictionary = {} # id -> "active" / "done"
var unlocked: Dictionary = {}
var day_id := ""
var day_count := 0
var collected: Array = []
var shaken: Array = []
var requests: Dictionary = {}
var shop_stock: Array = []
var show_done_today := false
var best: Dictionary = {}
var settings: Dictionary = {"time_mode": "real"}
var fast_minutes := 9.0 * 60.0
var player_pos := Vector2(820, 1580)
var in_interior := false
var intro_done := false
var stats: Dictionary = {"shows": 0, "found": 0, "earned": 0}
var residents: Dictionary = {"fortunato": true, "shnyr": true} # кто живёт в лагере
var homes: Dictionary = {} # npc -> {x, y, state: "plot"/"home", day}
var decor: Array = [] # [{id, x, y}] уличный декор
var built: Dictionary = {} # tent, board, stall, carousel
var invited := "" # кого ждём: для него размечаем участок
var news: Array = [] # новости о приездах, показываются при встрече
## Сколько предметов, нужных для заданий, игрок продал Шнырю (тает вдвое каждый день).
## Чем больше, тем меньше бонус к их выпадению: так нельзя «фармить» деньги на заданиях.
var farm: Dictionary = {}

var no_save := false # отладочные запуски не трогают сохранение
var _autosave_t := 0.0
var _day_check_t := 0.0
var _light_tex: Texture2D = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_game()
	_check_day()

func _process(delta: float) -> void:
	if str(settings.get("time_mode", "real")) == "fast":
		fast_minutes += delta * FAST_SPEED
	_day_check_t += delta
	if _day_check_t > 1.0:
		_day_check_t = 0.0
		_check_day()
	_autosave_t += delta
	if _autosave_t > 30.0:
		_autosave_t = 0.0
		save_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()

# ---------------------------------------------------------------- время

func minutes_now() -> float:
	if str(settings.get("time_mode", "real")) == "fast":
		return fposmod(fast_minutes, 1440.0)
	var t := Time.get_time_dict_from_system()
	return float(t.hour) * 60.0 + float(t.minute) + float(t.second) / 60.0

func hour() -> float:
	return minutes_now() / 60.0

func is_night() -> bool:
	var h := hour()
	return h >= 21.0 or h < 5.5

func is_day() -> bool:
	var h := hour()
	return h >= 5.5 and h < 21.0

func is_show_time() -> bool:
	return hour() >= 18.0

func time_text() -> String:
	var m := int(minutes_now())
	return "%02d:%02d" % [m / 60, m % 60]

func part_of_day() -> String:
	var h := hour()
	if h < 5.5:
		return "Глубокая ночь"
	if h < 9.0:
		return "Утро"
	if h < 13.0:
		return "День"
	if h < 18.0:
		return "После обеда"
	if h < 21.0:
		return "Вечер — шатёр открыт!"
	return "Ночь — шатёр открыт до полуночи"

func current_day_id() -> String:
	if str(settings.get("time_mode", "real")) == "fast":
		return "F%d" % int(fast_minutes / 1440.0)
	return Time.get_date_string_from_system()

func set_time_mode(mode: String) -> void:
	if mode == "fast":
		# начинаем быстрый режим с того же времени суток
		var now := minutes_now()
		fast_minutes = floorf(fast_minutes / 1440.0) * 1440.0 + now
	settings["time_mode"] = mode
	_check_day()
	changed.emit()

func skip_to_morning() -> bool:
	if str(settings.get("time_mode", "real")) != "fast":
		return false
	var day_start := floorf(fast_minutes / 1440.0) * 1440.0
	var target := day_start + 7.0 * 60.0
	if fast_minutes >= target:
		target += 1440.0
	fast_minutes = target
	_check_day()
	return true

## 0 — светлый день, 1 — глухая ночь
func night_factor() -> float:
	var c := sky_color()
	return clampf(1.0 - (c.r + c.g + c.b) / 3.0 / 0.95, 0.0, 1.0) * 1.25

func sky_color() -> Color:
	var keys := [
		[0.0, Color(0.20, 0.22, 0.36)], [4.5, Color(0.22, 0.23, 0.38)], [6.0, Color(0.80, 0.66, 0.62)],
		[8.0, Color(1.0, 0.96, 0.88)], [16.5, Color(1.0, 0.95, 0.86)], [18.5, Color(0.95, 0.70, 0.52)],
		[20.0, Color(0.52, 0.44, 0.58)], [21.5, Color(0.26, 0.26, 0.42)], [24.0, Color(0.20, 0.22, 0.36)],
	]
	var h := hour()
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if h >= float(a[0]) and h <= float(b[0]):
			var f := (h - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0]))
			return (a[1] as Color).lerp(b[1] as Color, f)
	return Color.WHITE

func light_texture() -> Texture2D:
	if _light_tex == null:
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = gr
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 256
		tex.height = 256
		_light_tex = tex
	return _light_tex

# ---------------------------------------------------------------- новый день

func _check_day() -> void:
	var id := current_day_id()
	if id == day_id:
		return
	var first := day_id == ""
	day_id = id
	day_count += 1
	_process_arrivals()
	for fid in farm.keys():
		farm[fid] = float(farm[fid]) * 0.5
		if float(farm[fid]) < 0.1:
			farm.erase(fid)
	talked_today = {}
	gifted_today = {}
	collected = []
	shaken = []
	show_done_today = false
	_roll_requests()
	_roll_shop()
	day_changed.emit()
	changed.emit()
	if not first:
		Sound.play("day")
		toast.emit("Наступил новый день! По лагерю снова разбросаны находки.")
	save_game()

# ---------------------------------------------------------------- жители и лагерь

func _process_arrivals() -> void:
	for npc in homes.keys():
		var h: Dictionary = homes[npc]
		if str(h["state"]) == "plot" and int(h["day"]) < day_count:
			h["state"] = "home"
			h["day"] = day_count
			residents[npc] = true
			if invited == npc:
				invited = ""
			var verb := "приехала" if bool(DB.NPCS[npc].get("fem", false)) else "приехал"
			news.append("%s %s в шапито и уже обустраивается на новом месте!" % [DB.npc_name(npc), verb])
			world_changed.emit()

func is_resident(npc: String) -> bool:
	return residents.has(npc)

func resident_neighbors() -> Array:
	var out: Array = []
	for n in DB.neighbors():
		if residents.has(n):
			out.append(n)
	return out

## Новичок приехал сегодня — стоит у своего фургона
func arrived_today(npc: String) -> bool:
	return homes.has(npc) and str(homes[npc]["state"]) == "home" and int(homes[npc]["day"]) == day_count

func npc_home(npc: String) -> Vector2:
	if homes.has(npc):
		return Vector2(float(homes[npc]["x"]), float(homes[npc]["y"])) + Vector2(0, 70)
	return DB.NPCS[npc].get("home", Vector2(1500, 1200))

func place_plot(pos: Vector2) -> bool:
	if invited == "" or homes.has(invited) or not remove_item("plot_kit"):
		return false
	homes[invited] = {"x": pos.x, "y": pos.y, "state": "plot", "day": day_count}
	Sound.play("place")
	toast.emit("Участок размечен! %s приедет завтра." % DB.npc_name(invited))
	world_changed.emit()
	changed.emit()
	save_game()
	return true

func place_decor(id: String, pos: Vector2) -> bool:
	if not remove_item(id):
		return false
	decor.append({"id": id, "x": pos.x, "y": pos.y})
	Sound.play("place")
	world_changed.emit()
	changed.emit()
	save_game()
	return true

func pick_decor(index: int) -> bool:
	if index < 0 or index >= decor.size():
		return false
	var d: Dictionary = decor[index]
	if not add_item(str(d["id"])):
		say("Карманы полны — некуда убрать.")
		return false
	decor.remove_at(index)
	Sound.play("pickup", 0.9)
	world_changed.emit()
	save_game()
	return true

func decor_count(id: String) -> int:
	var n := 0
	for d in decor:
		if str(d["id"]) == id:
			n += 1
	return n

func project_missing(p: String) -> String:
	var pd: Dictionary = DB.PROJECTS[p]
	var parts: Array = []
	if coins < int(pd["coins"]):
		parts.append("монет %d из %d" % [coins, int(pd["coins"])])
	for it in pd["items"].keys():
		if count(it) < int(pd["items"][it]):
			parts.append("%s %d из %d" % [DB.item_name(it).to_lower(), count(it), int(pd["items"][it])])
	return ", ".join(parts)

func _rng(salt: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(day_id + salt)
	return r

func _roll_requests() -> void:
	requests = {}
	var r := _rng("req")
	var pool := ["popcorn", "confetti", "button", "ticket", "feather", "balloon", "rose", "glow_mushroom", "moth"]
	for npc in resident_neighbors():
		if r.randf() < 0.75:
			var it: String = pool[r.randi() % pool.size()]
			var price := int(DB.item(it).get("price", 10))
			var qty := 1 if price >= 40 else r.randi_range(2, 4)
			requests[npc] = {"item": it, "qty": qty, "done": false}

func fame_tier() -> int:
	if fame >= 200:
		return 2
	if fame >= 50:
		return 1
	return 0

func _roll_shop() -> void:
	var r := _rng("shop")
	var pool := DB.shop_pool(fame_tier())
	shop_stock = []
	if pool.has("d_lantern"):
		shop_stock.append("d_lantern") # фонари продаются всегда
		pool.erase("d_lantern")
	var size := 7 if built.has("stall") else 4
	while shop_stock.size() < size and pool.size() > 0:
		var i := r.randi() % pool.size()
		shop_stock.append(pool[i])
		pool.remove_at(i)

func refresh_shop_if_tier_changed(old_tier: int) -> void:
	if fame_tier() > old_tier:
		_roll_shop()
		toast.emit("О тебе заговорили! У Шныря появились товары получше.")

# ---------------------------------------------------------------- инвентарь

func count(id: String) -> int:
	return int(inventory.get(id, 0))

func slots_used() -> int:
	var n := 0
	for id in inventory.keys():
		n += int(ceil(float(inventory[id]) / float(STACK)))
	return n

func pockets() -> int:
	return POCKETS + (wagon_level - 1) * 6

func can_add(id: String, n: int = 1) -> bool:
	var have := count(id)
	var need := int(ceil(float(have + n) / float(STACK))) - int(ceil(float(have) / float(STACK)))
	return slots_used() + need <= pockets()

func add_item(id: String, n: int = 1) -> bool:
	if not can_add(id, n):
		return false
	inventory[id] = count(id) + n
	changed.emit()
	return true

func remove_item(id: String, n: int = 1) -> bool:
	if count(id) < n:
		return false
	inventory[id] = count(id) - n
	if int(inventory[id]) <= 0:
		inventory.erase(id)
	changed.emit()
	return true

func add_coins(n: int) -> void:
	coins += n
	if n > 0:
		stats["earned"] = int(stats.get("earned", 0)) + n
	changed.emit()

func sell(id: String, n: int = 1) -> int:
	n = mini(n, count(id))
	if n <= 0:
		return 0
	# сколько из проданного уводит запас ниже нужного для заданий
	var req := int(required_items().get(id, 0))
	var below := mini(n, req - (count(id) - n))
	if below > 0:
		farm[id] = float(farm.get(id, 0.0)) + below
		needs_changed.emit()
	remove_item(id, n)
	var total := DB.sell_price(id) * n
	add_coins(total)
	return total

func buy(id: String) -> String:
	var price := int(DB.item(id).get("price", 0))
	if coins < price:
		return "Не хватает монет."
	if not can_add(id):
		return "Карманы полны!"
	coins -= price
	add_item(id)
	return ""

# ---------------------------------------------------------------- дружба

func friend(npc: String) -> int:
	return int(friendship.get(npc, 0))

func hearts(npc: String) -> int:
	return clampi(friend(npc) / 20, 0, 5)

func friend_add(npc: String, n: int) -> void:
	var before := hearts(npc)
	friendship[npc] = clampi(friend(npc) + n, 0, 100)
	if hearts(npc) > before:
		toast.emit("%s: дружба выросла! %d из 5 сердечек." % [DB.npc_name(npc), hearts(npc)])
	changed.emit()

## Возвращает true, если это первый разговор за день.
func register_talk(npc: String) -> bool:
	met[npc] = true
	if talked_today.has(npc):
		return false
	talked_today[npc] = true
	friend_add(npc, 3)
	return true

func gift(npc: String, id: String) -> String:
	if not remove_item(id):
		return "gift_meh"
	gifted_today[npc] = true
	Sound.play("gift")
	var info: Dictionary = DB.NPCS.get(npc, {})
	var reaction := "gift_ok"
	if id in info.get("likes", []):
		reaction = "gift_love"
		friend_add(npc, 12)
	elif id in info.get("dislikes", []):
		reaction = "gift_meh"
		friend_add(npc, 1)
	elif DB.is_furniture(id):
		reaction = "gift_love"
		friend_add(npc, 10)
	else:
		friend_add(npc, 5)
	return reaction

# ---------------------------------------------------------------- задания

func quest_state(q: String) -> String:
	return str(quests.get(q, ""))

func quest_available(q: String) -> bool:
	if quests.has(q):
		return false
	if not residents.has(str(DB.QUESTS[q]["giver"])):
		return false
	for r in DB.QUESTS[q].get("requires", []):
		if quest_state(r) != "done":
			return false
	return true

## Цена колышков для участка нового жителя
## Сколько каждого предмета требуют все активные задания (доставка и постройки)
func required_items() -> Dictionary:
	var req := {}
	for q in quests.keys():
		if str(quests[q]) != "active":
			continue
		var d: Dictionary = DB.QUESTS[q]
		match str(d["type"]):
			"deliver":
				req[str(d["item"])] = int(req.get(str(d["item"]), 0)) + int(d["qty"])
			"project":
				var items: Dictionary = DB.PROJECTS[str(d["project"])]["items"]
				for it in items.keys():
					req[it] = int(req.get(it, 0)) + int(items[it])
	return req

## Чего не хватает для активных заданий: id -> сколько ещё найти
func needed_items() -> Dictionary:
	var need := {}
	var req := required_items()
	for id in req.keys():
		var miss := int(req[id]) - count(id)
		if miss > 0:
			need[id] = miss
	return need

## Множитель бонуса к выпадению нужного предмета: 1 — честная игра, стремится к 0 при продаже нужного
func quest_boost(id: String) -> float:
	return exp(-float(farm.get(id, 0.0)) * 0.35)

## Название задания, которому нужен предмет (для подсказок)
func quest_needing(id: String) -> String:
	for q in quests.keys():
		if str(quests[q]) != "active":
			continue
		var d: Dictionary = DB.QUESTS[q]
		if str(d["type"]) == "deliver" and str(d["item"]) == id:
			return str(d["title"])
		if str(d["type"]) == "project" and DB.PROJECTS[str(d["project"])]["items"].has(id):
			return str(d["title"])
	return ""

func quest_cost(q: String) -> int:
	return int(DB.QUESTS[q].get("kit_price", 0))

func accept_quest(q: String) -> void:
	var d: Dictionary = DB.QUESTS[q]
	if str(d["type"]) == "resident":
		coins -= quest_cost(q)
		inventory["plot_kit"] = count("plot_kit") + 1
		invited = str(d["npc"])
	quests[q] = "active"
	needs_changed.emit()
	toast.emit("Новое задание: " + str(DB.QUESTS[q]["title"]))
	changed.emit()
	save_game()

func objective_met(q: String) -> bool:
	var d: Dictionary = DB.QUESTS[q]
	match str(d["type"]):
		"talk_all":
			for n in d["npcs"]:
				if not met.has(n):
					return false
			return true
		"deliver":
			return count(d["item"]) >= int(d["qty"])
		"show":
			return int(best.get("show", 0)) >= int(d["score"])
		"cozy":
			return cozy_score() >= int(d["value"])
		"debt":
			return debt <= 0
		"project":
			return project_missing(str(d["project"])) == ""
		"resident":
			return residents.has(str(d["npc"]))
		"decor":
			return decor_count(str(d["item"])) >= int(d["count"])
		"friends":
			for n in resident_neighbors():
				if hearts(n) < int(d["hearts"]):
					return false
			return true
	return false

func quest_progress(q: String) -> String:
	var d: Dictionary = DB.QUESTS[q]
	match str(d["type"]):
		"talk_all":
			var n := 0
			for id in d["npcs"]:
				if met.has(id):
					n += 1
			return "Знакомства: %d / %d" % [n, d["npcs"].size()]
		"deliver":
			return "%s: %d / %d" % [DB.item_name(d["item"]), mini(count(d["item"]), int(d["qty"])), int(d["qty"])]
		"show":
			return "Лучший номер: %d / %d очков" % [int(best.get("show", 0)), int(d["score"])]
		"cozy":
			return "Уют фургона: %d / %d" % [cozy_score(), int(d["value"])]
		"debt":
			return "Осталось выплатить: %d монет" % debt
		"project":
			var miss := project_missing(str(d["project"]))
			return "Всё собрано! Отнеси директору." if miss == "" else "Не хватает: " + miss
		"resident":
			var npc := str(d["npc"])
			if residents.has(npc):
				return "%s уже в лагере!" % DB.npc_name(npc)
			if homes.has(npc):
				return "Участок размечен — ждём приезда завтра."
			return "Разметь участок: Рюкзак → Колышки → «Разметить участок»."
		"decor":
			return "%s в лагере: %d / %d" % [DB.item_name(str(d["item"])), decor_count(str(d["item"])), int(d["count"])]
		"friends":
			var ok := 0
			var all := resident_neighbors()
			for n2 in all:
				if hearts(n2) >= int(d["hearts"]):
					ok += 1
			return "Близкие друзья: %d / %d" % [ok, all.size()]
	return ""

func complete_quest(q: String) -> void:
	var d: Dictionary = DB.QUESTS[q]
	if str(d["type"]) == "deliver":
		remove_item(d["item"], int(d["qty"]))
	if str(d["type"]) == "project":
		var pd: Dictionary = DB.PROJECTS[str(d["project"])]
		coins -= int(pd["coins"])
		for it in pd["items"].keys():
			remove_item(it, int(pd["items"][it]))
		built[str(d["project"])] = true
		if str(d["project"]) == "stall":
			_roll_shop()
		world_changed.emit()
	var rw: Dictionary = d.get("reward", {})
	var old_tier := fame_tier()
	if rw.has("coins"):
		add_coins(int(rw["coins"]))
	if rw.has("fame"):
		fame += int(rw["fame"])
	if rw.has("unlock"):
		unlocked[str(rw["unlock"])] = true
	if rw.has("friend"):
		friend_add(str(d["giver"]), int(rw["friend"]))
	if rw.has("item"):
		if not add_item(str(rw["item"])):
			# карманы полны — кладём сразу в фургон
			furniture.append({"id": str(rw["item"]), "x": -1, "y": -1})
			toast.emit("Карманы полны — подарок отправлен в фургон.")
	quests[q] = "done"
	needs_changed.emit()
	Sound.play("quest")
	refresh_shop_if_tier_changed(old_tier)
	toast.emit("Задание выполнено: " + str(d["title"]))
	changed.emit()
	save_game()

func reward_text(q: String) -> String:
	var rw: Dictionary = DB.QUESTS[q].get("reward", {})
	var parts: Array = []
	if DB.QUESTS[q].has("project"):
		parts.append("построено: " + str(DB.PROJECTS[str(DB.QUESTS[q]["project"])]["name"]))
	if rw.has("coins"):
		parts.append("%d монет" % int(rw["coins"]))
	if rw.has("fame"):
		parts.append("+%d славы" % int(rw["fame"]))
	if rw.has("item"):
		parts.append(DB.item_name(str(rw["item"])))
	if rw.has("unlock"):
		match str(rw["unlock"]):
			"juggling": parts.append("номер «Жонглирование»")
			"tightrope": parts.append("номер «Канат»")
			"gold_nose": parts.append("золотой нос")
	return ", ".join(parts)

## Есть ли у соседа что-то для игрока: "!" — задание, "?" — просьба
func npc_marker(npc: String) -> String:
	for q in DB.quests_of(npc):
		if quest_available(q):
			return "!"
		if quest_state(q) == "active" and objective_met(q):
			return "!"
	var r: Dictionary = requests.get(npc, {})
	if not r.is_empty() and not bool(r.get("done", false)):
		return "?"
	return ""

func complete_request(npc: String) -> int:
	var r: Dictionary = requests.get(npc, {})
	if r.is_empty() or bool(r["done"]):
		return 0
	if not remove_item(r["item"], int(r["qty"])):
		return 0
	r["done"] = true
	var reward := DB.sell_price(str(r["item"])) * int(r["qty"]) * 2 + 20
	add_coins(reward)
	Sound.play("coins")
	friend_add(npc, 8)
	save_game()
	return reward

# ---------------------------------------------------------------- долг, фургон, шоу

func pay_debt(amount: int) -> int:
	amount = mini(amount, mini(coins, debt))
	if amount <= 0:
		return 0
	coins -= amount
	debt -= amount
	changed.emit()
	save_game()
	return amount

func upgrade_wagon() -> bool:
	if debt > 0 or not DB.WAGON_UPGRADES.has(wagon_level + 1):
		return false
	wagon_level += 1
	debt = int(DB.WAGON_UPGRADES[wagon_level])
	changed.emit()
	save_game()
	return true

func cozy_score() -> int:
	var total := 0
	var kinds := {}
	for f in furniture:
		if int(f.get("x", -1)) < 0:
			continue
		total += int(DB.item(str(f["id"])).get("cozy", 0))
		kinds[str(f["id"])] = true
	return total + kinds.size() * 2

func record_show(kind: String, score: int) -> Dictionary:
	var old_tier := fame_tier()
	show_done_today = true
	stats["shows"] = int(stats.get("shows", 0)) + 1
	best["show"] = maxi(int(best.get("show", 0)), score)
	best[kind] = maxi(int(best.get(kind, 0)), score)
	var money := score / 2 + 30
	var fame_gain := maxi(1, score / 25)
	add_coins(money)
	fame += fame_gain
	var roses := 0
	if score >= 300:
		roses = 1 + score / 400
		for i in roses:
			add_item("rose")
	refresh_shop_if_tier_changed(old_tier)
	changed.emit()
	save_game()
	return {"money": money, "fame": fame_gain, "roses": roses}

func record_practice(kind: String, score: int) -> bool:
	var key := "practice_" + kind
	var rec := score > int(best.get(key, 0))
	best[key] = maxi(int(best.get(key, 0)), score)
	return rec

# ---------------------------------------------------------------- сохранение

func save_game() -> void:
	if no_save:
		return
	if player != null and not in_interior and is_instance_valid(player):
		player_pos = player.global_position
	var d := {"version": SAVE_VERSION}
	for k in SAVE_KEYS:
		d[k] = get(k)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(var_to_str(d))
		f.close()

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var v = str_to_var(f.get_as_text())
	f.close()
	if typeof(v) != TYPE_DICTIONARY:
		return
	var d: Dictionary = v
	if int(d.get("version", 1)) < SAVE_VERSION:
		return # сохранение прежней версии игры: начинаем заново
	for k in SAVE_KEYS:
		if d.has(k) and d[k] != null:
			set(k, d[k])

func new_game() -> void:
	player = null
	ui = null
	main = null
	_reset_state()
	get_tree().paused = false
	get_tree().reload_current_scene()

func _reset_state() -> void:
	player_name = "Клёпа"
	coins = 150
	debt = 1500
	fame = 0
	wagon_level = 1
	inventory = {}
	furniture = []
	friendship = {}
	met = {}
	quests = {}
	unlocked = {}
	best = {}
	day_id = ""
	day_count = 0
	fast_minutes = 9.0 * 60.0
	player_pos = Vector2(820, 1580)
	in_interior = false
	intro_done = false
	stats = {"shows": 0, "found": 0, "earned": 0}
	residents = {"fortunato": true, "shnyr": true}
	homes = {}
	decor = []
	built = {}
	invited = ""
	news = []
	farm = {}
	var mode := str(settings.get("time_mode", "real"))
	settings = {"time_mode": mode, "music_vol": settings.get("music_vol", 0.7), "sfx_vol": settings.get("sfx_vol", 0.8)}
	_check_day()

func ui_blocking() -> bool:
	return ui != null and is_instance_valid(ui) and ui.is_blocking()

func say(text: String) -> void:
	toast.emit(text)

func fmt(text: String) -> String:
	return text.replace("{name}", player_name)
