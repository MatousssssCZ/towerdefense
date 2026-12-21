extends Node2D
## Prezentace bitvy: vrstvy země, cesty, parcel, stínů, postav a budov řazených
## podle Y u paty, střel, efektů a překryvu. Jen čte autoritativní stav bitvy.

const Fig = preload("res://scripts/view/figures.gd")
const Actor = preload("res://scripts/view/actor.gd")

const FRAME_STEPS := 5   # 12 fps = 5 simulačních kroků na kresbu
const DECOR_JSON := "res://art/dekorace.json"
# Pracovní body střel vzhledem k patě budovy (grafika G, CLAUDE_ART.md). Fyzika
# dál počítá od LAUNCH_OFFSET simulace; obraz během letu plynule přejde na skutečnou pozici.
const WORK_POINT := {"archer": Vector2(24, -70), "mage": Vector2(33, -84), "catapult": Vector2(42, -99)}
const LAUNCH_OFFSET := Vector2(0, -64)
const VISUAL_BLEND_STEPS := 15  # u šípu a magie: za 0,25 s střela splyne se simulací
const REL_FPS := 16.0           # výstřel / dveře: 8 snímků při 16 fps
const UNIT_SHADOW := Vector2(0.32, 0.26)   # bw_shadow 96×32 → ~30×8 px
const TOWER_SHADOW := Vector2(1.3, 0.94)   # → ~125×30 px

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
var tower_flip := {}     # tower_id -> true, když poslední cíl byl vlevo
var art_map := false     # dodaná mapa (bw_ground) – obilí a dekorace jsou v ní / v dekorace.json
var butterflies: Array = []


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
	art_map = art != null and (art.has("bw_ground") or art.has("bw_ground_test"))
	var list: Array = []
	if art_map and FileAccess.file_exists(DECOR_JSON):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DECOR_JSON))
		if d is Array:
			list = d
	if list.is_empty():
		_actor("decor:apple", "apple", Vector2(150, 930))
		_actor("decor:scarecrow", "scarecrow", Vector2(1770, 330))
		return
	for i in list.size():
		var it: Dictionary = list[i]
		var id := str(it.get("id", ""))
		var pos := Vector2(float(it.get("x", 0)), float(it.get("y", 0)))
		var sc := float(it.get("scale", 1.0))
		if id == "bw_butterfly":
			butterflies.append({"pos": pos, "scale": sc, "phase": i * 1.7})
			continue
		var a := _actor("decor:%d" % i, "decor", pos)
		a.ref = {"id": id, "scale": sc, "phase": i * 0.37}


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
	tower_flip.clear()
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
				var en = battle.enemy_by_id.get(e.enemy)
				var t = battle.towers.get(e.tower)
				if en != null and t != null:
					tower_flip[e.tower] = en.pos.x < battle.slots[t.slot].pos.x
			"impact":
				var dur := 0.35
				if e.kind == "stone" and art.has("bw_impact"):
					dur = 0.5
				elif e.kind == "magic" and art.has("bw_magic_hit"):
					dur = 0.5
				elif e.kind == "stone":
					dur = 0.5
				effects.append({"kind": e.kind, "pos": e.pos, "t0": anim_t, "dur": dur})
			"kill":
				var en = {"type": e.type, "pos": e.pos}
				var ea: Actor = actors.get("e:%d" % e.enemy)
				corpses.append({"unit": e.type, "pos": e.pos, "flip": ea.flip if ea != null else false, "t0": anim_t})
				effects.append({"kind": "gold", "pos": e.pos + Vector2(0, -50), "t0": anim_t, "dur": 0.9, "text": "+%d" % e.gold})
			"guard_death":
				var ga: Actor = actors.get("g:%d:%d" % [e.tower, e.guard])
				corpses.append({"unit": "guard", "pos": e.pos, "flip": ga.flip if ga != null else true, "t0": anim_t})
			"guard_respawn":
				door_t[e.tower] = anim_t
			"build":
				if battle.phase == "wave":
					door_t[e.tower] = anim_t
				effects.append({"kind": "build", "pos": battle.slots[e.slot].pos, "t0": anim_t, "dur": 0.5})
			"upgrade":
				effects.append({"kind": "build", "pos": battle.slots[e.slot].pos, "t0": anim_t, "dur": 0.5})
			"sell":
				effects.append({"kind": "dust", "pos": battle.slots[e.slot].pos, "t0": anim_t, "dur": 0.5})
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
	if art_map:
		return   # obilí, mlýn a plot jsou součástí bw_ground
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
		if hl > 0.0 and art.has("bw_selection"):
			art.draw(ci, "bw_selection", s.pos, 0, false, Color(1, 1, 1, hl))
		if s.tower_id < 0:
			if not art.draw(ci, "bw_empty_slot", s.pos):
				Fig.empty_slot(ci, s.pos, hl)
		elif hl > 0.0 and not art.has("bw_selection"):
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
	var scl := TOWER_SHADOW if w >= 60.0 else UNIT_SHADOW * (w / 18.0)
	if not art.draw(ci, "bw_shadow", p, 0, false, Color(1, 1, 1, 1), 0.0, scl):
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
		"decor":
			var d: Dictionary = a.ref
			var sc := float(d.scale)
			var f2: int = art.frame_at(d.id, anim_t + float(d.phase))
			if not art.draw(a, d.id, Vector2.ZERO, f2, false, Color.WHITE, 0.0, Vector2(sc, sc)):
				match d.id:
					"bw_apple_tree": Fig.apple_tree(a, Vector2.ZERO, anim_t)
					"bw_scarecrow": Fig.scarecrow(a, Vector2.ZERO, anim_t)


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
	if art.has(id):
		var flip: bool = tower_flip.get(t.id, false)
		match t.type:
			"barracks":
				art.draw(a, id, Vector2.ZERO)
				# dveře: 8 snímků při 16 fps, v klidu zavřený snímek 0
				var df := 0
				if door_t.has(t.id):
					var dk: float = anim_t - door_t[t.id]
					if dk < 8.0 / REL_FPS:
						df = int(dk * REL_FPS)
				art.draw(a, "bw_barracks_doors", Vector2.ZERO, df)
			"catapult":
				# celý stroj se během výstřelu nahradí; vypuštění = přechod na snímek 5
				var cf := _catapult_frame(t)
				var rid := "bw_catapult_t%d_release" % t.level
				if cf < 0 or not art.draw(a, rid, Vector2.ZERO, cf, flip):
					art.draw(a, id, Vector2.ZERO, 0, flip)
			_:
				art.draw(a, id, Vector2.ZERO, 0, flip)
				var rid2 := "bw_%s_release" % t.type
				if release_t.has(t.id):
					var rk: float = anim_t - release_t[t.id]
					if rk < 8.0 / REL_FPS:
						art.draw(a, rid2, Vector2.ZERO, int(rk * REL_FPS), flip)
		return
	Fig.draw_tower(a, t.type, t.level, Vector2.ZERO, anim_t, rel, door)


## Snímek katapultu: nápřah 0–4 předem (když má věž nabito a cíl v dosahu),
## vypuštění na přechodu 4→5 v okamžiku výstřelu simulace, pak 5–7. -1 = klid.
func _catapult_frame(t: Dictionary) -> int:
	var lead := 5.0 * 60.0 / REL_FPS   # 5 snímků před výstřelem ≈ 19 kroků
	if release_t.has(t.id):
		var rk: float = anim_t - release_t[t.id]
		if rk < 3.0 / REL_FPS:
			return 5 + int(rk * REL_FPS)
	var until: int = int(t.ready_at) - int(battle.tick)
	if until > 0 and until <= int(lead) and battle.phase == "wave" and _enemy_in_range(t):
		return clampi(int((lead - until) / lead * 5.0), 0, 4)
	return -1


func _enemy_in_range(t: Dictionary) -> bool:
	var c: Vector2 = battle.slots[t.slot].pos
	var r: float = battle.tower_range(t)
	for e in battle.enemies:
		if c.distance_to(e.pos) <= r:
			return true
	return false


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
	if absf(dir.x) > 0.1:   # ve svislém úseku drž poslední orientaci
		a.flip = dir.x < 0.0
	var since_hit: int = battle.tick - int(e.last_hit)
	var flash := 1.0 if since_hit < 2 * FRAME_STEPS and not art.has("bw_%s_hit" % e.type) else 0.0
	var state := "walk"
	var frame := 0
	if e.bound:
		var t = battle.towers.get(e.guard_tower)
		if t != null:
			var g: Dictionary = t.soldiers[e.guard_num - 1]
			if absf(g.pos.x - e.pos.x) > 2.0:
				a.flip = g.pos.x < e.pos.x
		var af := _attack_frame(e.strike_at, e.last_strike)
		if af >= 0:
			state = "attack"   # zásah (hit) nikdy nepřebije útok
			frame = af
		elif since_hit < 2 * FRAME_STEPS and art.has("bw_%s_hit" % e.type):
			state = "hit"
			frame = since_hit / FRAME_STEPS
		else:
			state = "idle"
			frame = art.frame_at("bw_%s_idle" % e.type, anim_t, 4.0) % 4
	elif since_hit < 2 * FRAME_STEPS and art.has("bw_%s_hit" % e.type):
		flash = 0.35   # za chůze jen lehké zesvětlení, chůze se nepřerušuje
	var flip: bool = a.flip
	if not e.bound:
		var stride: float = {"bandit": 6.5, "wolf": 11.5, "armored": 4.6}.get(e.type, 6.5)
		frame = int(e.progress / stride) % 8
	_draw_unit(a, e.type, state, frame, flip, flash)
	if e.hp < e.max_hp:
		_hp_bar(a, Vector2(0, -60 if e.type == "armored" else (-52 if e.type == "bandit" else -36)), float(e.hp) / e.max_hp, Fig.CIHLOVA, "bw_hp_enemy")


func _draw_guard(a: Actor) -> void:
	var g: Dictionary = a.ref
	var t: Dictionary = a.ref2
	var dir: Vector2 = battle.route.dir_at(t.rally_prog)
	var state := "idle"
	var frame: int = (art.frame_at("bw_guard_idle", anim_t, 4.0) + g.num) % 4
	if g.state == "walk":
		state = "walk"
		if absf(g.target.x - g.pos.x) > 2.0:
			a.flip = g.target.x < g.pos.x
		frame = int(anim_t * 12.0) % 8
	elif g.enemy >= 0:
		var e = battle.enemy_by_id.get(g.enemy)
		if e != null and absf(e.pos.x - g.pos.x) > 2.0:
			a.flip = e.pos.x < g.pos.x
		var af := _attack_frame(g.strike_at, g.last_strike)
		if af >= 0:
			state = "attack"
			frame = af
	elif absf(dir.x) > 0.1:
		a.flip = dir.x > 0.0   # na stanovišti hledí proti příchozím
	_draw_unit(a, "guard", state, frame, a.flip, 0.0)
	if g.hp < g.max_hp:
		_hp_bar(a, Vector2(0, -56), float(g.hp) / g.max_hp, Fig.MODROTISK, "bw_hp_guard")


func _draw_corpse(a: Actor) -> void:
	var c: Dictionary = a.ref
	var k: float = (anim_t - c.t0) * 12.0
	var frame: int = mini(int(k), 5)
	var alpha: float = 1.0 if k < 6.0 else clampf(1.0 - (k - 6.0) / 7.0, 0.0, 1.0)
	a.modulate.a = alpha
	_draw_unit(a, c.unit, "fall", frame, c.flip, 0.0)


func _hp_bar(ci: CanvasItem, p: Vector2, k: float, col: Color, id := "") -> void:
	var track: Texture2D = art.texture("bw_hp_track")
	var fill: Texture2D = art.texture(id) if id != "" else null
	if track != null and fill != null:
		# ukotveno vlevo: plná délka 48 px, výplň se ořízne zprava
		var o := p + Vector2(-24, -3)
		ci.draw_texture(track, o)
		var w := 48.0 * clampf(k, 0.0, 1.0)
		ci.draw_texture_rect_region(fill, Rect2(o, Vector2(w, 6)), Rect2(0, 0, w, 6))
		return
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
				var ap: Vector2 = p.pos + _launch_shift(p, "archer", float(battle.tick - p.fired) / VISUAL_BLEND_STEPS)
				if not art.draw(ci, "bw_arrow", ap, 0, false, Color.WHITE, dir.angle()):
					Fig.arrow(ci, p.pos, dir)
			"magic":
				var mp: Vector2 = p.pos + _launch_shift(p, "mage", float(battle.tick - p.fired) / VISUAL_BLEND_STEPS)
				if not art.draw(ci, "bw_mage_projectile", mp, art.frame_at("bw_mage_projectile", anim_t)):
					Fig.magic(ci, p.pos, anim_t)
			"stone":
				var k := clampf(float(battle.tick - p.fired) / float(p.impact_at - p.fired), 0.0, 1.0)
				var h := sin(k * PI) * 90.0
				var pos: Vector2 = p.pos + Vector2(0, -h)
				if art.has("bw_stone"):
					pos += _launch_shift(p, "catapult", k)
				if not art.draw(ci, "bw_stone", pos):
					Fig.stone(ci, pos, h)


## Obrazový posun střely z pracovního bodu budovy; k = 0 při výstřelu → 1 splynutí se simulací.
func _launch_shift(p: Dictionary, type: String, k: float) -> Vector2:
	if not art.has("bw_%s_t1" % type):
		return Vector2.ZERO
	var wp: Vector2 = WORK_POINT[type]
	if tower_flip.get(p.src, false):
		wp.x = -wp.x
	return (wp - LAUNCH_OFFSET) * (1.0 - clampf(k, 0.0, 1.0))


func _draw_effects(ci: Node2D) -> void:
	var font := ThemeDB.fallback_font
	for e in effects:
		var k: float = (anim_t - e.t0) / e.dur
		match e.kind:
			"stone":
				if not art.draw(ci, "bw_impact", e.pos, int(k * art.frame_count("bw_impact"))):
					Fig.impact(ci, e.pos, k, float(battle.B.towers.catapult.blast_px))
			"magic":
				if not art.draw(ci, "bw_magic_hit", e.pos + Vector2(0, -24), int(k * art.frame_count("bw_magic_hit"))):
					Fig.magic_hit(ci, e.pos, k)
			"build", "dust":
				art.draw(ci, "bw_" + e.kind, e.pos + Vector2(0, -20), int(k * art.frame_count("bw_" + e.kind)))
			"arrow":
				ci.draw_circle(e.pos + Vector2(0, -16), 4.0 * (1.0 - k), Fig.SMETANA)
			"gold", "leak":
				var col := Fig.MED if e.kind == "gold" else Fig.CIHLOVA
				var pos: Vector2 = e.pos + Vector2(-14, -30 * k)
				ci.draw_string_outline(font, pos, e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Fig.INKOUST)
				ci.draw_string(font, pos, e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(col, 1.0 - k * 0.6))
	# motýli: smyčka křídel, poletování zajišťuje jen obraz (žádné kolize)
	for b in butterflies:
		var tt: float = anim_t * 0.6 + float(b.phase)
		var bp: Vector2 = b.pos + Vector2(sin(tt) * 46.0, sin(tt * 1.9) * 18.0)
		var sc := float(b.scale)
		art.draw(ci, "bw_butterfly", bp, art.frame_at("bw_butterfly", anim_t + float(b.phase)), cos(tt) < 0.0, Color.WHITE, 0.0, Vector2(sc, sc))


func _range_circle(ci: Node2D, c: Vector2, r: float, col: Color) -> void:
	if art.has("bw_range"):
		# kruh 624 px má poloměr 309 → měřítko r/309; čistě obrazový, neodchytává klik
		var sc := r / 309.0
		art.draw(ci, "bw_range", c, 0, false, Color(col.r * 1.2, col.g * 1.2, col.b * 1.2, 1.0), 0.0, Vector2(sc, sc))
		return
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
