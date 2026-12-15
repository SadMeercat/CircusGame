extends RefCounted
## Тема «пергамент и чернила» и мелкие фабрики виджетов.

const INK := Color(0.12, 0.09, 0.07)
const PAPER := Color(0.90, 0.84, 0.71)
const PAPER_D := Color(0.80, 0.72, 0.57)
const BTN := Color(0.70, 0.56, 0.38)
const CREAM := Color(0.95, 0.90, 0.78)
const RED := Color(0.62, 0.20, 0.16)

const DrawControl = preload("res://scripts/ui/draw_control.gd")

static func sb(bg: Color, border: Color = INK, bw: int = 3, radius: int = 10, margin: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.anti_aliasing = true
	return s

static func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 20
	var panel := sb(PAPER)
	panel.shadow_color = Color(0, 0, 0, 0.35)
	panel.shadow_size = 8
	panel.shadow_offset = Vector2(0, 4)
	th.set_stylebox("panel", "PanelContainer", panel)
	th.set_stylebox("panel", "Panel", panel)
	var bn := sb(BTN, INK, 2, 8, 8)
	bn.content_margin_left = 14
	bn.content_margin_right = 14
	var bh: StyleBoxFlat = bn.duplicate()
	bh.bg_color = BTN.lightened(0.15)
	var bp: StyleBoxFlat = bn.duplicate()
	bp.bg_color = BTN.darkened(0.2)
	var bd: StyleBoxFlat = bn.duplicate()
	bd.bg_color = Color(0.6, 0.56, 0.5)
	bd.border_color = Color(INK, 0.5)
	th.set_stylebox("normal", "Button", bn)
	th.set_stylebox("hover", "Button", bh)
	th.set_stylebox("pressed", "Button", bp)
	th.set_stylebox("disabled", "Button", bd)
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		th.set_color(c, "Button", INK)
	th.set_color("font_disabled_color", "Button", Color(INK, 0.5))
	th.set_color("font_color", "Label", INK)
	th.set_stylebox("normal", "LineEdit", sb(CREAM, INK, 2, 6, 8))
	th.set_stylebox("focus", "LineEdit", sb(CREAM, RED, 2, 6, 8))
	th.set_color("font_color", "LineEdit", INK)
	th.set_color("caret_color", "LineEdit", INK)
	var bg := sb(Color(0.3, 0.25, 0.2), INK, 2, 6, 0)
	var fill := sb(RED, INK, 2, 6, 0)
	th.set_stylebox("background", "ProgressBar", bg)
	th.set_stylebox("fill", "ProgressBar", fill)
	th.set_color("font_color", "ProgressBar", CREAM)
	var grab := sb(PAPER_D, INK, 1, 4, 0)
	th.set_stylebox("grabber", "VScrollBar", grab)
	th.set_stylebox("grabber_highlight", "VScrollBar", grab)
	th.set_stylebox("grabber_pressed", "VScrollBar", grab)
	th.set_stylebox("scroll", "VScrollBar", sb(Color(0, 0, 0, 0.1), Color(0, 0, 0, 0), 0, 4, 0))
	return th

static func label(txt: String, size: int = 20, col: Color = INK, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func hud_label(txt: String, size: int = 20) -> Label:
	var l := label(txt, size, CREAM)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 6)
	return l

static func button(txt: String, cb: Callable, size: int = 20) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(func(): Sound.play("click", randf_range(0.95, 1.05), -4.0))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

static func vbox(sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func drawer(fn: Callable, min_size: Vector2, animate: bool = false) -> Control:
	var d := DrawControl.new()
	d.draw_fn = fn
	d.animate = animate
	d.custom_minimum_size = min_size
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return d

## Центрированное окно с заголовком и крестиком. Возвращает [panel, body(VBox)].
static func window(title: String, width: float, on_close: Callable) -> Array:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(width, 0)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := vbox(10)
	p.add_child(v)
	var head := hbox(8)
	var t := label(title, 26, RED)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var x := button("✕", on_close, 20)
	x.custom_minimum_size = Vector2(44, 40)
	head.add_child(x)
	v.add_child(head)
	return [p, v]

static func center(p: Control) -> void:
	# держим окно по центру при любом размере
	p.reset_size()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
