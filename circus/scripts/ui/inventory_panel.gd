extends "res://scripts/ui/overlay.gd"
## Рюкзак: сетка предметов, описание, действия. Режим выбора — для подарков.

var header: Label
var grid: GridContainer
var info_name: Label
var info_desc: Label
var info_icon: Control
var actions: HBoxContainer
var selected := ""
var picking := false
var pick_cb: Callable = Callable()

func _ready() -> void:
	_init_overlay("Рюкзак", 780)
	header = Kit.label("", 18, Color(Kit.INK, 0.75))
	body.add_child(header)
	var s := scroll(270)
	body.add_child(s[0])
	grid = GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	(s[1] as VBoxContainer).add_child(grid)
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", Kit.sb(Kit.PAPER_D, Kit.INK, 2, 8, 10))
	body.add_child(info)
	var h := Kit.hbox(12)
	info.add_child(h)
	info_icon = Kit.drawer(_draw_selected, Vector2(84, 84), true)
	h.add_child(info_icon)
	var v := Kit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	info_name = Kit.label("", 22, Kit.RED)
	info_desc = Kit.label("", 17, Kit.INK, true)
	info_desc.custom_minimum_size = Vector2(520, 0)
	v.add_child(info_name)
	v.add_child(info_desc)
	actions = Kit.hbox(8)
	v.add_child(actions)

func _draw_selected(c) -> void:
	if selected != "":
		Art.icon(c, selected, c.size * 0.5, 1.8, c.t)

func open_normal() -> void:
	picking = false
	pick_cb = Callable()
	title_label.text = "Рюкзак"
	open()

func open_pick(title: String, cb: Callable) -> void:
	picking = true
	pick_cb = cb
	title_label.text = title
	selected = ""
	open()

func close() -> void:
	if not visible:
		return
	var was_picking := picking
	var cb := pick_cb
	picking = false
	pick_cb = Callable()
	super.close()
	if was_picking and cb.is_valid():
		cb.call("")

func refresh() -> void:
	clear(grid)
	header.text = "Карманы: %d / %d   ·   Монеты: %d   ·   Уют фургона: %d" % [Game.slots_used(), Game.pockets(), Game.coins, Game.cozy_score()]
	var ids: Array = Game.inventory.keys()
	ids.sort_custom(func(a, b): return (("1" if DB.is_furniture(a) else "0") + str(a)) < (("1" if DB.is_furniture(b) else "0") + str(b)))
	if not Game.inventory.has(selected):
		selected = "" if ids.is_empty() else str(ids[0])
	for id in ids:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(80, 80)
		if id == selected:
			b.add_theme_stylebox_override("normal", Kit.sb(Kit.CREAM, Kit.RED, 3, 8, 4))
		b.pressed.connect(_select.bind(str(id)))
		var ic := icon_box(str(id), 58)
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.add_child(ic)
		var cnt := Kit.hud_label(str(Game.count(id)), 16)
		cnt.position = Vector2(54, 52)
		b.add_child(cnt)
		grid.add_child(b)
	for i in maxi(0, 16 - ids.size()):
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(80, 80)
		empty.add_theme_stylebox_override("panel", Kit.sb(Color(0, 0, 0, 0.08), Color(Kit.INK, 0.3), 1, 8, 0))
		grid.add_child(empty)
	_update_info()

func _select(id: String) -> void:
	selected = id
	refresh()

func _update_info() -> void:
	clear(actions)
	info_icon.queue_redraw()
	if selected == "":
		info_name.text = "Пусто"
		info_desc.text = "Тут пока ничего нет. Ищи находки по лагерю и тряси деревья!" if not picking else "Нечего дарить."
		return
	var it := DB.item(selected)
	info_name.text = "%s × %d" % [DB.item_name(selected), Game.count(selected)]
	var extra := "Шнырь купит за %d." % DB.sell_price(selected)
	if DB.is_kit(selected):
		extra = "Для кого: %s." % (DB.npc_name(Game.invited) if Game.invited != "" else "пока не для кого")
	elif DB.is_decor(selected):
		extra += "  Ставится на улице, в лагере."
	if DB.is_furniture(selected):
		extra += "  Уют +%d." % int(it.get("cozy", 0))
	info_desc.text = str(it.get("desc", "")) + "\n" + extra
	if picking:
		if DB.is_kit(selected):
			actions.add_child(Kit.label("Колышки не дарят — ими размечают участок.", 16, Color(Kit.INK, 0.7)))
		else:
			actions.add_child(Kit.button("Подарить", _give))
		return
	if DB.is_kit(selected):
		if Game.invited != "" and not Game.homes.has(Game.invited):
			actions.add_child(Kit.button("Разметить участок", _place_outside))
		else:
			actions.add_child(Kit.button("Выбросить одну", _drop))
		return
	if DB.is_decor(selected):
		actions.add_child(Kit.button("Поставить в лагере", _place_outside))
	if DB.is_furniture(selected):
		if Game.main != null and Game.main.area == "interior":
			actions.add_child(Kit.button("Поставить в фургоне", _place))
		else:
			actions.add_child(Kit.label("Мебель можно поставить у себя в фургоне.", 16, Color(Kit.INK, 0.7)))
	actions.add_child(Kit.button("Выбросить одну", _drop))

func _give() -> void:
	var cb := pick_cb
	var id := selected
	picking = false
	pick_cb = Callable()
	super.close()
	if cb.is_valid():
		cb.call(id)

func _place() -> void:
	if Game.main.interior.place_item(selected):
		Game.say("Поставлено: " + DB.item_name(selected))
		close()
	else:
		Game.say("Нет свободного места рядом. Подойди к пустому углу.")

func _place_outside() -> void:
	var id := selected
	close()
	Game.ui.begin_place(id)

func _drop() -> void:
	Game.remove_item(selected)
	Game.say("Выброшено: " + DB.item_name(selected))
	refresh()
