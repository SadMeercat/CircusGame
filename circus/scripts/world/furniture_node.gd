extends Node2D
## Предмет мебели в фургоне.

const Art = preload("res://scripts/art/art.gd")

var item_id := ""
var index := 0
var t := 0.0
var interact_radius := 70.0
var animated := false

func setup(id: String, idx: int, pos: Vector2) -> void:
	item_id = id
	index = idx
	position = pos
	add_to_group("interactable")
	var info := DB.item(id)
	if bool(info.get("flat", false)):
		z_index = -1
		interact_radius = 0.0
	animated = id in ["f_lamp", "f_crystal", "f_torch", "f_gramophone", "f_star"]
	if bool(info.get("light", false)):
		var l := PointLight2D.new()
		l.texture = Game.light_texture()
		l.texture_scale = 2.4
		l.energy = 0.9
		l.color = Color(1.0, 0.8, 0.5) if id != "f_crystal" else Color(0.6, 0.8, 1.0)
		l.position = Vector2(0, -60)
		add_child(l)

func _process(delta: float) -> void:
	if animated and is_visible_in_tree():
		t += delta
		queue_redraw()

func _draw() -> void:
	Art.furniture(self, item_id, Vector2.ZERO, 1.0, t)

func get_interact_text() -> String:
	if interact_radius <= 0.0:
		return ""
	match item_id:
		"f_bed":
			return "Койка: лечь спать / убрать"
		"f_gramophone":
			return "Граммофон: завести / убрать"
	return "Убрать в рюкзак: " + DB.item_name(item_id)

func interact_point() -> Vector2:
	return global_position + Vector2(0, 10)

func interact() -> void:
	Game.main.interior.furniture_menu(self)
