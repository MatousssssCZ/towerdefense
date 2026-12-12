extends Node2D
## Hlavní herní logika M1: mapa, vlny, ekonomika, stavba, Ohnivý úder, vstup myší.
## Celá simulace běží přes tick(dt): pauza = tick se nevolá, 2× = dvojnásobné dt.
## Díky tomu lze hru testovat bez okna (tools/rules_test.gd, tools/autoplay.gd).

const Cfg = preload("res://scripts/config.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Building = preload("res://scripts/building.gd")
const Effect = preload("res://scripts/effect.gd")
const Hud = preload("res://scripts/hud.gd")

signal changed

enum Phase { MENU, PLAY, WON, LOST }

var B: Dictionary
var M: Dictionary
var phase: int = Phase.MENU
var difficulty := "normalni"
var gold := 0
var lives := 0
var wave_index := 0          # počet spuštěných vln
var wave_active := false
var wave_time := 0.0
var spawn_events: Array = []
var paused := false
var speed := 1
var fire_strike_ready := false
var battle_time := 0.0

var enemies: Array = []
var buildings: Dictionary = {}   # index místa -> budova
var projectiles: Array = []
var effects: Array = []

var path_pts := PackedVector2Array()
var path_cum: Array = []
var path_len := 0.0
var sites: Array = []
var site_names: Array = []
var site_radius := 26.0
var path_width := 46.0
var gate_pos := Vector2.ZERO

var contact_distance := 20.0
var soldier_engage_radius := 60.0

# Ovládání
var selected_site := -1
var mode := ""               # "", "fire", "rally"
var preview_center := Vector2.ZERO
var preview_range := 0.0
var hover_site := -1
var mouse_pos := Vector2.ZERO

var stats: Dictionary = {}
var hud
var world: Node2D
var overlay: Node2D
var _decor: Array = []


func _ready() -> void:
	B = Cfg.balance()
	M = Cfg.map()
	contact_distance = float(B["tuning"]["contact_distance"])
	soldier_engage_radius = float(B["tuning"]["soldier_engage_radius"])
	_load_map()
	_make_decor()
	world = Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	add_child(world)
	overlay = Node2D.new()
	overlay.name = "Overlay"
	add_child(overlay)
	overlay.draw.connect(_draw_overlay)
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	reset_to_menu()


func _load_map() -> void:
	for p in M["path"]:
		path_pts.append(Vector2(p[0], p[1]))
	path_cum = [0.0]
	for i in range(1, path_pts.size()):
		path_cum.append(path_cum[i - 1] + path_pts[i - 1].distance_to(path_pts[i]))
	path_len = path_cum[path_cum.size() - 1]
	for s in M["sites"]:
		sites.append(Vector2(s["pos"][0], s["pos"][1]))
		site_names.append(s["name"])
	site_radius = float(M.get("site_radius", 26))
	path_width = float(M.get("path_width", 46))
	gate_pos = path_pts[path_pts.size() - 1]


# ---------------------------------------------------------------- geometrie

func pos_at(d: float) -> Vector2:
	d = clampf(d, 0.0, path_len)
	for i in range(1, path_pts.size()):
		if d <= path_cum[i]:
			var seg: float = path_cum[i] - path_cum[i - 1]
			var k: float = 0.0 if seg <= 0.0 else (d - path_cum[i - 1]) / seg
			return path_pts[i - 1].lerp(path_pts[i], k)
	return path_pts[path_pts.size() - 1]


## Kolmice na cestu (vyhlazená přes ±10 px, aby v zatáčkách neskákala).
func normal_at(d: float) -> Vector2:
	var dir := pos_at(d + 10.0) - pos_at(d - 10.0)
	if dir.length() < 0.001:
		return Vector2.ZERO
	return dir.normalized().orthogonal()


func closest_on_path(p: Vector2) -> Vector2:
	var best := path_pts[0]
	var bd := INF
	for i in range(1, path_pts.size()):
		var c := Geometry2D.get_closest_point_to_segment(p, path_pts[i - 1], path_pts[i])
		var d := c.distance_to(p)
		if d < bd:
			bd = d
			best = c
	return best


func dist_to_path(p: Vector2) -> float:
	return p.distance_to(closest_on_path(p))


func site_at(p: Vector2) -> int:
	for i in sites.size():
		if p.distance_to(sites[i]) <= site_radius + 4.0:
			return i
	return -1


# ---------------------------------------------------------------- průběh hry

func reset_to_menu() -> void:
	_clear_world()
	phase = Phase.MENU
	paused = false
	speed = 1
	mode = ""
	selected_site = -1
	hud.show_difficulty_select()
	changed.emit()


func start_game(diff: String) -> void:
	_clear_world()
	difficulty = diff
	gold = int(B["starting_gold"])
	lives = int(B["lives"])
	wave_index = 0
	wave_active = false
	wave_time = 0.0
	spawn_events = []
	paused = false
	speed = 1
	fire_strike_ready = false
	battle_time = 0.0
	mode = ""
	selected_site = -1
	stats = {
		"kills": 0, "leaked": 0, "gold_kills": 0, "gold_waves": 0,
		"spent": 0, "refunded": 0, "waves": [], "first_leak": "", "log": [],
	}
	phase = Phase.PLAY
	hud.on_game_started()
	changed.emit()


func _clear_world() -> void:
	for c in world.get_children():
		c.queue_free()
	enemies.clear()
	buildings.clear()
	projectiles.clear()
	effects.clear()
	spawn_events.clear()
	wave_active = false


func diff_cfg() -> Dictionary:
	return B["difficulty"][difficulty]


func total_waves() -> int:
	return B["waves"].size()


func next_wave_preview() -> String:
	if wave_index >= total_waves():
		return ""
	return Cfg.wave_preview(B["waves"][wave_index])


func can_start_wave() -> bool:
	return phase == Phase.PLAY and not wave_active and wave_index < total_waves()


func start_wave() -> bool:
	if not can_start_wave():
		return false
	var w: Array = B["waves"][wave_index]
	wave_index += 1
	spawn_events = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + wave_index   # stejná vlna = stejné rozestavění (opakovatelné testy)
	var t := 0.0
	for gi in w.size():
		var g: Array = w[gi]
		if gi > 0:
			t += float(B["group_gap"])
		var n := int(g[0])
		var iv := float(g[2])
		# Hlouček: pack nepřátel vyběhne naráz vedle sebe, další hlouček po iv × pack.
		var pack := maxi(1, int(g[3]) if g.size() > 3 else int(B["tuning"].get("pack_size", 1)))
		var k := 0
		while k < n:
			if k > 0:
				t += iv * pack
			var m := mini(pack, n - k)
			for j in m:
				var slot := 0.0 if m == 1 else lerpf(-1.0, 1.0, float(j) / float(m - 1))
				if m == 1:
					slot = rng.randf_range(-0.6, 0.6)
				var lane := clampf(slot + rng.randf_range(-0.2, 0.2), -1.0, 1.0)
				spawn_events.append([t, String(g[1]), lane, rng.randf_range(0.0, 14.0)])
			k += m
	wave_active = true
	wave_time = 0.0
	fire_strike_ready = true   # jednou za vlnu, nehromadí se
	stats["waves"].append({"wave": wave_index, "gold_before": gold, "time": 0.0, "leaks": 0})
	hud.hide_help()
	changed.emit()
	return true


func _process(delta: float) -> void:
	if phase == Phase.PLAY and not paused:
		tick(delta * speed)
	mouse_pos = get_global_mouse_position()
	queue_redraw()
	overlay.queue_redraw()


func tick(dt: float) -> void:
	if phase != Phase.PLAY:
		return
	if wave_active:
		battle_time += dt
		wave_time += dt
		stats["waves"][stats["waves"].size() - 1]["time"] += dt
		while spawn_events.size() > 0 and spawn_events[0][0] <= wave_time:
			var ev: Array = spawn_events.pop_front()
			_spawn(ev[1], ev[2], ev[3])
	for b in buildings.values():
		b.update(dt)
	for e in enemies.duplicate():
		if not e.dead and phase == Phase.PLAY:
			e.update(dt)
	for p in projectiles.duplicate():
		p.update(dt)
	for f in effects.duplicate():
		f.update(dt)
	if phase == Phase.PLAY and wave_active and spawn_events.is_empty() and enemies.is_empty():
		_wave_done()


## lane: -1..1 = posun napříč cestou; behind: o kolik px začne za startem (rozházení hloučku).
func _spawn(id: String, lane := 0.0, behind := 0.0) -> void:
	var e = Enemy.new()
	e.setup(self, id, diff_cfg())
	var half := path_width / 2.0 * float(B["tuning"].get("lane_spread", 0.75))
	e.lane = lane * maxf(0.0, half - e.radius * 0.3)
	e.progress = -behind
	e.position = pos_at(0.0) + normal_at(0.0) * e.lane
	world.add_child(e)
	enemies.append(e)


func _remove_enemy(e) -> void:
	enemies.erase(e)
	if e.blocker != null and is_instance_valid(e.blocker):
		e.blocker.target = null
	e.blocker = null
	e.queue_free()


func enemy_killed(e) -> void:
	if not enemies.has(e):
		return
	gold += e.gold
	stats["kills"] += 1
	stats["gold_kills"] += e.gold
	add_effect("text", e.position, 0.0, Color(1, 0.85, 0.2), 0.7, "+%d" % e.gold)
	_remove_enemy(e)
	changed.emit()


func enemy_leaked(e) -> void:
	if not enemies.has(e):
		return
	e.dead = true
	lives -= e.leak
	stats["leaked"] += 1
	if stats["waves"].size() > 0:
		stats["waves"][stats["waves"].size() - 1]["leaks"] += 1
	if stats["first_leak"] == "":
		stats["first_leak"] = "vlna %d, %s, čas boje %s" % [wave_index, Cfg.ENEMY_NAMES[e.kind], Cfg.time_str(battle_time)]
	_remove_enemy(e)
	hud.toast("%s pronikl k bráně! -%d %s" % [Cfg.ENEMY_NAMES[e.kind], e.leak, "život" if e.leak == 1 else "životy"])
	if lives <= 0:
		lives = 0
		_end(Phase.LOST)
	changed.emit()


func _wave_done() -> void:
	wave_active = false
	fire_strike_ready = false
	var r := int(B["wave_reward"])
	gold += r
	stats["gold_waves"] += r
	hud.toast("Vlna %d odražena! +%d zl" % [wave_index, r])
	if wave_index >= total_waves() and lives > 0:
		_end(Phase.WON)
	changed.emit()


func _end(p: int) -> void:
	phase = p
	mode = ""
	selected_site = -1
	hud.close_menu()
	hud.show_end(p == Phase.WON, summary_text(p == Phase.WON))


func summary_text(won: bool) -> String:
	var L: Array = []
	L.append("Obtížnost: %s" % Cfg.DIFF_NAMES[difficulty])
	L.append("Zbývající životy: %d / %d" % [lives, int(B["lives"])])
	L.append("Odehrané vlny: %d / %d" % [wave_index, total_waves()])
	L.append("Doba boje (při 1×): %s" % Cfg.time_str(battle_time))
	L.append("Zabito: %d, proniklo k bráně: %d" % [stats["kills"], stats["leaked"]])
	L.append("První únik: %s" % (stats["first_leak"] if stats["first_leak"] != "" else "žádný"))
	L.append("Zlato teď: %d (ze zabití %d, za vlny %d, utraceno %d, z prodeje %d)" % [gold, stats["gold_kills"], stats["gold_waves"], stats["spent"], stats["refunded"]])
	var gw: Array = []
	for w in stats["waves"]:
		gw.append("V%d: %d" % [w["wave"], w["gold_before"]])
	L.append("Zlato před vlnami: " + (", ".join(gw) if gw.size() > 0 else "–"))
	var log: Array = stats["log"]
	if log.size() > 0:
		var shown: Array = log.slice(maxi(0, log.size() - 10))
		L.append("Nákupy a prodeje:\n  " + "\n  ".join(shown))
	L.append("")
	if won:
		L.append("Jakou sestavu zkusíš příště?")
	else:
		L.append("Co konkrétně příště změníš?")
	return "\n".join(L)


# ---------------------------------------------------------------- stavba

func can_afford(type: String) -> bool:
	return gold >= int(B["buildings"][type]["cost"])


func build(site: int, type: String) -> bool:
	if phase != Phase.PLAY or site < 0 or site >= sites.size() or buildings.has(site):
		return false
	if not B["buildings"].has(type):
		return false
	var cost := int(B["buildings"][type]["cost"])
	if gold < cost:
		hud.toast("Nedostatek zlata (chybí %d zl)" % (cost - gold))
		return false
	gold -= cost
	stats["spent"] += cost
	var b = Building.new()
	b.setup(self, site, type)
	world.add_child(b)
	buildings[site] = b
	stats["log"].append("před vlnou %d: koupeno %s (%d zl), %s" % [wave_index + (0 if wave_active else 1), Cfg.NAMES[type], cost, site_names[site]])
	changed.emit()
	return true


## Prodá budovu. Vrací vrácené zlato, nebo -1.
func sell(site: int) -> int:
	if phase != Phase.PLAY or not buildings.has(site):
		return -1
	var b = buildings[site]
	var v: int = b.sell_value()
	gold += v
	stats["refunded"] += v
	stats["log"].append("vlna %d: prodáno %s za %d zl" % [wave_index, Cfg.NAMES[b.type], v])
	b.remove()
	buildings.erase(site)
	b.queue_free()
	if selected_site == site:
		selected_site = -1
	changed.emit()
	return v


func set_rally(site: int, p: Vector2) -> bool:
	if not buildings.has(site) or buildings[site].type != "kasarna":
		return false
	var b = buildings[site]
	var actual: Vector2 = b.set_rally(p)
	if actual.distance_to(p) > 1.0:
		hud.toast("Vlajka je na hranici dosahu kasáren")
	return true


func toggle_targeting(site: int) -> void:
	if not buildings.has(site):
		return
	var b = buildings[site]
	b.targeting = "strongest" if b.targeting == "first" else "first"
	changed.emit()


func pick_target(p: Vector2, r: float, how: String):
	var best = null
	var bv := -INF
	for e in enemies:
		if e.dead or e.position.distance_to(p) > r:
			continue
		var v: float = e.progress
		if how == "strongest":
			v = e.max_hp * 100000.0 + e.progress
		if v > bv:
			bv = v
			best = e
	return best


func explode(p: Vector2, r: float, dmg: float) -> void:
	for e in enemies.duplicate():
		if not e.dead and e.position.distance_to(p) <= r:
			e.take_damage(dmg)
	add_effect("blast", p, r, Color(1.0, 0.6, 0.2), 0.35)


func use_fire_strike(p: Vector2) -> bool:
	if phase != Phase.PLAY or not fire_strike_ready:
		return false
	if dist_to_path(p) > float(B["tuning"]["fire_strike_path_tolerance"]):
		hud.toast("Ohnivý úder musí mířit na cestu")
		return false
	fire_strike_ready = false
	var fs: Dictionary = B["fire_strike"]
	var r := float(fs["radius"])
	for e in enemies.duplicate():
		if not e.dead and e.position.distance_to(p) <= r:
			e.take_damage(float(fs["damage"]))
	add_effect("blast", p, r, Color(1.0, 0.3, 0.05), 0.6)
	changed.emit()
	return true


func add_projectile(p) -> void:
	world.add_child(p)
	projectiles.append(p)


func remove_projectile(p) -> void:
	projectiles.erase(p)
	p.queue_free()


func add_effect(kind: String, p: Vector2, r: float, col: Color, life: float, text := "") -> void:
	var f = Effect.new()
	f.game = self
	f.kind = kind
	f.position = p
	f.radius = r
	f.color = col
	f.life = life
	f.text = text
	world.add_child(f)
	effects.append(f)


func remove_effect(f) -> void:
	effects.erase(f)
	f.queue_free()


func set_paused(v: bool) -> void:
	paused = v
	changed.emit()


func toggle_speed() -> void:
	speed = 2 if speed == 1 else 1
	changed.emit()


func set_preview(center: Vector2, r: float) -> void:
	preview_center = center
	preview_range = r


func clear_preview() -> void:
	preview_range = 0.0


# ---------------------------------------------------------------- vstup

func select_site(s: int) -> void:
	selected_site = s
	mode = ""
	if s >= 0:
		hud.open_site_menu(s)
	else:
		hud.close_menu()


func enter_mode(m: String) -> void:
	if m == "fire" and not fire_strike_ready:
		return
	mode = m
	hud.close_menu()
	if m == "fire":
		selected_site = -1
	changed.emit()


func cancel() -> void:
	mode = ""
	select_site(-1)
	clear_preview()
	changed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if phase != Phase.PLAY:
		return
	if event is InputEventMouseMotion:
		hover_site = site_at(get_global_mouse_position())
	elif event is InputEventMouseButton and event.pressed:
		var p := get_global_mouse_position()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			cancel()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_left_click(p)
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				set_paused(not paused)
			KEY_ESCAPE:
				cancel()
			KEY_F:
				if mode == "fire":
					cancel()
				else:
					enter_mode("fire")
			KEY_TAB:
				toggle_speed()
			KEY_ENTER, KEY_KP_ENTER:
				start_wave()


func _left_click(p: Vector2) -> void:
	if mode == "fire":
		if use_fire_strike(p):
			mode = ""
		return
	if mode == "rally":
		set_rally(selected_site, p)
		mode = ""
		select_site(selected_site)
		return
	# Klik na vlajku kasáren rovnou zapne přesun.
	for s in buildings:
		var b = buildings[s]
		if b.type == "kasarna" and p.distance_to(b.rally + Vector2(6, -18)) <= 16.0:
			selected_site = s
			enter_mode("rally")
			return
	var si := site_at(p)
	if si >= 0:
		select_site(si)
	else:
		cancel()


# ---------------------------------------------------------------- kreslení

func _make_decor() -> void:
	pass   # Pozadí mapy je obrázek (data/map.json → background). Bez něj se kreslí zástupná cesta.


func _draw() -> void:
	var bg: Texture2D = Cfg.tex(String(M.get("background", "")))
	if bg != null:
		draw_texture_rect(bg, Rect2(0, 0, 1280, 720), false)
	else:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.32, 0.46, 0.24))
		draw_polyline(path_pts, Color(0.42, 0.32, 0.2), path_width + 6, true)
		for p in path_pts:
			draw_circle(p, (path_width + 6) / 2, Color(0.42, 0.32, 0.2))
		draw_polyline(path_pts, Color(0.72, 0.6, 0.4), path_width, true)
		for p in path_pts:
			draw_circle(p, path_width / 2, Color(0.72, 0.6, 0.4))
	# stavební místa
	for i in sites.size():
		var c: Vector2 = sites[i]
		if not buildings.has(i) and not bool(M.get("sites_in_background", false)):
			var t: Texture2D = Cfg.tex("res://assets/sprites/misto_%d.png" % (i % 4 + 1))
			if t != null:
				var w := site_radius * 2.8
				var h := w * t.get_height() / t.get_width()
				draw_texture_rect(t, Rect2(c.x - w / 2, c.y - h / 2, w, h), false)
			else:
				draw_circle(c, site_radius, Color(0.5, 0.46, 0.4))
		if i == hover_site and phase == Phase.PLAY:
			_ellipse(c, Color(1, 1, 1, 0.8), 2.0, 4.0)
		if i == selected_site:
			_ellipse(c, Color(1, 0.9, 0.2), 3.0, 7.0)


func _ellipse(c: Vector2, col: Color, width: float, grow: float) -> void:
	var pts := PackedVector2Array()
	var rx := site_radius * 1.45 + grow
	var ry := site_radius * 0.6 + grow
	for k in 41:
		var a := TAU * k / 40.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, width, true)


func _draw_overlay() -> void:
	if phase != Phase.PLAY:
		return
	if preview_range > 0.0:
		_range_circle(preview_center, preview_range, Color(1, 1, 1))
	if selected_site >= 0 and buildings.has(selected_site):
		var b = buildings[selected_site]
		_range_circle(b.position, b.range_radius(), Color(1, 0.9, 0.3))
	elif hover_site >= 0 and buildings.has(hover_site):
		var b = buildings[hover_site]
		_range_circle(b.position, b.range_radius(), Color(1, 1, 1))
	if mode == "fire":
		var r := float(B["fire_strike"]["radius"])
		var ok := dist_to_path(mouse_pos) <= float(B["tuning"]["fire_strike_path_tolerance"])
		var col := Color(1, 0.35, 0.1) if ok else Color(0.6, 0.6, 0.6)
		overlay.draw_circle(mouse_pos, r, Color(col, 0.25))
		overlay.draw_arc(mouse_pos, r, 0, TAU, 48, col, 2.5)
	elif mode == "rally" and buildings.has(selected_site):
		var b = buildings[selected_site]
		var p: Vector2 = b.position + (mouse_pos - b.position).limit_length(b.range_radius())
		overlay.draw_line(p, p + Vector2(0, -24), Color(0.35, 0.25, 0.15), 2.0)
		overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -24), p + Vector2(14, -19), p + Vector2(0, -14)]), Color(0.2, 0.4, 0.95, 0.7))
		overlay.draw_arc(p, soldier_engage_radius, 0, TAU, 32, Color(0.4, 0.6, 1.0, 0.6), 1.5)


func _range_circle(c: Vector2, r: float, col: Color) -> void:
	overlay.draw_circle(c, r, Color(col, 0.08))
	overlay.draw_arc(c, r, 0, TAU, 64, Color(col, 0.6), 2.0)
