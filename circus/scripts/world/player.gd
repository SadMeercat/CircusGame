extends CharacterBody2D
## Новенький клоун. Клавиатура, геймпад, виртуальный стик или клик/тап по земле.

const Art = preload("res://scripts/art/art.gd")

const SPEED := 250.0

var t := 0.0
var facing := 1.0
var moving := false
var click_target = null
var near: Node = null
var light: PointLight2D
var _step_t := 0.0

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 12.0
	cs.shape = sh
	cs.position = Vector2(0, -6)
	add_child(cs)
	light = PointLight2D.new()
	light.texture = Game.light_texture()
	light.texture_scale = 2.6
	light.color = Color(1.0, 0.9, 0.75)
	light.energy = 0.0
	light.position = Vector2(0, -50)
	add_child(light)

func set_night(n: float) -> void:
	light.energy = n * 0.55
	light.visible = n > 0.03

func _physics_process(delta: float) -> void:
	t += delta
	var dir := Vector2.ZERO
	if not Game.ui_blocking():
		dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if Game.ui != null:
			var j: Vector2 = Game.ui.joystick_vector()
			if j.length() > 0.15:
				dir = j
		if dir.length() > 0.1:
			click_target = null
		elif click_target != null:
			var to: Vector2 = click_target - global_position
			if to.length() < 10.0:
				click_target = null
			else:
				dir = to.normalized()
	velocity = dir.limit_length(1.0) * SPEED
	var before := global_position
	move_and_slide()
	if click_target != null and before.distance_to(global_position) < 0.5 and dir != Vector2.ZERO:
		click_target = null
	moving = velocity.length() > 5.0 and before.distance_to(global_position) > 0.2
	if moving:
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.3
			Sound.step()
	else:
		_step_t = 0.05
	if absf(velocity.x) > 3.0:
		facing = signf(velocity.x)
	_update_near()
	queue_redraw()

func _update_near() -> void:
	var best: Node = null
	var best_d := INF
	if not Game.ui_blocking():
		for n in get_tree().get_nodes_in_group("interactable"):
			if not is_instance_valid(n) or not (n as CanvasItem).is_visible_in_tree():
				continue
			var p: Vector2 = n.interact_point()
			var d := p.distance_to(global_position)
			if d < float(n.interact_radius) and d < best_d:
				var txt: String = n.get_interact_text()
				if txt == "":
					continue
				best = n
				best_d = d
	near = best
	if Game.main != null and Game.main.world.placing != "":
		near = null
	if Game.ui != null:
		Game.ui.set_prompt(near.get_interact_text() if near != null else "")

func try_interact() -> void:
	if Game.main != null and Game.main.world.placing != "":
		Game.main.world.confirm_place()
		return
	if near != null and is_instance_valid(near):
		click_target = null
		near.interact()

func _unhandled_input(e: InputEvent) -> void:
	if Game.ui_blocking():
		return
	if e.is_action_pressed("interact"):
		try_interact()
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var p := get_global_mouse_position()
		# клик по объекту рядом — взаимодействие
		for n in get_tree().get_nodes_in_group("interactable"):
			if not is_instance_valid(n) or not (n as CanvasItem).is_visible_in_tree():
				continue
			var ip: Vector2 = n.interact_point()
			if ip.distance_to(p) < 60.0 and ip.distance_to(global_position) < float(n.interact_radius) + 20.0:
				if str(n.get_interact_text()) != "":
					near = n
					try_interact()
					get_viewport().set_input_as_handled()
					return
		click_target = p
		get_viewport().set_input_as_handled()

func _draw() -> void:
	Art.character(self, "clown", Vector2.ZERO, 1.0, t, facing, moving, false, {"gold_nose": Game.unlocked.has("gold_nose")})
	if click_target != null and not moving:
		pass
