extends CharacterBody2D
## Сосед по лагерю: бродит у дома, вечером идёт к шатру, ночью спит.

const Art = preload("res://scripts/art/art.gd")
const Talk = preload("res://scripts/systems/talk.gd")

var npc_id := ""
var info: Dictionary = {}
var t := 0.0
var facing := 1.0
var moving := false
var sleeping := false
var talking := false
var target := Vector2.ZERO
var wait := 0.0
var stuck := 0.0
var speed := 70.0
var interact_radius := 85.0
var _show_name := false

func setup(id: String) -> void:
	npc_id = id
	info = DB.NPCS[id]
	position = Game.npc_home(id)
	target = position
	t = randf() * 10.0
	wait = randf() * 3.0
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 16.0 if info["kind"] == "bear" else 11.0
	cs.shape = sh
	cs.position = Vector2(0, -6)
	add_child(cs)
	add_to_group("interactable")
	if info["kind"] == "fire":
		var l := PointLight2D.new()
		l.texture = Game.light_texture()
		l.color = Color(1.0, 0.6, 0.3)
		l.texture_scale = 1.4
		l.position = Vector2(25, -94)
		l.name = "Torch"
		add_child(l)

func _anchor() -> Vector2:
	var h := Game.hour()
	var home := Game.npc_home(npc_id)
	if is_sleep_time() or Game.arrived_today(npc_id):
		return home
	if h >= 18.0 and h < 22.0 and info.has("evening") and Game.built.has("tent"):
		return info["evening"]
	return home

func is_sleep_time() -> bool:
	if bool(info.get("night_owl", false)):
		return false
	var h := Game.hour()
	return h >= 22.5 or h < 6.5

func _physics_process(delta: float) -> void:
	t += delta
	var pl: Node2D = Game.player
	if pl != null and is_instance_valid(pl) and pl.is_inside_tree():
		_show_name = pl.global_position.distance_to(global_position) < 160.0
	if talking:
		moving = false
		if pl != null and is_instance_valid(pl):
			facing = 1.0 if pl.global_position.x >= global_position.x else -1.0
		queue_redraw()
		return
	var anchor := _anchor()
	var radius := float(info.get("radius", 120.0))
	if Game.arrived_today(npc_id):
		radius = minf(radius, 60.0)
	if is_sleep_time():
		radius = 0.0
	if bool(info.get("static", false)) or radius <= 0.0 and global_position.distance_to(anchor) < 10.0:
		moving = false
		sleeping = is_sleep_time()
		if bool(info.get("static", false)):
			facing = -1.0
		queue_redraw()
		return
	sleeping = false
	if wait > 0.0:
		wait -= delta
		moving = false
		if target.distance_to(anchor) > radius + 60.0:
			wait = 0.0
	else:
		var to := target - global_position
		if to.length() < 8.0:
			wait = randf_range(2.0, 6.0)
			var ang := randf() * TAU
			target = anchor + Vector2(cos(ang), sin(ang) * 0.6) * randf() * radius
		else:
			var spd := speed * (1.8 if global_position.distance_to(anchor) > radius + 100.0 else 1.0)
			velocity = to.normalized() * spd
			var before := global_position
			move_and_slide()
			moving = true
			if absf(velocity.x) > 5.0:
				facing = signf(velocity.x)
			if before.distance_to(global_position) < spd * delta * 0.3:
				stuck += delta
				if stuck > 1.0:
					stuck = 0.0
					var ang2 := randf() * TAU
					target = anchor + Vector2(cos(ang2), sin(ang2)) * randf() * radius * 0.5
			else:
				stuck = 0.0
	queue_redraw()

func _draw() -> void:
	Art.character(self, str(info["kind"]), Vector2.ZERO, 1.0, t, facing, moving, sleeping)
	var top := -150.0 if info["kind"] != "ringmaster" else -170.0
	if sleeping:
		var ph := fposmod(t * 0.6, 1.0)
		Art.text_c(self, Vector2(18 + ph * 14, top + 20 - ph * 30), "z", 16 + int(ph * 10), Color(0.9, 0.9, 1.0, 1.0 - ph), 3)
	else:
		var mk := Game.npc_marker(npc_id)
		if mk != "":
			var bob := sin(t * 4.0) * 3.0
			var c := Vector2(0, top + bob)
			Art.blob(self, c, 13, 15, Art.CREAM, 3.0, 2.5)
			Art.text_c(self, c, mk, 20, Art.RED if mk == "!" else Color(0.25, 0.4, 0.55))
	if _show_name and not talking:
		Art.text_c(self, Vector2(0, 22), str(info["name"]), 15, Art.CREAM, 4)

func get_interact_text() -> String:
	return "Поговорить: " + str(info["name"])

func interact_point() -> Vector2:
	return global_position

func interact() -> void:
	talking = true
	Talk.start(npc_id, self)
