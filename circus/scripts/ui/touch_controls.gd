extends Control
## Экранный стик и кнопка действия для телефонов и планшетов. Мультитач.

const Art = preload("res://scripts/art/art.gd")

signal action_pressed

const STICK_R := 80.0

var stick_center := Vector2.ZERO
var stick_touch := -1
var stick_vec := Vector2.ZERO
var stick_knob := Vector2.ZERO
var btn_touch := -1
var stick_area: Control
var btn_area: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick_area = _area(Control.PRESET_BOTTOM_LEFT, Vector2(260, 260))
	btn_area = _area(Control.PRESET_BOTTOM_RIGHT, Vector2(200, 200))

func _area(preset: int, sz: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = sz
	c.size = sz
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 10)
	# STOP — чтобы эмулированный мышиный клик не уводил клоуна по тапу
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.draw.connect(func(): pass)
	add_child(c)
	return c

func vector() -> Vector2:
	return stick_vec if visible else Vector2.ZERO

func _base_center() -> Vector2:
	return stick_area.get_global_rect().get_center()

func _btn_center() -> Vector2:
	return btn_area.get_global_rect().get_center()

func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if stick_touch < 0 and stick_area.get_global_rect().has_point(e.position):
				stick_touch = e.index
				stick_center = _base_center()
				_move_stick(e.position)
			elif btn_touch < 0 and btn_area.get_global_rect().has_point(e.position):
				btn_touch = e.index
				action_pressed.emit()
				queue_redraw()
		else:
			if e.index == stick_touch:
				stick_touch = -1
				stick_vec = Vector2.ZERO
				stick_knob = Vector2.ZERO
				queue_redraw()
			if e.index == btn_touch:
				btn_touch = -1
				queue_redraw()
	elif e is InputEventScreenDrag and e.index == stick_touch:
		_move_stick(e.position)

func _move_stick(p: Vector2) -> void:
	var d := p - stick_center
	stick_knob = d.limit_length(STICK_R)
	stick_vec = stick_knob / STICK_R
	if stick_vec.length() < 0.2:
		stick_vec = Vector2.ZERO
	queue_redraw()

func _draw() -> void:
	var c := _base_center() - get_global_rect().position
	draw_circle(c, STICK_R + 10, Color(0, 0, 0, 0.25))
	draw_arc(c, STICK_R + 10, 0, TAU, 40, Color(0.95, 0.9, 0.78, 0.6), 3.0, true)
	Art.blob(self, c + stick_knob, 34, 34, Color(0.95, 0.9, 0.78, 0.75), 1.0, 3.0)
	var b := _btn_center() - get_global_rect().position
	var col := Color(0.75, 0.25, 0.2, 0.9) if btn_touch >= 0 else Color(0.62, 0.2, 0.16, 0.75)
	Art.blob(self, b, 60, 60, col, 2.0, 3.0)
	Art.text_c(self, b, "Действие", 20, Color(0.95, 0.9, 0.78), 4)
