extends SceneTree

const Cfg = preload("res://scripts/config.gd")
## Kontroly pravidel M1 bez okna.
## Spuštění: godot --headless --path . -s tools/rules_test.gd

var game
var passed := 0
var failed := 0
const DT := 1.0 / 60.0


func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
		print("  OK   ", name)
	else:
		failed += 1
		print("  CHYBA ", name)


func run(sec: float) -> void:
	var n := int(ceil(sec / DT))
	for i in n:
		game.tick(DT)


func fresh(diff := "normalni") -> void:
	game.start_game(diff)
	game.hud.hide_help()


func spawn_at(id: String, progress: float):
	game._spawn(id)
	var e = game.enemies[game.enemies.size() - 1]
	e.progress = progress
	e.position = game.pos_at(progress)
	return e


func progress_near(p: Vector2) -> float:
	# vzdálenost po cestě k nejbližšímu bodu
	var best := 0.0
	var bd := INF
	var d := 0.0
	while d <= game.path_len:
		var dist: float = game.pos_at(d).distance_to(p)
		if dist < bd:
			bd = dist
			best = d
		d += 2.0
	return best


var _started := false


func _initialize() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _run() -> void:
	var B: Dictionary = game.B
	print("Kontroly pravidel M1")

	# --- mapa
	check(game.sites.size() == Cfg.map()["sites"].size() and game.sites.size() >= 6, "mapa načte všechna stavební místa (%d)" % game.sites.size())
	var r_s := float(B["buildings"]["strelecka"]["range"])
	var reach := true
	for s in game.sites:
		if game.dist_to_path(s) > r_s:
			reach = false
	check(reach, "z každého místa dosáhne střelecká věž na cestu")
	var ok_sites := true
	for s in game.sites:
		if game.dist_to_path(s) < game.path_width / 2 + 8:
			ok_sites = false
	check(ok_sites, "žádné stavební místo neleží na cestě")

	# --- start
	check(game.phase == game.Phase.MENU, "před hrou je výběr obtížnosti")
	fresh()
	check(game.gold == int(B["starting_gold"]) and game.lives == int(B["lives"]), "start: 160 zlata a 20 životů")
	check(Cfg_preview(B["waves"][1]) == game.B["waves"][1].size(), "data vln načtena")
	check(game.next_wave_preview() == "12× Ork", "náhled vlny 1 odpovídá datům")

	# --- stavba
	check(game.build(0, "strelecka") and game.gold == 160 - 65, "stavba střelecké věže odečte 65 zl")
	check(not game.build(0, "magicka") and game.gold == 95, "obsazené místo nejde zastavět podruhé")
	check(not game.build(1, "dilna") and game.gold == 95, "bez dost zlata nejde stavět")
	check(game.sell(0) == 65 and game.gold == 160 and not game.buildings.has(0), "nepoužitá budova vrátí vše a uvolní místo")

	# --- použitá budova vrací 70 %
	fresh()
	game.build(4, "strelecka")
	var e = spawn_at("ork", progress_near(game.sites[4]))
	run(0.1)
	check(game.buildings[4].used, "věž, která vystřelila, je použitá")
	var g0: int = game.gold
	var v: int = game.sell(4)
	check(v == int(floor(65 * 0.7)) and game.gold == g0 + v, "použitá věž vrátí 70 % investice (45 zl)")

	# --- odměna za zabití jen jednou
	fresh()
	e = spawn_at("ork", 300)
	var g1: int = game.gold
	e.take_damage(1000)
	e.take_damage(1000)
	check(game.gold == g1 + 5 and game.stats["kills"] == 1, "odměna za zabití se připíše jednou")

	# --- únik podle typu
	fresh()
	var obr = spawn_at("obr", game.path_len - 1.0)
	run(0.2)
	check(game.lives == 17, "únik obra vezme 3 životy")
	spawn_at("bezec", game.path_len - 1.0)
	run(0.2)
	check(game.lives == 16, "únik běžce vezme 1 život")

	# --- vlna: počty, pořadí, odměna, nejde spustit dvakrát
	fresh()
	check(game.start_wave(), "vlnu 1 jde spustit")
	check(not game.start_wave(), "další vlnu nejde spustit, dokud běží současná")
	check(game.spawn_events.size() == 12, "vlna 1 má 12 nepřátel")
	fresh()
	game.wave_index = 1
	game.start_wave()
	var ev: Array = game.spawn_events
	var pk := int(B["tuning"]["pack_size"])
	var gap_ok: bool = ev.size() == 20 and is_equal_approx(ev[pk][0] - ev[0][0], 2.0 * pk) and is_equal_approx(ev[1][0], ev[0][0])
	check(gap_ok, "vlna 2: 6 + 14 orků, hloučky po %d naráz, mezi hloučky 2 s × %d" % [pk, pk])
	var last_g1: float = ev[5][0]
	check(is_equal_approx(ev[6][0] - last_g1, 4.0), "mezi skupinami 4 s")
	var lanes := {}
	for i in pk:
		lanes[snappedf(ev[i][2], 0.01)] = true
	check(lanes.size() == pk, "nepřátelé v hloučku běží vedle sebe (různé pruhy)")
	fresh()
	game.wave_index = 2
	game.start_wave()
	var order_ok := true
	for i in game.spawn_events.size():
		var want := "ork" if i < 12 else "bezec"
		if game.spawn_events[i][1] != want:
			order_ok = false
	check(order_ok, "vlna 3: pořadí skupin odpovídá náhledu (orci, pak běžci)")
	fresh()
	game.start_wave()
	game.spawn_events.clear()
	var g2: int = game.gold
	run(0.1)
	check(not game.wave_active and game.gold == g2 + 35, "dokončená vlna dá +35 zl")
	run(1.0)
	check(game.gold == g2 + 35, "odměna za vlnu se nepřipíše podruhé")

	# --- pauza a 2×
	fresh()
	game.start_wave()
	run(0.05)
	e = game.enemies[0]
	var p0: float = e.progress
	game.set_paused(true)
	for i in 30:
		game._process(DT)
	check(is_equal_approx(e.progress, p0), "v pauze boj stojí")
	check(game.build(5, "strelecka"), "v pauze lze stavět")
	check(game.sell(5) == 65, "v pauze lze prodávat")
	game.set_paused(false)
	game._process(DT)
	var d1: float = e.progress - p0
	game.toggle_speed()
	var p1: float = e.progress
	game._process(DT)
	check(is_equal_approx(e.progress - p1, 2.0 * d1), "při 2× se pohyb zrychlí dvakrát")
	game.toggle_speed()

	# --- Ohnivý úder
	fresh()
	check(not game.use_fire_strike(game.pos_at(300)), "úder nejde před první vlnou")
	game.start_wave()
	game.spawn_events.clear()
	e = spawn_at("ork", 400)
	var e2 = spawn_at("ork", 900)
	check(not game.use_fire_strike(Vector2(640, 285)), "úder mimo cestu nejde")
	check(game.use_fire_strike(e.position), "úder na cestu jde")
	check(is_equal_approx(e.hp, 45.0 - 48.0) or e.dead, "úder zasáhne nepřítele v okruhu")
	check(e2.hp == e2.max_hp, "úder nezasáhne nepřítele mimo okruh")
	check(not game.use_fire_strike(e2.position), "úder nejvýš jednou za vlnu")
	game.enemies.clear()
	run(0.1)
	check(not game.fire_strike_ready, "nepoužitý úder se nehromadí do další vlny")

	# --- obtížnosti
	for d in ["lehka", "normalni", "tezka"]:
		fresh(d)
		var x = spawn_at("ork", 100)
		var dc: Dictionary = B["difficulty"][d]
		check(is_equal_approx(x.max_hp, 45.0 * float(dc["hp"])) and is_equal_approx(x.damage, 5.0 * float(dc["damage"])), "obtížnost %s: HP i poškození vojákům podle dat" % d)

	# --- kasárna
	fresh()
	game.gold = 1000
	game.build(5, "kasarna")
	var k = game.buildings[5]
	check(k.soldiers.size() == 3, "kasárna mají 3 vojáky")
	run(3.0)
	var rp: float = progress_near(k.rally)
	var foes: Array = []
	for i in 5:
		foes.append(spawn_at("ork", rp - 20.0 - i * 4.0))
	run(0.3)
	var blocked := 0
	for f in foes:
		if f.is_blocked():
			blocked += 1
	check(blocked == 3, "3 vojáci zadrží 3 nepřátele, další 2 projdou")
	run(2.0)
	var passed_by := 0
	for f in foes:
		if not f.is_blocked() and f.progress > rp + 30.0:
			passed_by += 1
	check(passed_by == 2, "nezadržení nepřátelé pokračují k bráně")
	check(k.used, "blokování se počítá jako použití")
	# vlajka
	game.set_rally(5, k.position + Vector2(500, 0))
	check(k.rally.distance_to(k.position) <= float(B["buildings"]["kasarna"]["rally_range"]) + 0.01, "vlajka mimo dosah se posune na hranici dosahu")
	var still_blocked := 0
	for f in foes:
		if is_instance_valid(f) and not f.dead and f.is_blocked():
			still_blocked += 1
	check(still_blocked == 0, "po přesunu vlajky vojáci pustí cíle a jdou k vlajce")
	# smrt a návrat
	var so = k.soldiers[0]
	so.take_damage(1000)
	check(not so.alive, "voják padne")
	run(float(B["buildings"]["kasarna"]["respawn"]) - 0.5)
	check(not so.alive, "padlý voják ještě nevstal před uplynutím prodlevy")
	game.set_rally(5, k.default_rally() + Vector2(-30, 0))
	run(1.0)
	check(so.alive, "padlý voják vstal po prodlevě 9 s")
	run(4.0)
	check(so.position.distance_to(so.home()) < 2.0, "vstalý voják dojde na aktuální místo vlajky")
	# regenerace
	so.hp = 10.0
	run(float(B["buildings"]["kasarna"]["regen_delay"]) + 2.0)
	check(so.hp > 10.0, "živý voják mimo boj regeneruje")
	# prodej při střetu
	for x in game.enemies.duplicate():
		game._remove_enemy(x)
	var f2 = spawn_at("ork", progress_near(k.rally) - 10.0)
	run(0.5)
	check(f2.is_blocked(), "nepřítel je zadržen")
	game.sell(5)
	check(not f2.is_blocked(), "prodej kasáren uvolní zadržené nepřátele")
	var p_before: float = f2.progress
	run(0.5)
	check(f2.progress > p_before, "uvolněný nepřítel jde dál")

	# --- cílení
	fresh()
	game.gold = 1000
	game.build(4, "magicka")
	var pc: float = progress_near(game.sites[4])
	var weak = spawn_at("bezec", pc + 30.0)
	var strong = spawn_at("obr", pc - 20.0)
	check(game.pick_target(game.sites[4], 136, "first") == weak, "výchozí cíl: nejblíž bráně")
	game.toggle_targeting(4)
	check(game.pick_target(game.sites[4], 136, game.buildings[4].targeting) == strong, "volitelný cíl: nejsilnější (max HP)")

	# --- výhra, prohra, restart
	fresh()
	game.wave_index = 7
	game.start_wave()
	game.spawn_events.clear()
	run(0.1)
	check(game.phase == game.Phase.WON, "výhra po osmé vlně")
	fresh()
	game.lives = 1
	spawn_at("ork", game.path_len - 1.0)
	run(0.1)
	check(game.phase == game.Phase.LOST and game.lives == 0, "prohra při nule životů")
	check(not game.build(0, "strelecka"), "po prohře nejde stavět")
	fresh("tezka")
	check(game.phase == game.Phase.PLAY and game.gold == 160 and game.lives == 20 and game.buildings.is_empty() and game.enemies.is_empty() and game.difficulty == "tezka", "restart s jinou obtížností začne novou partii")

	print("\nVýsledek: %d OK, %d chyb" % [passed, failed])
	game.queue_free()
	quit(1 if failed > 0 else 0)


func Cfg_preview(w: Array) -> int:
	return w.size()
