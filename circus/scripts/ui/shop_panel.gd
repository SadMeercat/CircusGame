extends "res://scripts/ui/overlay.gd"
## Лавка Шныря: покупка мебели и продажа находок.

var tab := "buy"
var coins_label: Label
var tab_buy: Button
var tab_sell: Button
var list: VBoxContainer
var footer: HBoxContainer

func _ready() -> void:
	_init_overlay("Лавка Шныря", 760)
	var top := Kit.hbox(8)
	tab_buy = Kit.button("Купить", func(): _set_tab("buy"))
	tab_sell = Kit.button("Продать", func(): _set_tab("sell"))
	top.add_child(tab_buy)
	top.add_child(tab_sell)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	coins_label = Kit.label("", 20, Kit.INK)
	top.add_child(coins_label)
	body.add_child(top)
	var s := scroll(400)
	body.add_child(s[0])
	list = s[1]
	footer = Kit.hbox(8)
	body.add_child(footer)

func _set_tab(t: String) -> void:
	tab = t
	refresh()

func refresh() -> void:
	clear(list)
	clear(footer)
	coins_label.text = "Монеты: %d" % Game.coins
	tab_buy.disabled = tab == "buy"
	tab_sell.disabled = tab == "sell"
	if tab == "buy":
		_fill_buy()
	else:
		_fill_sell()

func _row(id: String) -> HBoxContainer:
	var row := Kit.hbox(12)
	row.add_child(icon_box(id, 60))
	var v := Kit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	return row

func _fill_buy() -> void:
	var tier_names := ["Шнырь пока показывает только простой товар. Чем больше о тебе говорят (слава), тем лучше вещи.",
		"О тебе уже говорят! Шнырь достал товар получше.", "Звезде — лучший товар! Хе-хе."]
	list.add_child(Kit.label(tier_names[Game.fame_tier()], 16, Color(Kit.INK, 0.7), true))
	for id in Game.shop_stock:
		var it := DB.item(id)
		var row := _row(id)
		var v: VBoxContainer = row.get_child(1)
		v.add_child(Kit.label(DB.item_name(id), 20, Kit.RED))
		var note := "Для лагеря" if DB.is_decor(id) else "Уют +%d" % int(it.get("cozy", 0))
		v.add_child(Kit.label("%s  %s" % [str(it.get("desc", "")), note], 15, Kit.INK, true))
		var price := int(it.get("price", 0))
		var b := Kit.button("Купить · %d" % price, _buy.bind(str(id)))
		b.disabled = Game.coins < price
		row.add_child(b)
		list.add_child(row)
	footer.add_child(Kit.label("Товар обновляется каждый день.", 16, Color(Kit.INK, 0.7)))

func _fill_sell() -> void:
	var ids: Array = Game.inventory.keys()
	ids.sort()
	var total := 0
	var kept := false
	var req := Game.required_items()
	ids = ids.filter(func(i): return not DB.is_kit(i))
	for id in ids:
		if _is_find(id):
			total += DB.sell_price(id) * _sellable(id)
			if _sellable(id) < Game.count(id):
				kept = true
	if ids.is_empty():
		list.add_child(Kit.label("Карманы пусты. Хе-хе, приходи, когда что-нибудь найдёшь.", 18, Kit.INK, true))
	for id in ids:
		var row := _row(id)
		var v: VBoxContainer = row.get_child(1)
		v.add_child(Kit.label("%s × %d" % [DB.item_name(id), Game.count(id)], 20, Kit.RED))
		var info := "по %d монет" % DB.sell_price(id)
		if req.has(id):
			info += "   ·   нужно для «%s»: %d" % [Game.quest_needing(id), int(req[id])]
		v.add_child(Kit.label(info, 15, Kit.INK if not req.has(id) else Kit.RED))
		row.add_child(Kit.button("Продать 1", _sell.bind(str(id), 1)))
		if Game.count(id) > 1:
			row.add_child(Kit.button("Все", _sell.bind(str(id), Game.count(id))))
		list.add_child(row)
	var txt := "Продать все находки · %d" % total
	if kept:
		txt = "Продать все находки, кроме нужного для заданий · %d" % total
	var all := Kit.button(txt, _sell_all)
	all.disabled = total <= 0
	footer.add_child(all)

## Сколько можно продать, не трогая нужное для активных заданий
func _sellable(id: String) -> int:
	var req := int(Game.required_items().get(id, 0))
	return maxi(0, Game.count(id) - req)
func _buy(id: String) -> void:
	var err := Game.buy(id)
	if err != "":
		Game.say(err)
		Sound.play("error")
	else:
		Sound.play("coins")
		if DB.is_decor(id):
			Game.say("Куплено: %s. Поставь в лагере через рюкзак!" % DB.item_name(id))
		else:
			Game.say("Куплено: %s. Поставь у себя в фургоне!" % DB.item_name(id))
		Game.save_game()
	refresh()

func _sell(id: String, n: int) -> void:
	var farm_before := float(Game.farm.get(id, 0.0))
	var quest := Game.quest_needing(id)
	var got := Game.sell(id, n)
	if got > 0:
		Sound.play("coins")
		if float(Game.farm.get(id, 0.0)) > farm_before:
			Game.say("+%d монет. Шнырь хихикает: «Это ж для задания «%s»! Хе-хе… Удача не любит, когда нужное продают»." % [got, quest])
		else:
			Game.say("+%d монет" % got)
	refresh()

func _sell_all() -> void:
	var total := 0
	for id in Game.inventory.keys().duplicate():
		if _is_find(id) and _sellable(id) > 0:
			total += Game.sell(id, _sellable(id))
	Game.say("Шнырь сгрёб всё и отсчитал %d монет. Хе-хе." % total)
	if total > 0:
		Sound.play("coins")
	Game.save_game()
	refresh()

func _is_find(id: String) -> bool:
	return not (DB.is_furniture(id) or DB.is_decor(id) or DB.is_kit(id))