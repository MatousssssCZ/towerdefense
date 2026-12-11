extends Node2D
## Voják z kasáren. Zadrží jednoho pozemního nepřítele u vlajky.

const OFFSETS := [Vector2(-14, -8), Vector2(14, -8), Vector2(0, 12), Vector2(0, -16)]

var game
var barracks
var index := 0
var max_hp := 1.0
var hp := 1.0
var alive := true
var respawn_t := 0.0
var target = null
var attack_cd := 0.0
var regen_wait := 0.0
var flash := 0.0


func setup(g, b, i: int) -> void:
	game = g
	barracks = b
	index = i
	max_hp = float(b.cfg["soldier_hp"])
	hp = max_hp
	position = b.position


func home() -> Vector2:
	return barracks.rally + OFFSETS[index % OFFSETS.size()]


func update(dt: float) -> void:
	flash = maxf(0.0, flash - dt)
	var c: Dictionary = barracks.cfg
	if not alive:
		respawn_t -= dt
		if respawn_t <= 0.0:
			# Vstává v kasárnách a jde na aktuální místo vlajky.
			alive = true
			hp = max_hp
			position = barracks.position
			regen_wait = 0.0
			visible = true
		return
	if target != null and (not is_instance_valid(target) or target.dead or target.blocker != self):
		target = null
	if target == null:
		_acquire()
	var spd := float(c["soldier_speed"])
	if target != null:
		regen_wait = float(c["regen_delay"])
		var cd: float = game.contact_distance
		var d := position.distance_to(target.position)
		if d > cd:
			var dest: Vector2 = target.position + (position - target.position).normalized() * (cd - 2.0)
			position = position.move_toward(dest, spd * dt)
		else:
			attack_cd -= dt
			if attack_cd <= 0.0:
				attack_cd += float(c["attack_interval"])
				target.take_damage(float(c["soldier_damage"]))
				barracks.used = true
	else:
		position = position.move_toward(home(), spd * dt)
		if regen_wait > 0.0:
			regen_wait -= dt
		elif hp < max_hp:
			hp = minf(max_hp, hp + float(c["regen_hp_per_sec"]) * dt)
	queue_redraw()


func _acquire() -> void:
	var best = null
	var best_p := -INF
	var r: float = game.soldier_engage_radius
	for e in game.enemies:
		if e.dead:
			continue
		if e.blocker != null and is_instance_valid(e.blocker) and e.blocker.alive:
			continue
		if e.position.distance_to(barracks.rally) > r:
			continue
		if e.progress > best_p:
			best_p = e.progress
			best = e
	if best != null:
		target = best
		best.blocker = self
		attack_cd = 0.0
		barracks.used = true   # blokování se počítá jako použití


func take_damage(amount: float) -> void:
	if not alive:
		return
	hp -= amount
	flash = 0.12
	if hp <= 0.0:
		die()


func die() -> void:
	alive = false
	hp = 0.0
	visible = false
	respawn_t = float(barracks.cfg["respawn"])
	release_target()


func release_target() -> void:
	if target != null and is_instance_valid(target) and target.blocker == self:
		target.blocker = null
	target = null


func _draw() -> void:
	draw_circle(Vector2.ZERO, 7, Color(0.25, 0.45, 0.9))
	draw_arc(Vector2.ZERO, 7, 0, TAU, 16, Color(0.9, 0.9, 1.0), 1.5)
	draw_line(Vector2(4, -2), Vector2(11, -9), Color(0.85, 0.85, 0.85), 2.0)
	if flash > 0.0:
		draw_circle(Vector2.ZERO, 8, Color(1, 0.3, 0.3, 0.6))
	draw_rect(Rect2(-9, -14, 18, 3), Color(0.1, 0.1, 0.15))
	draw_rect(Rect2(-9, -14, 18 * clampf(hp / max_hp, 0.0, 1.0), 3), Color(0.3, 0.85, 0.35))
