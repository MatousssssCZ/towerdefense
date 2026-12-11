extends Node2D

const Cfg = preload("res://scripts/config.gd")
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
var facing := 1.0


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
	var before := position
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
	if target != null and absf(target.position.x - position.x) > 1.0:
		facing = signf(target.position.x - position.x)
	elif absf(position.x - before.x) > 0.01:
		facing = signf(position.x - before.x)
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
	var t: Texture2D = Cfg.tex("res://assets/sprites/vojak.png")
	var h := 34.0
	if t != null:
		var w := h * t.get_width() / t.get_height()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing, 1.0))
		draw_texture_rect(t, Rect2(-w / 2, 6 - h, w, h), false, Color(1.6, 0.8, 0.8) if flash > 0.0 else Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2.ZERO, 7, Color(0.25, 0.45, 0.9))
	draw_rect(Rect2(-9, 1 - h, 18, 3), Color(0.1, 0.1, 0.15))
	draw_rect(Rect2(-9, 1 - h, 18 * clampf(hp / max_hp, 0.0, 1.0), 3), Color(0.3, 0.85, 0.35))
