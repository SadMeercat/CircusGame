extends Node2D
## Находка на земле. Подбирается кнопкой действия.

const Art = preload("res://scripts/art/art.gd")

var item_id := ""
var index := 0
var t := 0.0
var interact_radius := 70.0
var light: PointLight2D = null

func setup(id: String, idx: int, pos: Vector2) -> void:
	item_id = id
	index = idx
	position = pos
	t = randf() * 10.0
	add_to_group("interactable")
	if id == "glow_mushroom" or id == "moth":
		light = PointLight2D.new()
		light.texture = Game.light_texture()
		light.texture_scale = 0.6
		light.color = Color(0.55, 1.0, 0.65) if id == "glow_mushroom" else Color(0.85, 0.85, 1.0)
		light.energy = 0.8
		light.position = Vector2(0, -16)
		add_child(light)
	update_visibility()

func update_visibility() -> void:
	var when := str(DB.item(item_id).get("time", ""))
	if when == "night":
		visible = Game.is_night()
	elif when == "day":
		visible = Game.is_day()
	else:
		visible = true

func _process(delta: float) -> void:
	if visible:
		t += delta
		queue_redraw()

func _draw() -> void:
	var bob := sin(t * 2.5) * 3.0
	var off := Vector2.ZERO
	if item_id == "moth":
		off = Vector2(sin(t * 1.3) * 14.0, -20.0 + sin(t * 2.1) * 8.0)
	Art.shadow(self, Vector2(0, 0), 12, 4)
	var sparkle := fposmod(t * 0.7, 1.0)
	if sparkle < 0.25:
		var a := sparkle / 0.25
		var p := Vector2(10, -26) + off
		draw_line(p + Vector2(-5, 0) * a, p + Vector2(5, 0) * a, Color(1, 1, 0.85, 1.0 - a), 2.0)
		draw_line(p + Vector2(0, -5) * a, p + Vector2(0, 5) * a, Color(1, 1, 0.85, 1.0 - a), 2.0)
	Art.icon(self, item_id, Vector2(0, -14 + bob) + off, 0.85, t)

func get_interact_text() -> String:
	return "Подобрать: " + DB.item_name(item_id)

func interact_point() -> Vector2:
	return global_position

func interact() -> void:
	if not Game.add_item(item_id):
		Game.say("Карманы полны! Продай что-нибудь Шнырю.")
		return
	Game.collected.append(index)
	Game.stats["found"] = int(Game.stats.get("found", 0)) + 1
	Game.say("Найдено: " + DB.item_name(item_id))
	Sound.play("pickup", randf_range(0.95, 1.08))
	queue_free()
