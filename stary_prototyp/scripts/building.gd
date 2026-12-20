extends Node2D
## Budova na stavebním místě: střelecká, magická, dílna nebo kasárna.

const Cfg = preload("res://scripts/config.gd")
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
			p.setup_homing(game, "arrow", position + Vector2(0, -52), t, float(tu["arrow_speed"]), float(cfg["damage"]))
		"magicka":
			p.setup_homing(game, "bolt", position + Vector2(0, -60), t, float(tu["bolt_speed"]), float(cfg["damage"]))
		"dilna":
			var flight := float(tu["bomb_flight"])
			var aim: Vector2 = t.position
			if not t.is_blocked():
				aim = game.pos_at(t.progress + t.speed * flight)
			p.setup_bomb(game, position + Vector2(0, -40), aim, flight, float(cfg["damage"]), float(cfg["blast_radius"]), float(tu["bomb_arc"]))
	game.add_projectile(p)


const SPRITE_W := {"strelecka": 76.0, "magicka": 80.0, "dilna": 80.0, "kasarna": 88.0}


func _draw() -> void:
	var t: Texture2D = Cfg.tex("res://assets/sprites/%s.png" % type)
	if t != null:
		var w: float = SPRITE_W[type]
		var h := w * t.get_height() / t.get_width()
		var bump := 1.04 if fire_anim > 0.0 else 1.0
		draw_texture_rect(t, Rect2(-w * bump / 2, 24 - h * bump, w * bump, h * bump), false)
	if type == "kasarna":
		# vlajka na shromaždišti
		var r := rally - position
		draw_line(r, r + Vector2(0, -24), Color(0.35, 0.25, 0.15), 2.5)
		draw_colored_polygon(PackedVector2Array([r + Vector2(0, -24), r + Vector2(15, -19), r + Vector2(0, -13)]), Color(0.2, 0.4, 0.95))
