extends Control
## Основа модальных окон: затемнение фона и центрированная панель.

const Kit = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/art/art.gd")

signal closed

var win: PanelContainer
var body: VBoxContainer
var title_label: Label

func _init_overlay(title: String, width: float) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.02, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var r := Kit.window(title, width, close)
	win = r[0]
	body = r[1]
	title_label = (body.get_child(0) as HBoxContainer).get_child(0) as Label
	add_child(win)
	visible = false

func open() -> void:
	Sound.play("open")
	visible = true
	refresh()

func close() -> void:
	if not visible:
		return
	Sound.play("close")
	visible = false
	closed.emit()

func refresh() -> void:
	pass

func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

func scroll(min_h: float) -> Array:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, min_h)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := Kit.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	return [sc, list]

func icon_box(id: String, s: float = 56.0) -> Control:
	return Kit.drawer(func(c): Art.icon(c, id, c.size * 0.5, s / 40.0, c.t), Vector2(s, s), true)
