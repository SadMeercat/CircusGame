extends Node2D
## Невидимая точка взаимодействия (вход в шатёр, дверь фургона и т.п.).

var interact_label := ""
var interact_radius := 90.0
var on_interact: Callable = Callable()
var label_func: Callable = Callable()

func setup(pos: Vector2, label: String, action: Callable, radius: float = 90.0) -> void:
	position = pos
	interact_label = label
	on_interact = action
	interact_radius = radius
	add_to_group("interactable")

func get_interact_text() -> String:
	if label_func.is_valid():
		return str(label_func.call())
	return interact_label

func interact_point() -> Vector2:
	return global_position

func interact() -> void:
	if on_interact.is_valid():
		on_interact.call()
