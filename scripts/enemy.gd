extends Node2D
## Nepřítel: jde po cestě podle ušlé vzdálenosti (progress). Když ho zadrží voják, stojí a bojuje.

var game
var kind := "ork"
var max_hp := 1.0
var hp := 1.0
var speed := 1.0
var damage := 1.0          # poškození proti vojákům (už vynásobené obtížností)
var attack_interval := 1.0
var gold := 0
var leak := 1
var progress := 0.0
var blocker = null         # voják, který ho drží
var attack_cd := 0.0
var flash := 0.0
var dead := false
var radius := 10.0


func setup(g, id: String, diff: Dictionary) -> void:
	game = g
	kind = id
	var c: Dictionary = g.B["enemies"][id]
	max_hp = float(c["hp"]) * float(diff["hp"])
	hp = max_hp
	speed = float(c["speed"])
	damage = float(c["damage"]) * float(diff["damage"])
	attack_interval = float(c["attack_interval"])
	gold = int(c["gold"])
	leak = int(c["leak"])
	radius = {"ork": 11.0, "bezec": 8.0, "obr": 17.0}.get(id, 10.0)
	position = g.pos_at(0.0)


func is_blocked() -> bool:
	return blocker != null


func update(dt: float) -> void:
	flash = maxf(0.0, flash - dt)
	if blocker != null:
		if not is_instance_valid(blocker) or not blocker.alive or blocker.target != self:
			blocker = null
	if blocker != null:
		# Stojí. Útočí, jen když je voják u něj.
		if blocker.position.distance_to(position) <= game.contact_distance + 3.0:
			attack_cd -= dt
			if attack_cd <= 0.0:
				attack_cd += attack_interval
				blocker.take_damage(damage)
		queue_redraw()
		return
	attack_cd = attack_interval * 0.5
	progress += speed * dt
	position = game.pos_at(progress)
	queue_redraw()
	if progress >= game.path_len:
		game.enemy_leaked(self)


func take_damage(amount: float) -> void:
	if dead:
		return
	hp -= amount
	flash = 0.12
	queue_redraw()
	if hp <= 0.0:
		hp = 0.0
		dead = true
		game.enemy_killed(self)


func _draw() -> void:
	var col: Color
	match kind:
		"ork":
			col = Color(0.33, 0.62, 0.22)
			draw_circle(Vector2.ZERO, radius, col)
			draw_arc(Vector2.ZERO, radius, 0, TAU, 20, Color(0.15, 0.3, 0.1), 2.0)
		"bezec":
			col = Color(0.95, 0.75, 0.2)
			var r := radius
			draw_colored_polygon(PackedVector2Array([Vector2(r + 3, 0), Vector2(0, r), Vector2(-r, 0), Vector2(0, -r)]), col)
			draw_polyline(PackedVector2Array([Vector2(r + 3, 0), Vector2(0, r), Vector2(-r, 0), Vector2(0, -r), Vector2(r + 3, 0)]), Color(0.45, 0.3, 0.05), 1.5)
		"obr":
			col = Color(0.55, 0.35, 0.65)
			var rect := Rect2(-radius, -radius, radius * 2, radius * 2)
			draw_rect(rect, col)
			draw_rect(rect, Color(0.25, 0.12, 0.3), false, 2.5)
	if flash > 0.0:
		draw_circle(Vector2.ZERO, radius + 1, Color(1, 1, 1, 0.75))
	# Ukazatel zdraví
	var w := maxf(22.0, radius * 2.0)
	var y := -radius - 8.0
	draw_rect(Rect2(-w / 2, y, w, 4), Color(0.15, 0.05, 0.05))
	draw_rect(Rect2(-w / 2, y, w * clampf(hp / max_hp, 0.0, 1.0), 4), Color(0.85, 0.15, 0.1))
