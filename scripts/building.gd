extends Node2D
## Budova na stavebním místě: střelecká, magická, dílna nebo kasárna.

const Projectile = preload("res://scripts/projectile.gd")
const Soldier = preload("res://scripts/soldier.gd")

var game
var site := -1
var type := ""
var cfg: Dictionary
var invested := 0          # celková investice (v M2 přibydou vylepšení)
var used := false          # útok nebo blokování = použitá budova
var cd := 0.0
var targeting := "first"   # "first" = nejblíž bráně, "strongest" = nejvyšší max HP
var rally := Vector2.ZERO
var soldiers: Array = []
var fire_anim := 0.0


func setup(g, s: int, t: String) -> void:
	game = g
	site = s
	type = t
	cfg = g.B["buildings"][t]
	position = g.sites[s]
	invested = int(cfg["cost"])
	if type == "kasarna":
		rally = default_rally()
		for i in int(cfg["soldiers"]):
			var so = Soldier.new()
			so.setup(g, self, i)
			g.world.add_child(so)
			soldiers.append(so)


func range_radius() -> float:
	if type == "kasarna":
		return float(cfg["rally_range"])
	return float(cfg["range"])


func default_rally() -> Vector2:
	var p: Vector2 = game.closest_on_path(position)
	return position + (p - position).limit_length(range_radius())


## Přesune vlajku; mimo dosah ji posune na okraj dosahu. Vrací skutečnou pozici.
func set_rally(p: Vector2) -> Vector2:
	rally = position + (p - position).limit_length(range_radius())
	for s in soldiers:
		s.release_target()
	queue_redraw()
	return rally


func sell_value() -> int:
	if used:
		return int(floor(invested * float(game.B["used_sell_fraction"])))
	return invested


func remove() -> void:
	for s in soldiers:
		s.release_target()
		s.alive = false
		s.queue_free()
	soldiers.clear()


func update(dt: float) -> void:
	if fire_anim > 0.0:
		fire_anim = maxf(0.0, fire_anim - dt)
		queue_redraw()
	if type == "kasarna":
		for s in soldiers:
			s.update(dt)
		return
	cd -= dt
	if cd <= 0.0:
		var t = game.pick_target(position, range_radius(), targeting)
		if t == null:
			cd = 0.0
			return
		_fire(t)
		cd += float(cfg["attack_interval"])
		used = true
		fire_anim = 0.15


func _fire(t) -> void:
	var tu: Dictionary = game.B["tuning"]
	var p = Projectile.new()
	match type:
		"strelecka":
			p.setup_homing(game, "arrow", position + Vector2(0, -14), t, float(tu["arrow_speed"]), float(cfg["damage"]))
		"magicka":
			p.setup_homing(game, "bolt", position + Vector2(0, -16), t, float(tu["bolt_speed"]), float(cfg["damage"]))
		"dilna":
			var flight := float(tu["bomb_flight"])
			var aim: Vector2 = t.position
			if not t.is_blocked():
				aim = game.pos_at(t.progress + t.speed * flight)
			p.setup_bomb(game, position + Vector2(0, -12), aim, flight, float(cfg["damage"]), float(cfg["blast_radius"]), float(tu["bomb_arc"]))
	game.add_projectile(p)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var lift := -2.0 if fire_anim > 0.0 else 0.0
	match type:
		"strelecka":
			draw_rect(Rect2(-15, -20 + lift, 30, 34), Color(0.62, 0.45, 0.28))
			for i in 3:
				draw_rect(Rect2(-15 + i * 11, -26 + lift, 8, 7), Color(0.62, 0.45, 0.28))
			draw_rect(Rect2(-15, -20 + lift, 30, 34), Color(0.3, 0.2, 0.1), false, 2.0)
		"magicka":
			draw_colored_polygon(PackedVector2Array([Vector2(-15, 14), Vector2(15, 14), Vector2(9, -14 + lift), Vector2(-9, -14 + lift)]), Color(0.38, 0.3, 0.62))
			draw_circle(Vector2(0, -20 + lift), 7, Color(0.6, 0.85, 1.0) if fire_anim > 0.0 else Color(0.45, 0.65, 1.0))
		"dilna":
			draw_rect(Rect2(-17, -12, 34, 26), Color(0.45, 0.45, 0.48))
			draw_colored_polygon(PackedVector2Array([Vector2(-19, -12), Vector2(19, -12), Vector2(0, -26)]), Color(0.5, 0.28, 0.2))
			draw_circle(Vector2(0, 2 + lift), 6, Color(0.95, 0.55, 0.15))
		"kasarna":
			draw_rect(Rect2(-18, -14, 36, 28), Color(0.55, 0.5, 0.42))
			draw_rect(Rect2(-18, -14, 36, 28), Color(0.25, 0.22, 0.18), false, 2.0)
			draw_rect(Rect2(-5, 2, 10, 12), Color(0.3, 0.2, 0.12))
			# vlajka na shromaždišti
			var r := rally - position
			draw_line(r, r + Vector2(0, -24), Color(0.35, 0.25, 0.15), 2.0)
			draw_colored_polygon(PackedVector2Array([r + Vector2(0, -24), r + Vector2(14, -19), r + Vector2(0, -14)]), Color(0.2, 0.4, 0.95))
	var letter: String = {"strelecka": "S", "magicka": "M", "dilna": "D", "kasarna": "K"}[type]
	draw_string(font, Vector2(-20, 30), letter, HORIZONTAL_ALIGNMENT_CENTER, 40, 13, Color(1, 1, 1, 0.9))
