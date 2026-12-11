extends Node2D
## Střela: šíp a magický blesk letí za cílem, bomba letí obloukem na bod a vybuchne.

var game
var kind := "arrow"
var target = null
var target_pos := Vector2.ZERO
var start := Vector2.ZERO
var speed := 400.0
var damage := 0.0
var blast := 0.0
var flight := 1.0
var arc := 0.0
var t := 0.0
var height := 0.0


func _ready() -> void:
	z_index = 2


func setup_homing(g, k: String, from: Vector2, tgt, spd: float, dmg: float) -> void:
	game = g
	kind = k
	position = from
	target = tgt
	target_pos = tgt.position
	speed = spd
	damage = dmg


func setup_bomb(g, from: Vector2, aim: Vector2, fl: float, dmg: float, radius: float, arc_h: float) -> void:
	game = g
	kind = "bomb"
	position = from
	start = from
	target_pos = aim
	flight = fl
	damage = dmg
	blast = radius
	arc = arc_h


func update(dt: float) -> void:
	if kind == "bomb":
		t += dt
		var k := minf(1.0, t / flight)
		position = start.lerp(target_pos, k)
		height = sin(k * PI) * arc
		queue_redraw()
		if k >= 1.0:
			game.explode(target_pos, blast, damage)
			game.remove_projectile(self)
		return
	if target != null and is_instance_valid(target) and not target.dead:
		target_pos = target.position
	var to := target_pos - position
	var step := speed * dt
	if to.length() <= step:
		position = target_pos
		if target != null and is_instance_valid(target) and not target.dead:
			target.take_damage(damage)
			game.add_effect("ring", target_pos, 9.0, Color(1, 1, 0.8) if kind == "arrow" else Color(0.6, 0.8, 1.0), 0.18)
		game.remove_projectile(self)
		return
	position += to.normalized() * step
	rotation = to.angle()
	queue_redraw()


func _draw() -> void:
	match kind:
		"arrow":
			draw_line(Vector2(-8, 0), Vector2(6, 0), Color(0.95, 0.9, 0.7), 2.0)
		"bolt":
			draw_circle(Vector2.ZERO, 5, Color(0.55, 0.8, 1.0))
			draw_circle(Vector2.ZERO, 2.5, Color(1, 1, 1))
		"bomb":
			draw_circle(Vector2(0, 4), 4, Color(0, 0, 0, 0.25))
			draw_circle(Vector2(0, -height), 6, Color(0.2, 0.2, 0.2))
			draw_circle(Vector2(2, -height - 3), 2, Color(1, 0.6, 0.2))
