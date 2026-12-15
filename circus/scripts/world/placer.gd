extends Node2D
## «Призрак» участка или украшения перед клоуном в режиме расстановки.

const Art = preload("res://scripts/art/art.gd")

var item_id := ""
var valid := false
var t := 0.0

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _draw() -> void:
	var col := Color(0.45, 0.85, 0.45, 0.35) if valid else Color(0.95, 0.3, 0.25, 0.35)
	var pulse := 0.75 + sin(t * 5.0) * 0.25
	if item_id == "plot_kit":
		var nm := DB.npc_name(Game.invited) if Game.invited != "" else ""
		Art.plot(self, "Участок: " + nm if nm != "" else "", 7.0, Color(col, col.a * pulse))
		return
	var r: Rect2 = footprint()
	r = r.grow(10)
	draw_colored_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), Color(col, col.a * pulse))
	modulate = Color(1, 1, 1, 0.75)
	Art.decor(self, str(DB.item(item_id).get("prop", "")), t, 0.0, 3.0)

## Прямоугольник, который займёт объект (в локальных координатах)
func footprint() -> Rect2:
	return local_rect(item_id)

static func local_rect(id: String) -> Rect2:
	if id == "plot_kit":
		return Rect2(-130, -70, 260, 84)
	var fp := Vector2(40, 16)
	match str(DB.item(id).get("prop", "")):
		"lantern", "flag": fp = Vector2(24, 12)
		"bench": fp = Vector2(112, 16)
		"hay": fp = Vector2(72, 22)
		"flowers": fp = Vector2(66, 18)
		"bush": fp = Vector2(56, 18)
		"crate": fp = Vector2(50, 22)
	return Rect2(-fp.x * 0.5, -fp.y, fp.x, fp.y)
