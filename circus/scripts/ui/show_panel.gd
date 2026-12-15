extends "res://scripts/ui/overlay.gd"
## Манеж: выбор номера для вечернего представления или репетиции.

var box: VBoxContainer

func _ready() -> void:
	_init_overlay("Манеж", 600)
	box = Kit.vbox(10)
	body.add_child(box)

func refresh() -> void:
	clear(box)
	var acts: Array = []
	if Game.unlocked.has("juggling"):
		acts.append(["juggling", "Жонглирование"])
	if Game.unlocked.has("tightrope"):
		acts.append(["tightrope", "Канат"])
	if acts.is_empty():
		box.add_child(Kit.label("Пустой манеж пахнет опилками. Выступать пока не с чем: попроси деда Пиппо научить жонглированию или Лулу — ходить по канату.", 18, Kit.INK, true))
		box.add_child(Kit.button("Выйти", close))
		return
	if Game.is_show_time() and not Game.show_done_today:
		box.add_child(Kit.label("Публика уже рассаживается! Выбери номер для сегодняшнего представления. Выступить можно раз за вечер.", 18, Kit.INK, true))
		for a in acts:
			var rec := int(Game.best.get(a[0], 0))
			box.add_child(Kit.button("Выступить: %s   (рекорд %d)" % [a[1], rec], _start.bind(str(a[0]), true), 22))
	elif Game.show_done_today:
		box.add_child(Kit.label("Сегодняшнее выступление уже позади. Публика разошлась, но репетировать можно сколько угодно.", 18, Kit.INK, true))
	else:
		box.add_child(Kit.label("Представления — с 18:00 до полуночи. Сейчас %s, шатёр пуст. Самое время порепетировать!" % Game.time_text(), 18, Kit.INK, true))
	for a in acts:
		box.add_child(Kit.button("Репетиция: %s" % a[1], _start.bind(str(a[0]), false)))
	box.add_child(Kit.button("Выйти", close))

func _start(kind: String, is_show: bool) -> void:
	close()
	Game.ui.start_minigame(kind, is_show)
