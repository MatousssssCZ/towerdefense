extends SceneTree
## Automatické přejímací testy T01–T16 (manuál s. 13 a qa/Doplnky.md).
## godot --headless --path . --script res://tests/acceptance.gd
## Výsledky zapíše do user://reports/Testy_auto.csv a vrací nenulový kód při selhání.
## Volba -- --write-qa zapíše i kopii do res://qa/Testy.csv (vývojová verze).

const Data = preload("res://scripts/core/data.gd")
const Battle = preload("res://scripts/core/battle.gd")
const Recorder = preload("res://scripts/measure/recorder.gd")
const Report = preload("res://scripts/measure/report.gd")
const Strategy = preload("res://scripts/measure/strategy.gd")
const Version = preload("res://scripts/core/version.gd")

var D
var started := false
var rows: Array = []      # [test, scénář, varianta, stav, skutečnost, chyba]
var failures := 0
var cur_notes: PackedStringArray = []
var cur_errs: PackedStringArray = []
var main


func _process(_d: float) -> bool:
	if started:
		return false
	started = true
	_run()
	return false


func check(ok: bool, msg: String) -> void:
	if ok:
		cur_notes.append(msg)
	else:
		cur_errs.append(msg)


func record(test: String, scen: String, variant: String) -> void:
	var ok := cur_errs.is_empty()
	if not ok:
		failures += 1
	rows.append([test, scen, variant, "splněno (automaticky)" if ok else "nesplněno", "; ".join(cur_notes), "; ".join(cur_errs)])
	print("%s %-4s %s %s" % ["OK  " if ok else "CHYBA", test, variant, ("" if ok else " | " + "; ".join(cur_errs))])
	cur_notes = []
	cur_errs = []


func nb(diff := "normal", src := "original"):
	return D.create_battle(diff, src)


func run_wave(b, max_steps := 40000) -> void:
	var n := 0
	while b.phase == "wave" and n < max_steps:
		b.step()
		n += 1


func state_sig(b) -> String:
	var t := []
	for tid in b.towers:
		var x: Dictionary = b.towers[tid]
		t.append([tid, x.slot, x.type, x.level, x.invested, x.priority, x.rally, x.rally_prog])
	var sl := []
	for s in b.slots:
		sl.append(s.tower_id)
	return JSON.stringify([b.gold, b.lives, b.phase, b.paused, b.wave, b.tick, t, sl, b.enemies.size(), b.projectiles.size()])


func _run() -> void:
	D = Data.new()
	if not D.load_main():
		printerr(D.errors)
		quit(2)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	t01()
	t02()
	t03()
	t04()
	await t05()
	await t06()
	t07()
	await t08()
	t09()
	t10()
	t11()
	t12()
	await t13()
	t14()
	await t15()
	t16()
	_write()
	print("Selhání: ", failures)
	quit(1 if failures > 0 else 0)


# ---------------------------------------------------------------- T01–T08

func t01() -> void:
	var b = nb()
	var empty := true
	for s in b.slots:
		empty = empty and s.tower_id < 0
	check(b.slots.size() == 6 and empty, "6 prázdných míst")
	check(b.gold == 300 and b.lives == 20, "300 zl., 20 životů")
	for i in 600:
		b.step()
	check(b.enemies.is_empty() and b.tick == 0, "v přípravě žádný samovolný příchod (600 kroků)")
	var r1: Dictionary = b.start_wave()
	var r2: Dictionary = b.start_wave()
	check(r1.ok and not r2.ok, "druhý start odmítnut: " + r2.reason)
	run_wave(b)
	check(b.wave == 1, "proběhla jediná vlna")
	# dvojklik přes UI
	main.difficulty = "normal"
	main.hp_source = "original"
	main.start_game()
	main.cmd_start_wave()
	main.cmd_start_wave()
	var mb = main.battle
	check(mb.schedule.size() == 6 and mb.wave == 1, "dvojklik v UI: 1 vlna, 6 plánovaných příchodů")
	record("T01", "Nová hra", "normální")


func t02() -> void:
	var b = nb()
	b.build(0, "archer")
	b.upgrade(0)
	check(b.gold == 140, "střelec I+II stojí 160, zůstatek %d" % b.gold)
	var r: Dictionary = b.sell(0)
	check(r.ok and b.gold == 252, "prodej vrátil 112, stav %d" % b.gold)
	var r2: Dictionary = b.sell(0)
	check(not r2.ok and b.gold == 252, "druhý prodej nic nepřidá (%s)" % r2.reason)
	check(b.refund_for(300) == 210, "70 %% z 300 = %d" % b.refund_for(300))
	record("T02", "Transakce", "normální")


func _first_hit_on_armored(type: String) -> int:
	var b = nb()
	b.build(0, type)
	b.phase = "wave"
	b.wave = 1
	var e = b.debug_spawn("armored", 200.0)
	b.enemies.erase(e)       # nepřítel stojí (nehýbe se), nezabíjí ho nic jiného
	b.enemies.append(e)
	e.bound = true           # zablokovaný: nepohybuje se
	for i in 400:
		b.step()
		if e.hp < e.max_hp:
			break
	return e.max_hp - e.hp


func t03() -> void:
	var a := _first_hit_on_armored("archer")
	var m := _first_hit_on_armored("mage")
	check(a == 5, "šíp 12 ubral obrněnci %d" % a)
	check(m == 43, "mág I ubral %d" % m)
	check(Battle.physical_damage(10, 0.55) == 5 and Battle.physical_damage(1, 0.55) == 1, "půlky nahoru, minimum 1")
	record("T03", "Zbroj", "normální")


func t04() -> void:
	var b = nb()
	b.build(2, "barracks")     # parcela 03
	var t: Dictionary = b.towers.values()[0]
	b.phase = "wave"
	b.wave = 1
	var es := []
	for i in 4:
		es.append(b.debug_spawn("bandit", t.rally_prog - 150.0))
	for i in 200:
		b.step()
	var bound := 0
	for e in es:
		if e.bound:
			bound += 1
	var passed: Array = es.filter(func(e): return not e.bound)
	check(bound == 3, "zablokováni 3 z 4 (%d)" % bound)
	check(passed.size() == 1 and passed[0].progress > t.rally_prog + 50, "čtvrtý prošel")
	var held: Array = es.filter(func(e): return e.bound)
	var before: Array = held.map(func(e): return e.progress)
	b.sell(2)
	var free := true
	for e in held:
		free = free and not e.bound
	for i in 30:
		b.step()
	var moved := true
	for i in held.size():
		moved = moved and held[i].progress > before[i]
	check(free and moved, "prodej kasáren uvolnil zbylé 3")
	for i in 600:
		b.step()
	var guards := 0
	for tid in b.towers:
		guards += b.towers[tid].soldiers.size()
	check(guards == 0 and b.slots[2].tower_id < 0, "po 10 s se žádný voják nevrátil")
	record("T04", "Blokování", "normální")


func t05() -> void:
	main.start_game()
	var b = main.battle
	b.build(1, "catapult")      # parcela 02
	main.cmd_start_wave()
	var stone = null
	for i in 3000:
		main._process(1.0 / 60.0)
		for p in b.projectiles:
			if p.kind == "stone":
				stone = p
		if stone != null:
			break
	check(stone != null, "kámen letí")
	var impacts := [0]
	var sid: int = stone.id
	main.listeners.append(func(ev: Array):
		for e in ev:
			if e.t == "impact" and e.proj == sid:
				impacts[0] += 1)
	main.toggle_pause()
	var sig := state_sig(b)
	var pos: Array = b.enemies.map(func(e): return e.pos)
	var at: float = main.view.anim_t
	for i in 120:
		main._process(1.0 / 60.0)
	check(state_sig(b) == sig and b.enemies.map(func(e): return e.pos) == pos, "v pauze stojí zásah, pohyb i obnova")
	check(main.view.anim_t == at, "v pauze stojí i animace")
	main.toggle_pause()
	main.speed = 2
	var t0: int = b.tick
	for i in 60:
		main._process(1.0 / 60.0)
	check(impacts[0] == 1, "kámen vyhodnocen právě jednou (%d)" % impacts[0])
	check(b.tick - t0 == 120, "2×: 60 snímků = 120 kroků (%d)" % (b.tick - t0))
	main.speed = 1
	main.listeners.clear()
	record("T05", "Čas", "normální")


func _setup_last_bandit(b, kill: bool) -> Dictionary:
	b.wave = 9
	b.lives = 1
	if kill:
		b.gold = 1000
		b.build(5, "archer")     # parcela 06 u výstupu
	b.start_wave()
	b.spawn_cursor = b.schedule.size()
	var e = b.debug_spawn("bandit", b.route.exit_progress - 160.0, 1 if kill else -1)
	return e


func t06() -> void:
	var b = nb()
	_setup_last_bandit(b, false)
	run_wave(b)
	check(b.phase == "lost" and b.lives == 0, "průnik posledního bandity 10. vlny při 1 životě = prohra")
	var b2 = nb()
	_setup_last_bandit(b2, true)
	run_wave(b2)
	check(b2.phase == "won" and b2.lives == 1 and b2.wave == 10, "zabití posledního bandity = výhra")
	# restart z obou stavů přes UI
	for st in ["lost", "won"]:
		main.difficulty = "hard"
		main.start_game()
		main.battle.phase = st
		await process_frame
		await process_frame
		main.restart(false)
		var nbt = main.battle
		check(nbt.phase == "prep" and nbt.lives == 20 and nbt.gold == 300 and nbt.wave == 0 and nbt.difficulty == "hard" and main.speed == 1 and not main.hud.has_overlay(),
			"restart ze stavu %s: čistá bitva, stejná obtížnost" % st)
	main.difficulty = "normal"
	record("T06", "Konec", "normální")


func t07() -> void:
	# Logická část: všech šest parcel je v herním prostoru mimo panely UI a dají se vybrat.
	var b = nb()
	main.start_game()
	for i in b.slots.size():
		var p: Vector2 = b.slots[i].pos
		check(main._slot_at(p + Vector2(0, -10)) == i, "parcela %s vybratelná" % b.slots[i].id)
		check(p.y - 168 >= 102 and p.y + 24 <= 948, "parcela %s mimo panely" % b.slots[i].id)
	check(main.hud.top.mouse_filter == Control.MOUSE_FILTER_STOP and main.hud.bottom.mouse_filter == Control.MOUSE_FILTER_STOP, "panely pohlcují kliknutí")
	check(main.hud.top.size.y <= 102 and main.hud.bottom.position.y == 948 and main.hud.bottom.size.y == 132, "horní panel ≤102 px, dolní 132 px")
	var rec := cur_errs.is_empty()
	for res in [["720p", "1280x720"], ["1080p", "1920x1080"]]:
		var path := "user://reports/t07_klikani_%s.txt" % res[1]
		var txt := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
		var clicks_ok := txt.contains("výsledek 6/6") and txt.contains("priority kliknutím: ano") and txt.contains("nereagovala = ano")
		var state := "nesplněno"
		if rec and clicks_ok:
			state = "splněno (simulovaná myš + snímek)"
		elif rec:
			state = "částečně (bez testu kliknutí – spusť tests/screens.gd)"
		rows.append(["T07", "Zobrazení", res[0], state,
			"; ".join(cur_notes) + ("; okno %s: kliknutí na 6 parcel, panel neprokliká, priorita přepnuta kliknutím" % res[1] if clicks_ok else "") + "; ruční hraní na Windows zatím neproběhlo",
			"; ".join(cur_errs)])
	if not rec:
		failures += 1
	print("%s T07" % ("OK  " if rec else "CHYBA"))
	cur_notes = []
	cur_errs = []


func t08() -> void:
	var names := {"easy": "snadná", "normal": "normální", "hard": "těžká"}
	var expect := {"easy": 80, "normal": 100, "hard": 125}
	for d in ["easy", "normal", "hard"]:
		main.difficulty = d
		main.start_game()
		var b = main.battle
		b.build(0, "archer")
		b.set_priority(0, "last")
		main.cmd_start_wave()
		for i in 400:
			b.step()
			main._dispatch()
		check(b.enemies.size() > 0 and b.enemies[0].max_hp == expect[d], "%s: bandita má %d HP" % [d, b.enemies[0].max_hp])
		main.view.on_events([{"t": "impact", "kind": "stone", "pos": Vector2(500, 500)}])
		main.restart(true)
		await process_frame
		var n = main.battle
		check(n.projectiles.is_empty() and n.enemies.is_empty() and n.schedule.is_empty() and n.towers.is_empty() and n.wave == 0,
			"%s: po restartu nepřežila střela, čekající příchod ani stará volba cíle" % d)
		check(main.view.effects.is_empty() and main.view.corpses.is_empty(), "%s: efekty po restartu vyčištěny" % d)
		check(n.difficulty == d, "%s: obtížnost zachována" % d)
		record("T08", "Opakování", names[d])
	main.difficulty = "normal"


# ---------------------------------------------------------------- T09–T16

func t09() -> void:
	var b = nb()
	var lives := []
	for w in 3:
		b.start_wave()
		run_wave(b)
		lives.append(b.lives)
	check(lives[0] == 14 and lives[1] == 5, "životy po 1. a 2. vlně: %s" % str(lives))
	check(b.phase == "lost" and b.wave == 3, "prohra ve 3. vlně")
	check(b.gold == 300, "zlato stále 300")
	record("T09", "Bez obrany", "viz Doplnky.md")


func t10() -> void:
	var b = nb()
	b.build(5, "archer")
	var t: Dictionary = b.towers.values()[0]
	b.start_wave()
	b.spawn_cursor = b.schedule.size()
	var e = b.debug_spawn("bandit", b.route.exit_progress, 12)
	e.leaking = true
	b.projectiles.append({"id": 999, "kind": "arrow", "src": t.id, "slot": 5, "damage": 12, "target": e.id,
		"arrived": true, "pos": e.pos, "from": e.pos, "fired": 0, "speed": 10.0})
	var g0: int = b.gold
	b.step()
	check(b.lives == 20, "průnik nebyl započten (životy %d)" % b.lives)
	check(b.gold == g0 + 7, "jediná odměna 7 zl. (%d)" % (b.gold - g0))
	# oboustranná smrt
	var b2 = nb()
	b2.build(2, "barracks")
	var bt: Dictionary = b2.towers.values()[0]
	b2.phase = "wave"
	b2.wave = 1
	var en = b2.debug_spawn("bandit", bt.rally_prog)
	b2.step()
	var g: Dictionary = bt.soldiers.filter(func(x): return x.enemy == en.id)[0]
	g.hp = 9
	en.hp = 5
	g.strike_at = b2.tick
	en.strike_at = b2.tick
	b2.step()
	var ev: Array = b2.drain_events()
	var killed := ev.filter(func(x): return x.t == "kill" and x.enemy == en.id).size()
	var died := ev.filter(func(x): return x.t == "guard_death").size()
	check(killed == 1 and died == 1, "stráž i bandita padli současně")
	record("T10", "Souběhy", "viz Doplnky.md")


func t11() -> void:
	# šíp po prodeji věže a nahrazení mágem patří původní věži
	var b = nb()
	b.build(0, "archer")
	var old_id: int = b.towers.keys()[0]
	b.start_wave()
	var arrow = null
	for i in 2000:
		b.step()
		for p in b.projectiles:
			if p.kind == "arrow":
				arrow = p
		if arrow != null:
			break
	b.drain_events()
	b.sell(0)
	b.build(0, "mage")
	var hit_src := -1
	for i in 120:
		b.step()
		for x in b.drain_events():
			if x.t == "damage" and x.src == old_id:
				hit_src = old_id
		if not b.projectiles.has(arrow):
			break
	check(hit_src == old_id, "šíp dopadl a počítá se původní věži %d" % old_id)
	# zabití cíle před dopadem ruší šíp
	var c = nb()
	c.build(0, "archer")
	var tid: int = c.towers.keys()[0]
	c.phase = "wave"
	c.wave = 1
	var tgt = c.debug_spawn("bandit", 300.0)
	tgt.bound = true
	var arr = null
	for i in 200:
		c.step()
		for p in c.projectiles:
			if p.kind == "arrow" and not p.arrived:
				arr = p
		if arr != null:
			break
	tgt.hp = 0                            # cíl zemře jinou cestou (stejně jako po zásahu)
	c.enemies.erase(tgt)
	c.enemy_by_id.erase(tgt.id)
	c.step()
	check(not c.projectiles.has(arr), "zabití cíle před dopadem zrušilo šíp")
	# kámen po smrti cíle zasáhne okolí původního bodu, hranice 85 / 86 px
	var s = nb()
	s.build(1, "catapult")
	var cid: int = s.towers.keys()[0]
	s.phase = "wave"
	s.wave = 1
	var victim = s.debug_spawn("bandit", 900.0)
	var near = s.debug_spawn("bandit", 900.0)
	var far = s.debug_spawn("bandit", 900.0)
	victim.bound = true
	near.bound = true
	far.bound = true
	var point: Vector2 = victim.pos
	s.projectiles.append({"id": 777, "kind": "stone", "src": cid, "slot": 1, "damage": 38, "target": victim.id,
		"arrived": false, "pos": point, "from": point, "point": point, "blast": 85.0, "impact_at": s.tick, "fired": s.tick - 33})
	s.enemies.erase(victim)
	s.enemy_by_id.erase(victim.id)
	near.pos = point + Vector2(85, 0)
	far.pos = point + Vector2(86, 0)
	var t_hp: int = near.hp
	s.step()
	check(near.hp == t_hp - 38 and far.hp == far.max_hp, "kámen zasáhl ve 85 px (%d HP), v 86 px ne (%d HP)" % [near.hp, far.hp])
	record("T11", "Střely", "viz Doplnky.md")


func t12() -> void:
	var o = nb("normal", "original")
	var p = nb("normal", "proposed")
	var h = nb("hard", "proposed")
	check(p.actual_profile == "proposed" and h.actual_profile == "proposed", "proposed přijat (otisk sedí)")
	check(o.profile.spawn_hp(100, 10) == 100, "original normální bandita v 10. vlně: 100 HP")
	check(p.profile.spawn_hp(100, 10) == 140, "proposed normální: %d HP" % p.profile.spawn_hp(100, 10))
	check(h.profile.spawn_hp(100, 10) == 155, "proposed těžká: %d HP (ne 194)" % h.profile.spawn_hp(100, 10))
	var prof = JSON.parse_string(FileAccess.get_file_as_string("res://data/Profil.json"))
	var bad1: Dictionary = prof.duplicate(true)
	bad1.fingerprint = "0" + bad1.fingerprint.substr(1)
	var bad2: Dictionary = prof.duplicate(true)
	bad2.hp_by_wave.normal.pop_back()
	for bad in [bad1, bad2]:
		var f := FileAccess.open("user://Profil_vadny.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(bad))
		f.close()
		var r: Dictionary = D.make_profile("proposed", "normal", "user://Profil_vadny.json")
		check(r.actual == "original" and r.warning != "", "vadný profil → original s varováním")
		check(r.profile.spawn_hp(100, 10) == 100, "hra v original běží dál")
	record("T12", "Profily", "viz Doplnky.md")


## Stejný časovaný plán ve třech režimech. Vrací záznam (krok, událost, id) a konečný stav.
func _timed_plan(mode: String) -> Array:
	var log := []
	var b
	var collect := func(ev: Array):
		for e in ev:
			if e.t in ["kill", "leak", "spawn", "wave_end", "damage"]:
				log.append([e.tick, e.t, e.get("enemy", -1), e.get("eff", 0)])
	if mode == "batch":
		b = nb()
	else:
		main.start_game()
		main.speed = 1 if mode == "1x" else 2
		main.listeners.append(collect)
		b = main.battle
	var st = Strategy.new()
	st.setup(["MCBMAA", "321456321456321456", true])
	var waves := 0
	while b.phase == "prep" and waves < 5:
		st.prepare(b)
		if mode != "batch":
			main._dispatch()
		b.start_wave()
		waves += 1
		var guard := 0
		while b.phase == "wave" and guard < 20000:
			guard += 1
			if b.wave == 2 and b.wave_tick == 300:
				b.set_priority(0, "last")      # příkaz uprostřed vlny ve stejném kroku
			if mode == "batch":
				b.step()
				collect.call(b.drain_events())
			elif mode == "2x" and b.wave == 2 and b.wave_tick == 299:
				b.step()                        # zarovnání: příkaz padne mezi snímky
				main._dispatch()
			else:
				main._process(1.0 / 60.0)
	main.listeners.clear()
	return [log, b.lives, b.gold, b.tick]


func t13() -> void:
	var res := {}
	for mode in ["batch", "1x", "2x"]:
		res[mode] = _timed_plan(mode)
		await process_frame
	var a: Array = res["batch"]
	check(a[0].size() > 50, "plán vytvořil %d událostí" % a[0].size())
	for mode in ["1x", "2x"]:
		var r: Array = res[mode]
		check(r[0] == a[0], "%s: shodné kroky příchodů, zásahů, zabití, průniků a konců vln" % mode)
		check(r[1] == a[1] and r[2] == a[2] and r[3] == a[3], "%s: shodné životy %d, zlato %d, krok %d" % [mode, r[1], r[2], r[3]])
	record("T13", "Determinismus", "viz Doplnky.md")


func t14() -> void:
	var b = nb()
	b.build(0, "mage")
	b.build(1, "mage")
	var sig := state_sig(b)
	var cmds := [
		func(): return b.build(2, "catapult"),      # chybí peníze (zbývá 100)
		func(): return b.sell(3),                   # prázdná parcela
		func(): return b.build(0, "archer"),        # obsazená parcela
		func(): return b.set_rally(1, Vector2(500, 500)),  # není kasárna
	]
	for c in cmds:
		var r: Dictionary = c.call()
		check(not r.ok and state_sig(b) == sig, "odmítnuto beze změny: " + r.reason)
	b.sell(1)
	sig = state_sig(b)
	var r2: Dictionary = b.sell(1)
	check(not r2.ok and state_sig(b) == sig, "dvojitý prodej odmítnut")
	b.gold = 1000
	b.upgrade(0)
	b.upgrade(0)
	sig = state_sig(b)
	var r3: Dictionary = b.upgrade(0)
	check(not r3.ok and state_sig(b) == sig, "upgrade nad III odmítnut: " + r3.reason)
	b.build(2, "barracks")
	b.set_paused(true)
	sig = state_sig(b)
	for c in [func(): return b.build(3, "archer"), func(): return b.sell(0), func(): return b.start_wave(), func(): return b.set_priority(0, "last")]:
		var r: Dictionary = c.call()
		check(not r.ok and state_sig(b) == sig, "příkaz v pauze odmítnut: " + r.reason)
	b.set_paused(false)
	sig = state_sig(b)
	for p in [Vector2(1900, 884), Vector2(-50, 345)]:
		var r: Dictionary = b.set_rally(2, p)
		check(not r.ok and state_sig(b) == sig, "nepřípustné stanoviště odmítnuto: " + r.reason)
	var logged: Array = b.commands.filter(func(c): return not c.accepted)
	check(logged.size() >= 10, "odmítnuté příkazy zapsány (%d)" % logged.size())
	record("T14", "Odmítnuté příkazy", "viz Doplnky.md")


func _play_main(manifest: String) -> Array:
	main.art.load_manifest(manifest)
	main.difficulty = "normal"
	main.start_game()
	var b = main.battle
	var st = Strategy.new()
	st.setup(["AAMMCB", "143256314256213456", false])
	var last_kill_corpse := false
	while b.phase == "prep" and b.wave < 3:
		st.prepare(b)
		main._dispatch()
		main.cmd_start_wave()
		while b.phase == "wave":
			main._process(1.0 / 60.0)
			if b.phase != "wave" and not main.view.corpses.is_empty():
				last_kill_corpse = true
	await process_frame
	await process_frame
	var drawn: bool = main.art.entries.size() > 0
	return [b.lives, b.gold, b.tick, last_kill_corpse, drawn]


func t15() -> void:
	# testovací obrázek přes manifest
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(36, 30, 24, 46), Color(0.67, 0.22, 0.15))
	img.save_png("user://test_bandit.png")
	var f := FileAccess.open("user://test_manifest.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"bw_bandit_walk": {"frames": ["user://test_bandit.png"], "canvas": [96, 96], "anchor": [48, 76], "fps": 12, "loop": true}}))
	f.close()
	var a: Array = await _play_main("res://art/__neexistuje__.json")
	var b: Array = await _play_main("user://test_manifest.json")
	check(not a[4] and b[4], "bez PNG i s jedním PNG přes manifest")
	check(a.slice(0, 3) == b.slice(0, 3), "shodné výsledky (životy %d, zlato %d, krok %d)" % [a[0], a[1], a[2]])
	var c: Array = await _play_main("res://art/manifest.json")
	check(c[4] and main.art.load_errors.is_empty(), "dodaná grafika G načtena (%d ID, chyb načtení %d)" % [main.art.entries.size(), main.art.load_errors.size()])
	check(a.slice(0, 3) == c.slice(0, 3), "s grafikou G shodné výsledky (životy %d, zlato %d, krok %d)" % [c[0], c[1], c[2]])
	check(main.art.missing.is_empty(), "při hře s grafikou G nechybělo žádné ID" if main.art.missing.is_empty() else "chybí ID: " + ", ".join(PackedStringArray(main.art.missing.keys())))
	check(a[3] and b[3] and c[3], "pád posledního protivníka se zobrazil")
	main.restart(true)
	await process_frame
	check(main.view.effects.is_empty() and main.view.corpses.is_empty() and main.view.release_t.is_empty(), "po restartu žádné obrazové efekty")
	main.art.load_manifest()
	record("T15", "Grafika", "viz Doplnky.md")


func t16() -> void:
	var path := "user://reports/" + Report.archive_name()
	var z := ZIPReader.new()
	if z.open(path) != OK:
		check(false, "archiv %s neexistuje – nejdřív spusť benchmark --suite verification" % path)
		record("T16", "Dávka", "viz Doplnky.md")
		return
	var partie := _csv(z.read_file("partie.csv").get_string_from_utf8())
	var vlny := _csv(z.read_file("vlny.csv").get_string_from_utf8())
	var veze := _csv(z.read_file("veze.csv").get_string_from_utf8())
	var meta = JSON.parse_string(z.read_file("meta.json").get_string_from_utf8())
	z.close()
	check(partie[0] == Recorder.H_PARTIE.split(";") and vlny[0] == Recorder.H_VLNY.split(";") and veze[0] == Recorder.H_VEZE.split(";"), "hlavičky podle qa/*.header.csv")
	for h in ["partie", "vlny", "veze", "prikazy"]:
		var ref := FileAccess.get_file_as_string("res://tests/reference/%s.header.csv" % h).strip_edges()
		var mine: String = {"partie": Recorder.H_PARTIE, "vlny": Recorder.H_VLNY, "veze": Recorder.H_VEZE, "prikazy": Recorder.H_PRIKAZY}[h]
		check(ref == mine, "hlavička %s shodná s předáním" % h)
	var ids := {}
	var combos := {}
	for r in partie.slice(1):
		ids[r[0]] = true
		var k: String = r[2] + "/" + r[4]
		combos[k] = int(combos.get(k, 0)) + 1
	check(meta.suite == "verification", "archiv je z plné sady")
	check(ids.size() == partie.size() - 1 and ids.size() == 288, "288 partií s unikátním ID (%d)" % ids.size())
	check(combos.size() == 6 and combos.values().all(func(v): return v == 48), "úplných 6 kombinací po 48")
	var waves_by_run := {}
	var money_ok := true
	for r in vlny.slice(1):
		waves_by_run[r[0] + ":" + r[1]] = r
		money_ok = money_ok and int(r[12]) + int(r[13]) + int(r[14]) - int(r[15]) == int(r[16])
	check(money_ok, "finanční součty v každé vlně")
	var links_ok := true
	for r in veze.slice(1):
		links_ok = links_ok and waves_by_run.has(r[0] + ":" + r[1])
	check(links_ok, "každý řádek veze.csv má svou vlnu")
	var win_ok := true
	for r in partie.slice(1):
		if r[5] == "win":
			var done := 0
			for w in range(1, 11):
				var v = waves_by_run.get(r[0] + ":" + str(w))
				if v != null and v[2] == "1":
					done += 1
			win_ok = win_ok and done == 10
	check(win_ok, "výhra má vždy 10 dokončených vln")
	# V01 samostatně
	var v01: Array = partie.filter(func(r): return r[0] == "verification-original-normal-V01")[0]
	var targets = JSON.parse_string(FileAccess.get_file_as_string("res://tests/reference/Cile.json"))
	var b = nb("normal", "original")
	var rec = Recorder.new()
	rec.start(b, "x", "V01")
	var st = Strategy.new()
	st.setup(targets.verification[0])
	while b.phase == "prep":
		st.prepare(b)
		b.start_wave()
		run_wave(b)
		rec.feed(b.drain_events())
	rec.finish()
	check(rec.result == v01[5] and str(b.lives) == v01[7] and str(b.gold) == v01[8], "V01 zopakována samostatně: %s, %d životů, %d zl." % [rec.result, b.lives, b.gold])
	# přerušení hráčem: abandoned, ne loss
	var hb = nb()
	var hr = Recorder.new()
	hr.start(hb, "human-x")
	hb.start_wave()
	for i in 300:
		hb.step()
	hr.feed(hb.drain_events())
	hr.finish("abandoned")
	check(hr.result == "abandoned" and hr.waves[1].completed == 0 and hr.reconcile().is_empty(), "přerušení = abandoned, nedokončená vlna i s přeživšími")
	record("T16", "Dávka", "viz Doplnky.md")


func _csv(text: String) -> Array:
	var out := []
	for line in text.split("\n", false):
		out.append(line.split(";"))
	return out


func _write() -> void:
	var info := Engine.get_version_info()
	var ver := "%s / Godot %s.%s" % [Version.BUILD, info.major, info.minor]
	var lines := PackedStringArray(["Test;Scénář;Varianta;Verze;Stav;Skutečnost;Chyba"])
	for r in rows:
		lines.append(Recorder.csv_line([r[0], r[1], r[2], ver, r[3], r[4], r[5]]))
	var text := "\uFEFF" + "\r\n".join(lines) + "\r\n"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://reports"))
	var f := FileAccess.open("user://reports/Testy_auto.csv", FileAccess.WRITE)
	f.store_string(text)
	f.close()
	if OS.get_cmdline_user_args().has("--write-qa"):
		var q := FileAccess.open("res://qa/Testy.csv", FileAccess.WRITE)
		if q != null:
			q.store_string(text)
			q.close()
