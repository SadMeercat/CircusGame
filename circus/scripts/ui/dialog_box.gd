extends PanelContainer
## Окно диалога: портрет, имя, текст с «печатной машинкой», варианты ответа.

const Kit = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/art/art.gd")

var portrait: Control
var name_label: Label
var role_label: Label
var text_label: Label
var options_box: HFlowContainer
var speaker := ""
var speaker_item := ""
var _typing := false
var _tween: Tween = null
var _opts: Array = []
var _voice_t := 0.0

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	custom_minimum_size = Vector2(940, 0)
	offset_bottom = -16
	var h := Kit.hbox(16)
	add_child(h)
	portrait = Kit.drawer(_draw_portrait, Vector2(150, 150), true)
	portrait.clip_contents = true
	h.add_child(portrait)
	var v := Kit.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var head := Kit.hbox(12)
	name_label = Kit.label("", 24, Kit.RED)
	role_label = Kit.label("", 16, Color(Kit.INK, 0.6))
	role_label.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(name_label)
	head.add_child(role_label)
	v.add_child(head)
	text_label = Kit.label("", 20, Kit.INK, true)
	text_label.custom_minimum_size = Vector2(700, 70)
	v.add_child(text_label)
	options_box = HFlowContainer.new()
	options_box.add_theme_constant_override("h_separation", 8)
	options_box.add_theme_constant_override("v_separation", 8)
	v.add_child(options_box)
	gui_input.connect(_on_gui_input)

func _draw_portrait(c) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	c.draw_rect(r, Color(0.25, 0.18, 0.15))
	c.draw_circle(c.size * 0.5 + Vector2(0, 10), 60, Color(0.35, 0.26, 0.2))
	if speaker_item != "":
		Art.icon(c, speaker_item, c.size * 0.5, 2.4, c.t)
	elif speaker != "":
		var kind := "clown"
		if DB.NPCS.has(speaker):
			kind = str(DB.NPCS[speaker]["kind"])
		var sc := 1.55 if kind != "bear" else 1.3
		Art.character(c, kind, Vector2(c.size.x * 0.5 - 6, 82.0 + 100.0 * sc), sc, c.t, 1.0, false, false, {"gold_nose": Game.unlocked.has("gold_nose")})
	c.draw_rect(r, Kit.INK, false, 3.0)

func _process(delta: float) -> void:
	if not visible or not _typing:
		return
	_voice_t -= delta
	if _voice_t <= 0.0:
		_voice_t = 0.075
		var who := speaker if speaker != "" else "player"
		Sound.voice(who)

func _set_text(text: String) -> void:
	_voice_t = 0.0
	text_label.text = text
	text_label.visible_ratio = 0.0
	_typing = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(text_label, "visible_ratio", 1.0, clampf(text.length() * 0.018, 0.2, 2.5))
	_tween.tween_callback(func(): _typing = false)

func show_line(npc_id: String, text: String, options: Array = []) -> void:
	speaker = npc_id
	speaker_item = ""
	if DB.NPCS.has(npc_id):
		name_label.text = str(DB.NPCS[npc_id]["name"])
		var hearts := ""
		if bool(DB.NPCS[npc_id].get("neighbor", false)) or npc_id == "fortunato" or npc_id == "shnyr":
			hearts = "  ·  дружба %d/5" % Game.hearts(npc_id)
		role_label.text = str(DB.NPCS[npc_id]["role"]) + hearts
	else:
		name_label.text = Game.player_name
		role_label.text = ""
	_show(text, options)

func show_item(item_id: String, text: String, options: Array = []) -> void:
	speaker = ""
	speaker_item = item_id
	name_label.text = DB.item_name(item_id) if item_id != "" else ""
	role_label.text = ""
	_show(text, options)

func show_note(title: String, text: String, options: Array = []) -> void:
	speaker = "player"
	speaker_item = ""
	name_label.text = title
	role_label.text = ""
	_show(text, options)

func _show(text: String, options: Array) -> void:
	if options.is_empty():
		options = [["Дальше", close]]
	_opts = options
	for c in options_box.get_children():
		c.queue_free()
	var i := 1
	for o in options:
		var prefix := "%d. " % i if options.size() > 1 else ""
		var b := Kit.button(prefix + str(o[0]), _choose.bind(i - 1), 19)
		options_box.add_child(b)
		i += 1
	visible = true
	_set_text(text)
	portrait.queue_redraw()

func _choose(i: int) -> void:
	if _typing:
		_finish_typing()
		return
	if i >= 0 and i < _opts.size():
		var cb: Callable = _opts[i][1]
		if cb.is_valid():
			cb.call()

func _finish_typing() -> void:
	if _tween:
		_tween.kill()
	text_label.visible_ratio = 1.0
	_typing = false

func close() -> void:
	visible = false
	_opts = []

func _on_gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _typing:
		_finish_typing()

## Клавиатура: цифры выбирают вариант, E/Пробел — дальше.
func handle_input(e: InputEvent) -> bool:
	if not visible:
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.physical_keycode
		if k >= KEY_1 and k <= KEY_9:
			_choose(k - KEY_1)
			return true
	if e.is_action_pressed("interact") or e.is_action_pressed("ui_accept"):
		if _typing:
			_finish_typing()
		elif _opts.size() == 1:
			_choose(0)
		return true
	return false
