extends Node2D

const Cfg = preload("res://scripts/config.gd")
## Bez vlastní grafiky pro běžce a obra: ork sprite ve jiné velikosti a barvě.
const LOOK := {
	"ork": {"h": 34.0, "tint": Color(1, 1, 1)},
	"bezec": {"h": 27.0, "tint": Color(1.0, 0.85, 0.45)},
	"obr": {"h": 52.0, "tint": Color(0.8, 0.62, 0.95)},
}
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
var facing := 1.0
var walk_t := 0.0         # čas animace chůze
var fighting := false     # bojuje s vojákem (animace útoku)
var lane := 0.0          # posun napříč cestou v px (hlouček vedle sebe)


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
	fighting = false
	if blocker != null:
		# Stojí. Útočí, jen když je voják u něj.
		if blocker.position.distance_to(position) <= game.contact_distance + 3.0:
			fighting = true
			attack_cd -= dt
			if attack_cd <= 0.0:
				attack_cd += attack_interval
				blocker.take_damage(damage)
		queue_redraw()
		return
	attack_cd = attack_interval * 0.5
	progress += speed * dt
	walk_t += dt * speed / 45.0   # rychlejší nepřítel = rychlejší kroky
	var np: Vector2 = game.pos_at(progress) + game.normal_at(progress) * lane
	if absf(np.x - position.x) > 0.01:
		facing = signf(np.x - position.x)
	position = np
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
	var look: Dictionary = LOOK.get(kind, LOOK["ork"])
	var h: float = look["h"]
	var t: Texture2D = Cfg.tex("res://assets/sprites/ork.png")
	var col: Color = look["tint"]
	if flash > 0.0:
		col = Color(1.6, 1.6, 1.6)
	var drawn := false
	if fighting:
		drawn = Cfg.draw_anim(self, "ork", "attack", Cfg.attack_frame("ork", attack_cd, attack_interval), h, facing, col, 8.0)
	else:
		var f := 0 if blocker != null else int(walk_t * 1000.0 / Cfg.anim_frame_ms("ork", "walk"))
		drawn = Cfg.draw_anim(self, "ork", "walk", f, h, facing, col, 8.0)
	if not drawn and t != null:
		var w := h * t.get_width() / t.get_height()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing, 1.0))
		draw_texture_rect(t, Rect2(-w / 2, 8 - h, w, h), false, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif not drawn:
		draw_circle(Vector2.ZERO, radius, Color(0.33, 0.62, 0.22))
	# Ukazatel zdraví
	var bw := maxf(22.0, radius * 2.0)
	var y := 2.0 - h
	draw_rect(Rect2(-bw / 2, y, bw, 4), Color(0.15, 0.05, 0.05))
	draw_rect(Rect2(-bw / 2, y, bw * clampf(hp / max_hp, 0.0, 1.0), 4), Color(0.85, 0.15, 0.1))
