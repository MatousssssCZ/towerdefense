extends Node2D
## Prezentace bitvy: vrstvy země, cesty, parcel, stínů, postav a budov řazených
## podle Y u paty, střel, efektů a překryvu. Jen čte autoritativní stav bitvy.

const Fig = preload("res://scripts/view/figures.gd")
const Actor = preload("res://scripts/view/actor.gd")

const FRAME_STEPS := 5   # 12 fps = 5 simulačních kroků na kresbu

var battle
var art                  # registr grafiky (art.gd)
var anim_t := 0.0        # obrazový čas: stojí v pauze
var debug := false
var show_ui_marks := true

var selected := -1       # vybraná parcela
var hover_slot := -1
var hover_build := ""    # náhled dosahu při výběru budovy
var rally_mode := false
var rally_preview := {}  # {ok, point, reason}

var ground: Node2D
var wheat_layer: Node2D
var road: Node2D
var slots_layer: Node2D
var shadows: Node2D
var ysort: Node2D
var proj_layer: Node2D
var fx_layer: Node2D
var overlay: Node2D

var actors := {}         # klíč -> Actor
var effects: Array = []  # {kind, pos, t0, dur, ...}
var corpses: Array = []  # {unit, pos, flip, t0}
var release_t := {}      # tower_id -> anim_t posledního výstřelu
var door_t := {}         # tower_id -> anim_t otevření dveří


func _ready() -> void:
	ground = _layer("Zem", _draw_ground)
	wheat_layer = _layer("Obili", _draw_wheat)
	road = _layer("Cesta", _draw_road)
	slots_layer = _layer("Parcely", _draw_slots)
	shadows = _layer("Stiny", _draw_shadows)
	ysort = Node2D.new()
	ysort.name = "PostavyAStavby"
	ysort.y_sort_enabled = true
	add_child(ysort)
	proj_layer = _layer("Strely", _draw_projectiles)
	fx_layer = _layer("Efekty", _draw_effects)
	overlay = _layer("Prekryv", _draw_overlay)
	_add_decor()


func _layer(n: String, cb: Callable) -> Node2D:
	var l := Node2D.new()
	l.name = n
	l.draw.connect(cb.bind(l))
	add_child(l)
	return l


func _add_decor() -> void:
	_actor("decor:apple", "apple", Vector2(150, 930))
	_actor("decor:scarecrow", "scarecrow", Vector2(1770, 330))


func _actor(key: String, kind: String, pos: Vector2) -> Actor:
	var a: Actor = actors.get(key)
	if a == null:
		a = Actor.new()
		a.view = self
		a.kind = kind
		a.key = key
		ysort.add_child(a)
		actors[key] = a
	a.position = pos
	return a


func set_battle(b) -> void:
	battle = b
	for k in actors.keys():
		if not k.begins_with("decor:"):
			actors[k].queue_free()
			actors.erase(k)
	effects.clear()
	corpses.clear()
	release_t.clear()
	door_t.clear()
	selected = -1
	rally_mode = false
	anim_t = 0.0
	ground.queue_redraw()
	road.queue_redraw()


## Události ze simulace (spouští jen obrazové efekty).
func on_events(events: Array) -> void:
	for e in events:
		match e.t:
			"shot":
				release_t[e.tower] = anim_t
			"impact":
				effects.append({"kind": e.kind, "pos": e.pos, "t0": anim_t, "dur": 0.5 if e.kind == "stone" else 0.35})
			"kill":
				var en = {"type": e.type, "pos": e.pos}
				corpses.append({"unit": e.type, "pos": e.pos, "flip": false, "t0": anim_t})
				effects.append({"kind": "gold", "pos": e.pos + Vector2(0, -50), "t0": anim_t, "dur": 0.9, "text": "+%d" % e.gold})
			"guard_death":
				corpses.append({"unit": "guard", "pos": e.pos, "flip": true, "t0": anim_t})
			"guard_respawn":
				door_t[e.tower] = anim_t
			"build":
				if battle.phase == "wave":
					door_t[e.tower] = anim_t
			"leak":
				effects.append({"kind": "leak", "pos": Vector2(1880, 884), "t0": anim_t, "dur": 0.9, "text": "-%d život" % e.leak})


func advance(dt: float) -> void:
	anim_t += dt


func _process(_d: float) -> void:
	if battle == null:
		return
	_sync()
	wheat_layer.queue_redraw()
	slots_layer.queue_redraw()
	shadows.queue_redraw()
	proj_layer.queue_redraw()
	fx_layer.queue_redraw()
	overlay.queue_redraw()
	for k in actors:
		actors[k].queue_redraw()


func _sync() -> void:
	var live := {}
	for tid in battle.towers:
		var t: Dictionary = battle.towers[tid]
		var key := "t:%d" % tid
		live[key] = true
		_actor(key, "tower", battle.slots[t.slot].pos).ref = t
		for g in t.soldiers:
			if g.state == "dead":
				continue
			var gk := "g:%d:%d" % [tid, g.num]
			live[gk] = true
			var a := _actor(gk, "guard", g.pos)
			a.ref = g
			a.ref2 = t
	for e in battle.enemies:
		var key := "e:%d" % e.id
		live[key] = true
		_actor(key, "enemy", e.pos).ref = e
	# pády: krátký obrazový efekt mimo logiku
	var keep: Array = []
	for i in corpses.size():
		var c: Dictionary = corpses[i]
		if anim_t - c.t0 < 1.1:
			keep.append(c)
	corpses = keep
	for i in corpses.size():
		var key := "c:%d" % i
		live[key] = true
		_actor(key, "corpse", corpses[i].pos).ref = corpses[i]
	for k in actors.keys():
		if not live.has(k) and not k.begins_with("decor:"):
			actors[k].queue_free()
			actors.erase(k)
	var ek: Array = []
	for e in effects:
		if anim_t - e.t0 < e.dur:
			ek.append(e)
	effects = ek


# ---------------------------------------------------------------- vrstvy

func _draw_ground(ci: Node2D) -> void:
	if art.draw(ci, "bw_ground", Vector2.ZERO) or art.draw(ci, "bw_ground_test", Vector2.ZERO):
		return
	ci.draw_rect(Rect2(0, 0, 1920, 1080), Fig.OLIVA.lightened(0.34))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 110:
		var p := Vector2(rng.randf() * 1920, rng.randf() * 1080)
		var r := 30.0 + rng.randf() * 80.0
		var c := Fig.OLIVA.lightened(0.22 + rng.randf() * 0.22)
		c.a = 0.45
		ci.draw_circle(p, r, c)
	# kvítí dál od cesty
	for i in 500:
		var p := Vector2(rng.randf() * 1920, rng.randf() * 1080)
		if battle != null and battle.route.project(p).distance < 110:
			continue
		var c: Color = [Fig.SMETANA, Fig.MED, Color8(200, 200, 230), Fig.CIHLOVA][i % 4]
		ci.draw_circle(p, 2.5, c)


func _draw_wheat(ci: Node2D) -> void:
	Fig.wheat(ci, Rect2(1610, 102, 310, 300), anim_t)


func _draw_road(ci: Node2D) -> void:
	if battle == null:
		return
	if art.draw(ci, "bw_road", Vector2.ZERO) or art.draw(ci, "bw_road_test", Vector2.ZERO):
		return
	var pts: PackedVector2Array = battle.route.points
	var w := float(battle.L.road_width)
	_band(ci, pts, w + 8, Fig.PISEK.darkened(0.3))
	_band(ci, pts, w, Fig.PISEK)
	_band(ci, pts, w * 0.45, Fig.PISEK.lightened(0.12))


func _band(ci: Node2D, pts: PackedVector2Array, w: float, c: Color) -> void:
	for i in range(1, pts.size()):
		ci.draw_line(pts[i - 1], pts[i], c, w)
	for p in pts:
		ci.draw_circle(p, w * 0.5, c)


func _draw_slots(ci: Node2D) -> void:
	if battle == null:
		return
	for i in battle.slots.size():
		var s: Dictionary = battle.slots[i]
		var hl := 1.0 if i == selected else (0.5 if i == hover_slot else 0.0)
		if s.tower_id < 0:
			if not art.draw(ci, "bw_empty_slot", s.pos):
				Fig.empty_slot(ci, s.pos, hl)
		elif hl > 0.0:
			_ring(ci, s.pos, 62, Fig.MED, 3)


func _ring(ci: Node2D, c: Vector2, r: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 41:
		var a := TAU * i / 40.0
		pts.append(c + Vector2(cos(a) * r, sin(a) * r * 0.42))
	ci.draw_polyline(pts, col, w, true)


func _draw_shadows(ci: Node2D) -> void:
	if battle == null:
		return
	for k in actors:
		var a: Actor = actors[k]
		match a.kind:
			"enemy":
				var w := 18.0 if a.ref.type == "bandit" else (24.0 if a.ref.type == "wolf" else 22.0)
				_shadow(ci, a.position, w)
			"guard":
				_shadow(ci, a.position, 16)
			"tower":
				_shadow(ci, a.position, 60)


func _shadow(ci: Node2D, p: Vector2, w: float) -> void:
	if not art.draw(ci, "bw_shadow", p, 0, false, Color(1, 1, 1, 1), 0.0):
		Fig.shadow(ci, p, w)


# ---------------------------------------------------------------- postavy a budovy

func draw_actor(a: Actor) -> void:
	match a.kind:
		"tower":
			_draw_tower(a)
		"enemy":
			_draw_enemy(a)
		"guard":
			_draw_guard(a)
		"corpse":
			_draw_corpse(a)
		"apple":
			if not art.draw(a, "bw_apple_tree", Vector2.ZERO):
				Fig.apple_tree(a, Vector2.ZERO, anim_t)
		"scarecrow":
			var f := int(anim_t * 4.0) % 4
			if not art.draw(a, "bw_scarecrow", Vector2.ZERO, f):
				Fig.scarecrow(a, Vector2.ZERO, anim_t)


func _draw_tower(a: Actor) -> void:
	var t: Dictionary = a.ref
	var rel := -1.0
	if release_t.has(t.id):
		var k: float = (anim_t - release_t[t.id]) / 0.5
		if k < 1.0:
			rel = k
	var door := 0.0
	if door_t.has(t.id):
		var dk: float = anim_t - door_t[t.id]
		door = clampf(1.0 - absf(dk - 0.3) / 0.3, 0.0, 1.0) if dk < 0.6 else 0.0
	var id := "bw_%s_t%d" % [t.type, t.level]
	if art.draw(a, id, Vector2.ZERO):
		var rid: String = {"archer": "bw_archer_release", "mage": "bw_mage_release", "catapult": "bw_catapult_release", "barracks": "bw_barracks_doors"}[t.type]
		if t.type == "barracks":
			if door > 0.0:
				art.draw(a, rid, Vector2.ZERO, int(door * 3.99))
		elif rel >= 0.0:
			art.draw(a, rid, Vector2.ZERO, int(rel * 6.0))
		art.draw(a, "bw_flag_loop", Vector2(-50, -120), int(anim_t * 12.0))
		return
	Fig.draw_tower(a, t.type, t.level, Vector2.ZERO, anim_t, rel, door)


func _unit_frame(state: String, phase_frames: float) -> int:
	return int(phase_frames)


func _draw_unit(a: Actor, unit: String, state: String, frame: int, flip: bool, flash: float) -> void:
	var id := "bw_%s_%s" % [unit, state]
	var mod := Color(1, 1, 1).lerp(Color(1.6, 1.6, 1.6), flash)
	if not art.draw(a, id, Vector2.ZERO, frame, flip, mod):
		Fig.draw_unit(a, unit, Vector2.ZERO, state, frame, flip, flash)


## Snímek útoku podle simulace: nápřah 0–1 před úderem, úder na 2, návrat 3–5.
func _attack_frame(strike_at: int, last_strike: int) -> int:
	var tick: int = battle.tick
	var since := tick - last_strike
	if since >= 0 and since < 4 * FRAME_STEPS:
		return 2 + since / FRAME_STEPS
	var until := strike_at - tick
	if strike_at >= 0 and until >= 0 and until <= 2 * FRAME_STEPS:
		return 0 if until > FRAME_STEPS else 1
	return -1


func _draw_enemy(a: Actor) -> void:
	var e: Dictionary = a.ref
	var dir: Vector2 = battle.route.dir_at(e.progress)
	var flip := dir.x < -0.1
	var flash := 1.0 if battle.tick - int(e.last_hit) < 2 * FRAME_STEPS else 0.0
	var state := "walk"
	var frame := 0
	if e.bound:
		var t = battle.towers.get(e.guard_tower)
		if t != null:
			var g: Dictionary = t.soldiers[e.guard_num - 1]
			flip = g.pos.x < e.pos.x
		var af := _attack_frame(e.strike_at, e.last_strike)
		if af >= 0:
			state = "attack"
			frame = af
		else:
			state = "idle"
			frame = int(anim_t * 12.0 / 3.0) % 4
	else:
		var stride: float = {"bandit": 6.5, "wolf": 11.5, "armored": 4.6}.get(e.type, 6.5)
		frame = int(e.progress / stride) % 8
	_draw_unit(a, e.type, state, frame, flip, flash)
	if e.hp < e.max_hp:
		_hp_bar(a, Vector2(0, -60 if e.type == "armored" else (-52 if e.type == "bandit" else -36)), float(e.hp) / e.max_hp, Fig.CIHLOVA)


func _draw_guard(a: Actor) -> void:
	var g: Dictionary = a.ref
	var t: Dictionary = a.ref2
	var dir: Vector2 = battle.route.dir_at(t.rally_prog)
	var flip := dir.x > 0.1   # na stanovišti hledí proti příchozím
	var state := "idle"
	var frame: int = (int(anim_t * 12.0 / 3.0) + g.num) % 4
	if g.state == "walk":
		state = "walk"
		flip = g.target.x < g.pos.x
		frame = int(anim_t * 12.0) % 8
	elif g.enemy >= 0:
		var e = battle.enemy_by_id.get(g.enemy)
		if e != null:
			flip = e.pos.x < g.pos.x
		var af := _attack_frame(g.strike_at, g.last_strike)
		if af >= 0:
			state = "attack"
			frame = af
	_draw_unit(a, "guard", state, frame, flip, 0.0)
	if g.hp < g.max_hp:
		_hp_bar(a, Vector2(0, -56), float(g.hp) / g.max_hp, Fig.MODROTISK)


func _draw_corpse(a: Actor) -> void:
	var c: Dictionary = a.ref
	var k: float = (anim_t - c.t0) * 12.0
	var frame: int = mini(int(k), 5)
	var alpha: float = 1.0 if k < 6.0 else clampf(1.0 - (k - 6.0) / 7.0, 0.0, 1.0)
	a.modulate.a = alpha
	_draw_unit(a, c.unit, "fall", frame, c.flip, 0.0)


func _hp_bar(ci: CanvasItem, p: Vector2, k: float, col: Color) -> void:
	ci.draw_rect(Rect2(p + Vector2(-17, -3), Vector2(34, 6)), Fig.INKOUST)
	ci.draw_rect(Rect2(p + Vector2(-16, -2), Vector2(32 * clampf(k, 0, 1), 4)), col)


# ---------------------------------------------------------------- střely, efekty, překryv

func _draw_projectiles(ci: Node2D) -> void:
	if battle == null:
		return
	for p in battle.projectiles:
		match p.kind:
			"arrow":
				var e = battle.enemy_by_id.get(p.target)
				var dir: Vector2 = (e.pos - p.pos) if e != null else Vector2.RIGHT
				if not art.draw(ci, "bw_arrow", p.pos, 0, false, Color.WHITE, dir.angle()):
					Fig.arrow(ci, p.pos, dir)
			"magic":
				if not art.draw(ci, "bw_mage_projectile", p.pos, int(anim_t * 12.0)):
					Fig.magic(ci, p.pos, anim_t)
			"stone":
				var k := clampf(float(battle.tick - p.fired) / float(p.impact_at - p.fired), 0.0, 1.0)
				var h := sin(k * PI) * 90.0
				var pos: Vector2 = p.pos + Vector2(0, -h)
				if not art.draw(ci, "bw_stone", pos):
					Fig.stone(ci, pos, h)


func _draw_effects(ci: Node2D) -> void:
	var font := ThemeDB.fallback_font
	for e in effects:
		var k: float = (anim_t - e.t0) / e.dur
		match e.kind:
			"stone":
				if not art.draw(ci, "bw_impact", e.pos, int(k * 6.0)):
					Fig.impact(ci, e.pos, k, float(battle.B.towers.catapult.blast_px))
			"magic":
				if not art.draw(ci, "bw_magic_hit", e.pos, int(k * 6.0)):
					Fig.magic_hit(ci, e.pos, k)
			"arrow":
				ci.draw_circle(e.pos + Vector2(0, -16), 4.0 * (1.0 - k), Fig.SMETANA)
			"gold", "leak":
				var col := Fig.MED if e.kind == "gold" else Fig.CIHLOVA
				var pos: Vector2 = e.pos + Vector2(-14, -30 * k)
				ci.draw_string_outline(font, pos, e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Fig.INKOUST)
				ci.draw_string(font, pos, e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(col, 1.0 - k * 0.6))


func _range_circle(ci: Node2D, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c, r, Color(col, 0.10))
	ci.draw_arc(c, r, 0, TAU, 96, Color(col, 0.85), 3, true)


func _draw_overlay(ci: Node2D) -> void:
	if battle == null:
		return
	if selected >= 0 and show_ui_marks:
		var s: Dictionary = battle.slots[selected]
		var t = battle.slot_tower(selected)
		if t != null:
			_range_circle(ci, s.pos, battle.tower_range(t), Fig.SMETANA)
			if t.type == "barracks":
				_flag_marker(ci, t.rally, Fig.MODROTISK)
		elif hover_build != "":
			_range_circle(ci, s.pos, float(battle.B.towers[hover_build].range_px), Fig.SMETANA)
	if rally_mode and selected >= 0 and not rally_preview.is_empty():
		var col := Color8(120, 200, 120) if rally_preview.ok else Fig.CIHLOVA
		_range_circle(ci, battle.slots[selected].pos, float(battle.B.towers.barracks.range_px), col)
		_flag_marker(ci, rally_preview.point, col)
	if debug:
		_draw_debug(ci)


func _flag_marker(ci: Node2D, p: Vector2, col: Color) -> void:
	ci.draw_line(p, p + Vector2(0, -36), Fig.INKOUST, 3)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -36), p + Vector2(22, -29), p + Vector2(0, -22)]), col)
	ci.draw_circle(p, 5, Fig.INKOUST)


func _draw_debug(ci: Node2D) -> void:
	var font := ThemeDB.fallback_font
	var pts: PackedVector2Array = battle.route.points
	ci.draw_polyline(pts, Color(1, 0, 1, 0.9), 2)
	for p in pts:
		ci.draw_circle(p, 4, Color(1, 0, 1))
	var ex: Vector2 = battle.route.pos_at(battle.route.exit_progress)
	ci.draw_line(Vector2(1920 - 2, ex.y - 60), Vector2(1920 - 2, ex.y + 60), Color.RED, 4)
	for s in battle.slots:
		ci.draw_line(s.pos + Vector2(-8, 0), s.pos + Vector2(8, 0), Color.CYAN, 2)
		ci.draw_line(s.pos + Vector2(0, -8), s.pos + Vector2(0, 8), Color.CYAN, 2)
		ci.draw_string_outline(font, s.pos + Vector2(10, 30), s.id, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color.BLACK)
		ci.draw_string(font, s.pos + Vector2(10, 30), s.id, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.CYAN)
		var t = battle.slot_tower(battle.slots.find(s))
		if t != null:
			ci.draw_arc(s.pos, battle.tower_range(t), 0, TAU, 80, Color(0, 1, 1, 0.5), 1.5)
	var block: float = float(battle.B.towers.barracks.block_px)
	for tid in battle.towers:
		for g in battle.towers[tid].soldiers:
			if g.state != "dead":
				ci.draw_arc(g.pos, block, 0, TAU, 32, Color(1, 1, 0, 0.7), 1.5)
	for e in battle.enemies:
		ci.draw_circle(e.pos, 3, Color.RED)
	ci.draw_rect(Rect2(0, 0, 1920, 102), Color(1, 0, 0, 0.12))
	ci.draw_rect(Rect2(0, 948, 1920, 132), Color(1, 0, 0, 0.12))
