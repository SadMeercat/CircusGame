extends CanvasLayer
## Весь интерфейс: HUD, окна, диалоги, уведомления, мини-игры, вступление.

const Kit = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/art/art.gd")
const Talk = preload("res://scripts/systems/talk.gd")
const DialogScript = preload("res://scripts/ui/dialog_box.gd")
const InventoryScript = preload("res://scripts/ui/inventory_panel.gd")
const ShopScript = preload("res://scripts/ui/shop_panel.gd")
const QuestScript = preload("res://scripts/ui/quest_panel.gd")
const MenuScript = preload("res://scripts/ui/menu_panel.gd")
const ShowScript = preload("res://scripts/ui/show_panel.gd")
const TouchScript = preload("res://scripts/ui/touch_controls.gd")
const JugglingScript = preload("res://scripts/minigames/juggling.gd")
const TightropeScript = preload("res://scripts/minigames/tightrope.gd")

var root: Control
var hud: Control
var name_label: Label
var money_label: Label
var debt_label: Label
var fame_label: Label
var clock_label: Label
var part_label: Label
var cozy_label: Label
var prompt_panel: PanelContainer
var prompt_label: Label
var touch: Control
var dialog: PanelContainer
var inventory: Control
var shop: Control
var quests: Control
var menu: Control
var show_panel: Control
var panels: Array = []
var minigame: Control = null
var toast_box: VBoxContainer
var fade: ColorRect
var name_panel: Control = null
var touch_mode := false
var _mg_kind := ""
var _mg_show := false
var _clock_t := 0.0
var place_bar: PanelContainer
var place_label: Label
var _news_t := 0.0

func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Kit.make_theme()
	add_child(root)
	_build_hud()
	touch = TouchScript.new()
	root.add_child(touch)
	touch.action_pressed.connect(_on_touch_action)
	touch_mode = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	touch.visible = touch_mode
	dialog = DialogScript.new()
	root.add_child(dialog)
	inventory = InventoryScript.new()
	shop = ShopScript.new()
	quests = QuestScript.new()
	menu = MenuScript.new()
	show_panel = ShowScript.new()
	panels = [inventory, shop, quests, menu, show_panel]
	for p in panels:
		root.add_child(p)
		p.closed.connect(_refresh_hud)
	toast_box = Kit.vbox(6)
	toast_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_box.offset_top = 120
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	Game.toast.connect(_toast)
	Game.changed.connect(_refresh_hud)
	_refresh_hud()

# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", Kit.sb(Color(Kit.PAPER, 0.88), Kit.INK, 3, 10, 10))
	left.position = Vector2(12, 12)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(left)
	var lv := Kit.vbox(2)
	left.add_child(lv)
	name_label = Kit.label("", 22, Kit.RED)
	money_label = Kit.label("", 19)
	debt_label = Kit.label("", 17, Color(Kit.INK, 0.8))
	fame_label = Kit.label("", 17, Color(Kit.INK, 0.8))
	for l in [name_label, money_label, debt_label, fame_label]:
		lv.add_child(l)
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", Kit.sb(Color(Kit.PAPER, 0.88), Kit.INK, 3, 10, 10))
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.offset_right = -12
	right.offset_top = 12
	hud.add_child(right)
	var rv := Kit.vbox(4)
	right.add_child(rv)
	clock_label = Kit.label("", 30, Kit.INK)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	part_label = Kit.label("", 16, Color(Kit.INK, 0.75))
	part_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cozy_label = Kit.label("", 16, Kit.RED)
	cozy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rv.add_child(clock_label)
	rv.add_child(part_label)
	rv.add_child(cozy_label)
	var row := Kit.hbox(6)
	row.add_child(Kit.button("Рюкзак", func(): _toggle(inventory), 18))
	row.add_child(Kit.button("Дневник", func(): _toggle(quests), 18))
	row.add_child(Kit.button("Меню", func(): _toggle(menu), 18))
	rv.add_child(row)
	prompt_panel = PanelContainer.new()
	prompt_panel.add_theme_stylebox_override("panel", Kit.sb(Color(0.12, 0.09, 0.07, 0.85), Kit.CREAM, 2, 10, 10))
	prompt_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompt_panel.offset_bottom = -24
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_label = Kit.label("", 20, Kit.CREAM)
	prompt_panel.add_child(prompt_label)
	prompt_panel.visible = false
	hud.add_child(prompt_panel)
	# панель режима расстановки
	place_bar = PanelContainer.new()
	place_bar.add_theme_stylebox_override("panel", Kit.sb(Color(Kit.PAPER, 0.94), Kit.INK, 3, 10, 10))
	place_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	place_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	place_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	place_bar.offset_bottom = -20
	var pv := Kit.vbox(6)
	place_bar.add_child(pv)
	place_label = Kit.label("", 19, Kit.INK)
	place_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(place_label)
	var ph := Kit.hbox(10)
	ph.alignment = BoxContainer.ALIGNMENT_CENTER
	ph.add_child(Kit.button("Поставить здесь", func(): Game.main.world.confirm_place(), 18))
	ph.add_child(Kit.button("Отмена", func(): end_place(), 18))
	pv.add_child(ph)
	place_bar.visible = false
	hud.add_child(place_bar)

func _refresh_hud() -> void:
	if name_label == null:
		return
	name_label.text = Game.player_name
	money_label.text = "Монеты: %d" % Game.coins
	debt_label.text = ("Долг за фургон: %d" % Game.debt) if Game.debt > 0 else "Фургон выплачен"
	fame_label.text = "Слава: %d   ·   Карманы %d/%d" % [Game.fame, Game.slots_used(), Game.pockets()]
	_refresh_clock()

func _refresh_clock() -> void:
	clock_label.text = Game.time_text()
	part_label.text = "День %d · %s" % [Game.day_count, Game.part_of_day()]
	var inside: bool = Game.main != null and Game.main.area == "interior"
	cozy_label.visible = inside
	cozy_label.text = "Уют фургона: %d" % Game.cozy_score()

func _process(delta: float) -> void:
	_clock_t += delta
	if _clock_t > 0.5:
		_clock_t = 0.0
		_refresh_clock()
	hud.visible = minigame == null
	# новости о приехавших жителях
	_news_t += delta
	if _news_t > 1.0:
		_news_t = 0.0
		if not Game.news.is_empty() and not is_blocking() and Game.intro_done and Game.main != null and not is_placing():
			var txt := "\n".join(Game.news)
			Game.news = []
			dialog.show_note("Новости шапито", txt + "\n\nЗагляни познакомиться!")
			Sound.play("arrive")

# ---------------------------------------------------------------- расстановка

func is_placing() -> bool:
	return Game.main != null and Game.main.world.placing != ""

func begin_place(id: String) -> void:
	if Game.main.area != "world":
		Game.say("Это ставится в лагере, а не в фургоне. Выйди на улицу.")
		return
	for p in panels:
		if p.visible:
			p.close()
	Game.main.world.begin_place(id)
	update_place_bar()

func update_place_bar() -> void:
	var id: String = Game.main.world.placing
	place_bar.visible = id != ""
	if id == "plot_kit":
		place_label.text = "Участок для: %s. Встань у свободного места — участок появится перед тобой." % DB.npc_name(Game.invited)
	elif id != "":
		place_label.text = "Ставим: %s (осталось %d). Зелёный — можно, красный — мешает." % [DB.item_name(id), Game.count(id)]

func end_place() -> void:
	if Game.main != null:
		Game.main.world.end_place()
	place_bar.visible = false

func set_prompt(text: String) -> void:
	if prompt_panel == null:
		return
	prompt_panel.visible = text != "" and not is_blocking()
	var key := "" if touch.visible else "[E]  "
	prompt_label.text = key + text

func joystick_vector() -> Vector2:
	if is_blocking():
		return Vector2.ZERO
	return touch.vector()

func is_blocking() -> bool:
	if dialog.visible or minigame != null or name_panel != null:
		return true
	for p in panels:
		if p.visible:
			return true
	return false

func _toggle(p: Control) -> void:
	if minigame != null or name_panel != null or dialog.visible:
		return
	if p.visible:
		p.close()
		return
	if is_placing():
		end_place()
	for o in panels:
		if o.visible:
			o.close()
	if p == inventory:
		inventory.open_normal()
	else:
		p.open()

# ---------------------------------------------------------------- ввод

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and not touch_mode:
		touch_mode = true
		touch.visible = minigame == null

func _unhandled_input(e: InputEvent) -> void:
	if minigame != null or name_panel != null:
		return
	if dialog.visible:
		if dialog.handle_input(e):
			get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("menu") and is_placing():
		end_place()
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("menu"):
		var closed_any := false
		for p in panels:
			if p.visible:
				p.close()
				closed_any = true
		if not closed_any:
			menu.open()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("inventory"):
		_toggle(inventory)
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("quests"):
		_toggle(quests)
		get_viewport().set_input_as_handled()

func _on_touch_action() -> void:
	if minigame != null or name_panel != null:
		return
	if dialog.visible:
		var ev := InputEventAction.new()
		ev.action = "interact"
		ev.pressed = true
		dialog.handle_input(ev)
		return
	if not is_blocking() and Game.player != null:
		Game.player.try_interact()

# ---------------------------------------------------------------- окна и сообщения

func open_shop() -> void:
	shop.tab = "buy"
	shop.open()

func open_show_menu() -> void:
	show_panel.open()

func open_inventory_pick(title: String, cb: Callable) -> void:
	inventory.open_pick(title, cb)

func flavor(text: String) -> void:
	dialog.show_note(Game.player_name, Game.fmt(text))

func show_board() -> void:
	var lines: Array = []
	lines.append("«СУМЕРЕЧНОЕ ШАПИТО» — день %d." % Game.day_count)
	lines.append("Представления каждый вечер с 18:00 до полуночи. Вход для артистов — через главный шатёр.")
	var asks: Array = []
	for npc in Game.requests.keys():
		var r: Dictionary = Game.requests[npc]
		if not bool(r["done"]) and Game.is_resident(npc):
			asks.append("%s ищет: %s × %d" % [DB.npc_name(npc), DB.item_name(r["item"]).to_lower(), int(r["qty"])])
	if asks.is_empty():
		lines.append("Сегодня никто ничего не ищет.")
	else:
		lines.append("Объявления: " + "; ".join(asks) + ".")
	var n := Game.resident_neighbors().size()
	if n < DB.ARRIVAL_ORDER.size():
		lines.append("Объявление директора: «Шапито ищет артистов! Жильё — на лучших участках лагеря». В труппе пока %d из %d." % [n, DB.ARRIVAL_ORDER.size()])
	if Game.is_resident("bartolomeo"):
		if Game.is_night():
			lines.append("Приписка корявым почерком: «Ночью у фонарей летает лунная моль. Не ловить у моего фургона! — Б.»")
		else:
			lines.append("Приписка: «Кто трясёт мои деревья — верните подкову! — Б.»")
	dialog.show_note("Доска объявлений", "\n".join(lines))

func _toast(text: String) -> void:
	if toast_box == null:
		return
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.sb(Color(0.12, 0.09, 0.07, 0.88), Kit.CREAM, 2, 10, 8))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Kit.label(text, 18, Kit.CREAM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	toast_box.add_child(p)
	while toast_box.get_child_count() > 4:
		var old := toast_box.get_child(0)
		toast_box.remove_child(old)
		old.queue_free()
	var tw := p.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)
	_refresh_hud()

func fade_out_in(mid: Callable) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.25)
	tw.tween_callback(mid)
	tw.tween_property(fade, "color:a", 0.0, 0.35)

func fade_flash(text: String) -> void:
	fade_out_in(func(): Game.say(text))

# ---------------------------------------------------------------- мини-игры

func start_minigame(kind: String, is_show: bool) -> void:
	if minigame != null:
		return
	_mg_kind = kind
	_mg_show = is_show
	var mg: Control = JugglingScript.new() if kind == "juggling" else TightropeScript.new()
	minigame = mg
	fade_out_in(_mount_minigame.bind(mg))

func _mount_minigame(mg: Control) -> void:
	root.add_child(mg)
	root.move_child(mg, toast_box.get_index())
	touch.visible = false
	prompt_panel.visible = false
	mg.finished.connect(_on_minigame_finished)

func _on_minigame_finished(score: int) -> void:
	var mg := minigame
	fade_out_in(func(): _after_minigame(mg, score))

func _after_minigame(mg: Control, score: int) -> void:
	if is_instance_valid(mg):
		mg.queue_free()
	minigame = null
	touch.visible = touch_mode
	if _mg_show:
		var res := Game.record_show(_mg_kind, score)
		var reaction := "Публика вежливо похлопала."
		if score >= 800:
			reaction = "Зал стоит на ушах! Это было ЛЕГЕНДАРНО!"
		elif score >= 450:
			reaction = "Овации! Публика кричит «бис»!"
		elif score >= 150:
			reaction = "Браво! Публике понравилось!"
		var txt := "%s\n\nОчки: %d. Сборы: %d монет. Слава +%d." % [reaction, score, int(res["money"]), int(res["fame"])]
		if int(res["roses"]) > 0:
			txt += " На манеж бросили розы: %d!" % int(res["roses"])
		dialog.show_line("fortunato", txt)
	else:
		var rec := Game.record_practice(_mg_kind, score)
		var txt2 := "Репетиция окончена: %d очков." % score
		if rec:
			txt2 += " Это твой новый личный рекорд!"
		if Game.is_show_time() and not Game.show_done_today:
			txt2 += " А сейчас как раз идут представления — заходи в шатёр и выступи по-настоящему!"
		dialog.show_note("Репетиция", txt2)
	_refresh_hud()

# ---------------------------------------------------------------- вступление

func start_intro() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.02, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	root.move_child(dim, toast_box.get_index())
	name_panel = dim
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(560, 0)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	dim.add_child(p)
	var v := Kit.vbox(12)
	p.add_child(v)
	v.add_child(Kit.label("Сумеречное шапито", 34, Kit.RED))
	v.add_child(Kit.label("Ты — новенький клоун бродячего цирка. Впереди скрипучий фургон, странные соседи и первый выход на манеж.", 18, Kit.INK, true))
	v.add_child(Kit.label("Как зовут нового клоуна?", 20, Kit.INK))
	var le := LineEdit.new()
	le.text = Game.player_name
	le.max_length = 16
	le.add_theme_font_size_override("font_size", 24)
	v.add_child(le)
	var go := Kit.button("Начать!", func(): _finish_intro(le.text), 24)
	v.add_child(go)
	le.text_submitted.connect(func(t: String): _finish_intro(t))

func _finish_intro(txt: String) -> void:
	if name_panel == null:
		return
	var nm := txt.strip_edges()
	if nm == "":
		nm = "Клёпа"
	Game.player_name = nm
	name_panel.queue_free()
	name_panel = null
	_refresh_hud()
	Talk.intro()
