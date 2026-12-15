extends RefCounted
## Разговоры с соседями: приветствия, болтовня, подарки, задания, просьбы, долг.

static func _pick(arr: Array) -> String:
	if arr.is_empty():
		return "…"
	return str(arr[randi() % arr.size()])

static func _end(node: Node) -> void:
	Game.ui.dialog.close()
	if node != null and is_instance_valid(node):
		node.talking = false

static func start(id: String, node: Node) -> void:
	var info: Dictionary = DB.NPCS[id]
	var first_meet := not Game.met.has(id)
	Game.register_talk(id)
	var line := ""
	if first_meet and info.has("arrive"):
		menu(id, node, Game.fmt(str(info["arrive"])))
		return
	if node != null and node.sleeping:
		line = _pick(info.get("night", []))
		Game.ui.dialog.show_line(id, Game.fmt(line), [["Не буду будить…", func(): _end(node)]])
		return
	if Game.is_night() and info.has("night") and randf() < 0.5:
		line = _pick(info["night"])
	else:
		line = _pick(info.get("greet", []))
	menu(id, node, Game.fmt(line))

static func menu(id: String, node: Node, text: String) -> void:
	var opts: Array = []
	# задания
	for q in DB.quests_of(id):
		var qd: Dictionary = DB.QUESTS[q]
		if Game.quest_available(q):
			opts.append(["Может, нужна помощь?", func(): _offer(id, node, q)])
		elif Game.quest_state(q) == "active":
			if Game.objective_met(q):
				opts.append(["Готово: «%s»!" % qd["title"], func(): _turn_in(id, node, q)])
			elif str(qd["type"]) != "talk_all" or id != "fortunato":
				opts.append(["Насчёт «%s»…" % qd["title"], func(): _remind(id, node, q)])
	# просьба дня
	var r: Dictionary = Game.requests.get(id, {})
	if not r.is_empty() and not bool(r.get("done", false)):
		if Game.count(r["item"]) >= int(r["qty"]):
			opts.append(["Отдать: %s × %d" % [DB.item_name(r["item"]), int(r["qty"])], func(): _deliver_request(id, node)])
		else:
			opts.append(["Тебе что-нибудь нужно?", func(): _ask_request(id, node)])
	# особые действия
	match id:
		"shnyr":
			opts.push_front(["Покажи товар", func(): _open_shop(node)])
		"fortunato":
			opts.append(["Как дела у шапито?", func(): _status(id, node)])
			if Game.debt > 0:
				opts.append(["Внести плату за фургон", func(): _debt_menu(id, node)])
			elif DB.WAGON_UPGRADES.has(Game.wagon_level + 1):
				opts.append(["Хочу фургон побольше", func(): _upgrade_menu(id, node)])
		"pippo":
			if Game.unlocked.has("juggling"):
				opts.append(["Потренироваться с булавами", func(): _practice(node, "juggling")])
		"lulu":
			if Game.unlocked.has("tightrope"):
				opts.append(["Потренироваться на канате", func(): _practice(node, "tightrope")])
		"velvet":
			opts.append(["Погадай мне", func(): _fortune(id, node)])
	if not Game.gifted_today.has(id) and not Game.inventory.is_empty():
		opts.append(["Подарить подарок", func(): _gift(id, node)])
	opts.append(["Поболтать", func(): _chat(id, node)])
	opts.append(["Пока!", func(): _end(node)])
	Game.ui.dialog.show_line(id, text, opts)

static func _status(id: String, node: Node) -> void:
	var parts: Array = []
	var built: Array = []
	for p in DB.PROJECTS.keys():
		if Game.built.has(p):
			built.append(str(DB.PROJECTS[p]["name"]).to_lower())
	var n := Game.resident_neighbors().size()
	parts.append("В труппе %d из %d артистов." % [n, DB.ARRIVAL_ORDER.size()])
	parts.append("Построено: " + (", ".join(built) if not built.is_empty() else "пока ничего, кроме надежд") + ".")
	if Game.invited != "" and not Game.homes.has(Game.invited):
		parts.append("%s ждёт, когда ты разметишь участок!" % DB.npc_name(Game.invited))
	elif Game.invited != "":
		parts.append("%s приедет завтра утром." % DB.npc_name(Game.invited))
	parts.append("Фонарей в лагере: %d. Всего уличных украшений: %d." % [Game.decor_count("d_lantern"), Game.decor.size()])
	_say_then_menu(id, node, " ".join(parts))

static func _open_shop(node: Node) -> void:
	_end(node)
	Game.ui.open_shop()

static func _practice(node: Node, kind: String) -> void:
	_end(node)
	Game.ui.start_minigame(kind, false)

static func _accept(id: String, node: Node, q: String) -> void:
	var qd: Dictionary = DB.QUESTS[q]
	if Game.coins < Game.quest_cost(q):
		_say_then_menu(id, node, "Колышки стоят %d монет, а у тебя пока %d. Заработай ещё — я подожду." % [Game.quest_cost(q), Game.coins])
		return
	Game.accept_quest(q)
	if str(qd["type"]) == "resident":
		_say_then_menu(id, node, "Держи колышки! Открой рюкзак, выбери их и разметь участок там, где %s будет удобно жить. Наутро артист приедет." % ("ей" if bool(DB.NPCS[str(qd["npc"])].get("fem", false)) else "ему"))
		return
	if str(qd["type"]) == "project":
		_say_then_menu(id, node, "Договорились! Как соберёшь всё нужное — приходи ко мне, и начнём строить.")
		return
	_say_then_menu(id, node, "Вот и славно! Я на тебя рассчитываю.")

static func _do_upgrade(id: String, node: Node) -> void:
	Game.upgrade_wagon()
	Game.main.interior.rebuild()
	_say_then_menu(id, node, "Готово! Рабочие уже стучат молотками. Загляни внутрь!")

static func _say_then_menu(id: String, node: Node, text: String) -> void:
	Game.ui.dialog.show_line(id, Game.fmt(text), [
		["Ещё кое-что…", func(): menu(id, node, Game.fmt("Да-да?"))],
		["Пока!", func(): _end(node)],
	])

static func _chat(id: String, node: Node) -> void:
	var info: Dictionary = DB.NPCS[id]
	var pool: Array = info.get("chatter", [])
	var line := _pick(pool)
	var r: Dictionary = Game.requests.get(id, {})
	if randf() < 0.2 and Game.hearts(id) >= 2:
		line = "Знаешь, {name}, с тобой в лагере стало веселее. Правда-правда."
	elif not r.is_empty() and not bool(r["done"]) and randf() < 0.25:
		line = "Кстати, мне бы пригодилось кое-что: %s × %d." % [DB.item_name(r["item"]), int(r["qty"])]
	_say_then_menu(id, node, line)

static func _offer(id: String, node: Node, q: String) -> void:
	var qd: Dictionary = DB.QUESTS[q]
	var txt := str(qd["offer"])
	if Game.quest_cost(q) > 0:
		txt += "\n\nКолышки для участка: %d монет." % Game.quest_cost(q)
	var rt := Game.reward_text(q)
	if rt != "":
		txt += "\n\nНаграда: " + rt
	Game.ui.dialog.show_line(id, Game.fmt(txt), [
		["Берусь!", func(): _accept(id, node, q)],
		["Не сейчас", func(): menu(id, node, Game.fmt("Ну, если передумаешь — заходи."))],
	])

static func _remind(id: String, node: Node, q: String) -> void:
	var qd: Dictionary = DB.QUESTS[q]
	_say_then_menu(id, node, str(qd["desc"]) + "\n" + Game.quest_progress(q))

static func _turn_in(id: String, node: Node, q: String) -> void:
	var qd: Dictionary = DB.QUESTS[q]
	Game.complete_quest(q)
	_say_then_menu(id, node, str(qd["done"]) + "\n\nПолучено: " + Game.reward_text(q))

static func _ask_request(id: String, node: Node) -> void:
	var r: Dictionary = Game.requests[id]
	var lines := [
		"Слушай, мне бы %s… штук %d. Принесёшь? Заплачу!",
		"Ох, как кстати! Мне нужно %s, %d шт. Выручишь?",
		"Если найдёшь %s — неси, мне нужно %d. Не обижу!",
	]
	var tmpl := str(lines[randi() % lines.size()])
	_say_then_menu(id, node, tmpl % [DB.item_name(r["item"]).to_lower(), int(r["qty"])])

static func _deliver_request(id: String, node: Node) -> void:
	var reward := Game.complete_request(id)
	if reward > 0:
		_say_then_menu(id, node, "Ура, то, что нужно! Держи %d монет. Ты настоящий друг!" % reward)
	else:
		_say_then_menu(id, node, "Хм, кажется, у тебя этого нет…")

static func _gift(id: String, node: Node) -> void:
	Game.ui.dialog.close()
	Game.ui.open_inventory_pick("Что подарить: " + DB.npc_name(id) + "?", func(item_id: String): _gift_chosen(id, node, item_id))

static func _gift_chosen(id: String, node: Node, item_id: String) -> void:
	if item_id == "":
		menu(id, node, Game.fmt("Ничего страшного, в другой раз."))
		return
	var reaction := Game.gift(id, item_id)
	_say_then_menu(id, node, str(DB.NPCS[id].get(reaction, "Спасибо!")))

static func _fortune(id: String, node: Node) -> void:
	var lines := [
		"Вижу… вижу… сегодня тебе повезёт под старыми деревьями. Потряси их.",
		"Шар показывает свет фонарей и крылья… Ночью будь внимательнее.",
		"Твоя судьба — в аплодисментах. Вечером шатёр ждёт тебя.",
		"Карты говорят: Шнырь сегодня хитрит. Но не сильно.",
		"Я вижу золото… много золота… а, нет, это просто отражение твоего носа.",
		"Остерегайся банановой кожуры. Всегда. Это общий совет.",
	]
	if Game.hearts(id) < 1:
		_say_then_menu(id, node, "Духи пока не знают тебя, дитя. Приходи почаще — и шар откроется.")
	else:
		_say_then_menu(id, node, str(lines[(Game.day_count + Game.hearts(id)) % lines.size()]))

static func _debt_menu(id: String, node: Node) -> void:
	var txt := "Долг за фургон: %d монет. У тебя: %d. Сколько внесёшь?" % [Game.debt, Game.coins]
	var opts: Array = []
	for amount in [100, 500]:
		if Game.coins >= amount and Game.debt >= amount:
			opts.append(["Внести %d" % amount, func(): _pay(id, node, amount)])
	if Game.coins > 0:
		opts.append(["Внести всё, что можно (%d)" % mini(Game.coins, Game.debt), func(): _pay(id, node, Game.coins)])
	opts.append(["В другой раз", func(): menu(id, node, Game.fmt("Без спешки, без спешки…"))])
	Game.ui.dialog.show_line(id, txt, opts)

static func _pay(id: String, node: Node, amount: int) -> void:
	var paid := Game.pay_debt(amount)
	if paid > 0:
		Sound.play("coins")
	if Game.debt <= 0:
		_say_then_menu(id, node, "Принято %d монет. И… всё! Долг погашен! Фургон — твой, {name}!" % paid)
		Game.say("Долг за фургон выплачен!")
	else:
		_say_then_menu(id, node, "Принято %d монет. Осталось %d. Благодарю!" % [paid, Game.debt])

static func _upgrade_menu(id: String, node: Node) -> void:
	var next := Game.wagon_level + 1
	var cost := int(DB.WAGON_UPGRADES[next])
	var sz: Vector2i = DB.WAGON_SIZES[next]
	var txt := "Фургон побольше? Можно! Будет %d на %d клеток вместо нынешнего, и карманов прибавится. Стоит %d монет — в долг, как обычно." % [sz.x, sz.y, cost]
	Game.ui.dialog.show_line(id, txt, [
		["Расширяем!", func(): _do_upgrade(id, node)],
		["Пожалуй, нет", func(): menu(id, node, Game.fmt("Как скажешь."))],
	])

# ---------------------------------------------------------------- вступление

static func intro() -> void:
	var lines := [
		"А-а, вот и ты! Добро пожаловать в «Сумеречное шапито», {name}! Я — Синьор Фортунато, директор, шпрехшталмейстер и большой любитель аплодисментов.",
		"Ну, «шапито» — это пока громко сказано. Здесь луг, мой фургон, тележка старьёвщика Шныря… и теперь ты. Вся наша труппа — три человека.",
		"Но у меня есть план! Поставим шатёр, позовём артистов, обустроим лагерь — и каждый вечер здесь будут аплодисменты. Мне нужен помощник. Ты ведь поможешь?",
		"Каждому клоуну нужен свой угол. Видишь скрипучий фургон у ограды? Он твой! Стоит 1500 монет… Но мы не звери — отдашь потихоньку.",
		"На лугу полно всякой всячины: попкорн, перья, пуговицы. Собирай всё, тряси деревья — Шнырь купит любой хлам. Монеты понадобятся всем нам.",
	]
	_intro_step(lines, 0)

static func _intro_step(lines: Array, i: int) -> void:
	if i >= lines.size():
		Game.accept_quest("q_arrival")
		Game.intro_done = true
		Game.ui.dialog.show_line("fortunato", Game.fmt("Для начала загляни к Шнырю — его тележка у дороги. А потом возвращайся ко мне: обсудим наш будущий шатёр!"), [
			["Вперёд!", func(): Game.ui.dialog.close()],
		])
		return
	Game.ui.dialog.show_line("fortunato", Game.fmt(lines[i]), [["Дальше", func(): _intro_step(lines, i + 1)]])
