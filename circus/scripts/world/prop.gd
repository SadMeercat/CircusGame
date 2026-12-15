extends StaticBody2D
## Декорация мира: шатёр, фургон, дерево, фонарь… Рисуется кодом, имеет «подошву» для столкновений.

const Art = preload("res://scripts/art/art.gd")

const FOOTPRINTS := {
	"big_tent": Vector2(600, 150), "small_tent": Vector2(230, 60), "wagon": Vector2(236, 46),
	"stall": Vector2(216, 44), "tree": Vector2(26, 14), "bush": Vector2(54, 18), "lantern": Vector2(10, 8),
	"crate": Vector2(48, 22), "barrel": Vector2(36, 16), "hay": Vector2(70, 22), "rock": Vector2(42, 16),
	"board": Vector2(80, 12), "signpost": Vector2(12, 8), "carousel": Vector2(260, 60), "fence_row": Vector2.ZERO,
	"site": Vector2(0, 0), "cart": Vector2(150, 30), "plot": Vector2(0, 0), "flowers": Vector2(60, 16),
	"bench": Vector2(110, 14), "flag": Vector2(10, 8),
}

var kind := ""
var sd := 0.0
var opts: Dictionary = {}
var t := 0.0
var night := 0.0
var animated := false
var light: PointLight2D = null

# взаимодействие (необязательно)
var interact_label := ""
var interact_radius := 90.0
var interact_offset := Vector2(0, 20)
var on_interact: Callable = Callable()
var label_func: Callable = Callable()

func setup(p_kind: String, pos: Vector2, p_opts: Dictionary = {}) -> void:
	kind = p_kind
	position = pos
	opts = p_opts
	sd = float(opts.get("sd", pos.x * 0.013 + pos.y * 0.007))
	collision_layer = 1
	collision_mask = 0
	var fp: Vector2 = FOOTPRINTS.get(kind, Vector2(20, 10))
	if opts.has("footprint"):
		fp = opts["footprint"]
	if fp.x > 0.0:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = fp
		cs.shape = sh
		cs.position = Vector2(0, -fp.y * 0.5)
		add_child(cs)
	animated = kind in ["big_tent", "small_tent", "wagon", "stall", "cart", "flag"] or (kind == "carousel" and opts.get("fixed", false))
	if kind in ["lantern"] or opts.get("light", false):
		light = PointLight2D.new()
		light.texture = Game.light_texture()
		light.color = Color(1.0, 0.78, 0.48)
		light.texture_scale = float(opts.get("light_scale", 2.2))
		light.position = opts.get("light_pos", Vector2(16, -80))
		light.energy = 0.0
		add_child(light)

func footprint_rect() -> Rect2:
	var fp: Vector2 = opts.get("footprint", FOOTPRINTS.get(kind, Vector2(20, 10)))
	return Rect2(position + Vector2(-fp.x * 0.5, -fp.y), fp)

func set_night(n: float) -> void:
	var changed := absf(n - night) > 0.02
	night = n
	if light:
		light.energy = n * float(opts.get("light_energy", 1.1))
		light.visible = n > 0.03
	if changed:
		queue_redraw()

func _process(delta: float) -> void:
	if animated and is_visible_in_tree():
		t += delta
		queue_redraw()

func _draw() -> void:
	match kind:
		"big_tent": Art.big_tent(self, t, night)
		"small_tent": Art.small_tent(self, t, night)
		"wagon": Art.wagon(self, t, night, opts)
		"stall": Art.stall(self, t, night)
		"tree": Art.tree(self, sd, night)
		"bush": Art.bush(self, sd)
		"lantern": Art.lantern(self, night, sd)
		"crate": Art.crate(self, sd)
		"barrel": Art.barrel(self, sd)
		"hay": Art.hay(self, sd)
		"rock": Art.rock(self, sd)
		"board": Art.board(self, sd, night)
		"signpost": Art.signpost(self, sd)
		"carousel": Art.carousel(self, t, night, bool(opts.get("fixed", false)))
		"site": Art.site(self, float(opts.get("w", 500.0)), str(opts.get("label", "")), sd)
		"cart": Art.cart(self, t, night)
		"plot": Art.plot(self, str(opts.get("label", "")), sd)
		"flowers": Art.flowers(self, sd)
		"bench": Art.bench(self, sd)
		"flag": Art.flag(self, t, sd)
		"fence_row": Art.fence_row(self, float(opts.get("length", 1000.0)), sd)

# ---- интерфейс взаимодействия

func get_interact_text() -> String:
	if label_func.is_valid():
		return str(label_func.call())
	return interact_label

func interact_point() -> Vector2:
	return global_position + interact_offset

func interact() -> void:
	if on_interact.is_valid():
		on_interact.call()

func make_interactive(label: String, action: Callable, radius: float = 90.0, offset: Vector2 = Vector2(0, 20)) -> void:
	interact_label = label
	on_interact = action
	interact_radius = radius
	interact_offset = offset
	add_to_group("interactable")
