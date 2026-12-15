extends "res://scripts/ui/overlay.gd"
## Журнал: задания, просьбы соседей, дружба, достижения.

var list: VBoxContainer

func _ready() -> void:
	_init_overlay("Дневник клоуна", 760)
	var s := scroll(470)
	body.add_child(s[0])
	list = s[1]

func _section(txt: String) -> void:
	var l := Kit.label(txt, 22, Kit.RED)
	list.add_child(l)

func _draw_hearts(c, hv: int) -> void:
	for i in 5:
		Art.heart(c, Vector2(14 + i * 30, 14), 11, Kit.RED if i < hv else Color(0.55, 0.5, 0.45))

func _card(title: String, desc: String, progress: String, ok: bool) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.sb(Kit.CREAM if ok else Kit.PAPER_D, Kit.RED if ok else Kit.INK, 2, 8, 10))
	var v := Kit.vbox(2)
	p.add_child(v)
	v.add_child(Kit.label(title, 19, Kit.INK))
	if desc != "":
		v.add_child(Kit.label(desc, 16, Color(Kit.INK, 0.8), true))
	if progress != "":
		v.add_child(Kit.label(progress, 16, Kit.RED if ok else Color(0.25, 0.35, 0.4)))
	list.add_child(p)

func refresh() -> void:
	clear(list)
	_section("Задания")
	var any := false
	for q in DB.QUEST_ORDER:
		if Game.quest_state(q) == "active":
			any = true
			var qd: Dictionary = DB.QUESTS[q]
			var ok := Game.objective_met(q)
			var prog := Game.quest_progress(q)
			if ok:
				prog += "  —  готово! Вернись к: " + DB.npc_name(qd["giver"])
			_card(str(qd["title"]) + "  (" + DB.npc_name(qd["giver"]) + ")", Game.fmt(str(qd["desc"])), prog, ok)
	var avail: Array = []
	for q in DB.QUEST_ORDER:
		if Game.quest_available(q):
			avail.append(DB.npc_name(DB.QUESTS[q]["giver"]))
	if not any:
		list.add_child(Kit.label("Активных заданий нет.", 17, Kit.INK))
	if not avail.is_empty():
		list.add_child(Kit.label("Кое-кто хочет с тобой поговорить (ищи «!» над головой): " + ", ".join(avail), 16, Color(Kit.INK, 0.75), true))
	_section("Просьбы соседей на сегодня")
	var reqs := 0
	for npc in Game.requests.keys():
		var r: Dictionary = Game.requests[npc]
		reqs += 1
		var have := Game.count(r["item"])
		var txt := "%s × %d   (есть: %d)" % [DB.item_name(r["item"]), int(r["qty"]), have]
		if bool(r["done"]):
			_card(DB.npc_name(npc), "", "Выполнено. Спасибо!", false)
		else:
			_card(DB.npc_name(npc), txt, "Можно отдать!" if have >= int(r["qty"]) else "", have >= int(r["qty"]))
	if reqs == 0:
		list.add_child(Kit.label("Сегодня никто ничего не просит.", 17, Kit.INK))
	_section("Друзья")
	for npc in ["fortunato", "pippo", "lulu", "bartolomeo", "velvet", "ogonyok", "shnyr"]:
		var row := Kit.hbox(10)
		var nl := Kit.label(DB.npc_name(npc) if Game.met.has(npc) else "???", 18, Kit.INK)
		nl.custom_minimum_size = Vector2(230, 0)
		row.add_child(nl)
		var hv := Game.hearts(npc)
		row.add_child(Kit.drawer(_draw_hearts.bind(hv), Vector2(160, 28)))
		list.add_child(row)
	_section("Достижения")
	var done := 0
	for q in DB.QUEST_ORDER:
		if Game.quest_state(q) == "done":
			done += 1
	list.add_child(Kit.label("Заданий выполнено: %d из %d\nВыступлений: %d · Лучший номер: %d очков\nНаходок собрано: %d · Заработано всего: %d\nСлава: %d · Дней в шапито: %d" % [
		done, DB.QUEST_ORDER.size(), int(Game.stats.get("shows", 0)), int(Game.best.get("show", 0)),
		int(Game.stats.get("found", 0)), int(Game.stats.get("earned", 0)), Game.fame, Game.day_count], 17, Kit.INK, true))
