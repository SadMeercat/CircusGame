extends "res://scripts/ui/overlay.gd"
## Меню паузы: настройки времени, экран, управление, новая игра.

var box: VBoxContainer
var confirm_new := false

func _ready() -> void:
	_init_overlay("Меню", 560)
	box = Kit.vbox(10)
	body.add_child(box)

func refresh() -> void:
	clear(box)
	box.add_child(Kit.button("Продолжить", close))
	var fast := str(Game.settings.get("time_mode", "real")) == "fast"
	box.add_child(Kit.label("Время в лагере идёт как настоящее: утро, вечер и ночь наступают вместе с твоими часами. Быстрый режим: игровые сутки длятся 24 минуты.", 16, Color(Kit.INK, 0.75), true))
	box.add_child(Kit.button("Время: " + ("быстрое (1 мин = 1 час)" if fast else "реальное"), _toggle_time))
	box.add_child(_volume_row("Музыка", "music_vol", 0.7))
	box.add_child(_volume_row("Звуки", "sfx_vol", 0.8))
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		box.add_child(Kit.button("Полноэкранный режим вкл/выкл", _toggle_fs))
	box.add_child(Kit.button("Управление", _help))
	box.add_child(Kit.button("Сохранить игру", _save))
	box.add_child(Kit.button("Начать заново" if not confirm_new else "Точно? Весь прогресс пропадёт! Нажми ещё раз", _new_game))
	if not OS.has_feature("web") and not OS.has_feature("ios"):
		box.add_child(Kit.button("Сохранить и выйти", _quit))

func close() -> void:
	confirm_new = false
	if visible:
		Game.save_game()
	super.close()

## Строка «Музыка ──●── 70%»
func _volume_row(title: String, key: String, def: float) -> HBoxContainer:
	var row := Kit.hbox(12)
	var l := Kit.label(title, 18, Kit.INK)
	l.custom_minimum_size = Vector2(90, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(Game.settings.get(key, def))
	s.custom_minimum_size = Vector2(300, 32)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.focus_mode = Control.FOCUS_NONE
	row.add_child(s)
	var pct := Kit.label("%d%%" % int(round(s.value * 100.0)), 18, Kit.INK)
	pct.custom_minimum_size = Vector2(56, 0)
	row.add_child(pct)
	s.value_changed.connect(_on_volume.bind(key, pct))
	return row

func _on_volume(v: float, key: String, pct: Label) -> void:
	Sound.set_volume(key, v)
	pct.text = "%d%%" % int(round(v * 100.0))
	if key == "sfx_vol":
		Sound.play("click")

func _save() -> void:
	Game.save_game()
	Game.say("Игра сохранена.")

func _toggle_time() -> void:
	var fast := str(Game.settings.get("time_mode", "real")) == "fast"
	Game.set_time_mode("real" if fast else "fast")
	Game.save_game()
	refresh()

func _toggle_fs() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _help() -> void:
	close()
	Game.ui.dialog.show_note("Управление",
		"Клавиатура: WASD или стрелки — ходить, E или Пробел — действие, I — рюкзак, Q — дневник, Esc — меню. Цифры 1–9 выбирают ответ в диалоге.\n" +
		"Мышь и тач: нажми на землю — клоун пойдёт туда, нажми на предмет или соседа рядом — действие. На телефоне слева появляется стик, справа — кнопка действия.\n" +
		"Геймпад: левый стик — ходить, A — действие.")

func _new_game() -> void:
	if not confirm_new:
		confirm_new = true
		refresh()
		return
	Game.new_game()

func _quit() -> void:
	Game.save_game()
	get_tree().quit()
