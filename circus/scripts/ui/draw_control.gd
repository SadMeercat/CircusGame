extends Control
## Control, который рисует себя переданной функцией: иконки, портреты, сердечки.

var draw_fn: Callable = Callable()
var animate := false
var t := 0.0

func _process(delta: float) -> void:
	if animate and is_visible_in_tree():
		t += delta
		queue_redraw()

func _draw() -> void:
	if draw_fn.is_valid():
		draw_fn.call(self)
