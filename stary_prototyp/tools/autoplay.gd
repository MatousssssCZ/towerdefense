extends SceneTree
## Bot odehraje všech 8 vln s několika sestavami na všech obtížnostech a vypíše ekonomiku.
## Spuštění: godot --headless --path . -s tools/autoplay.gd

const DT := 1.0 / 30.0
const Cfg = preload("res://scripts/config.gd")

# Sestavy = opakovaný vzor budov. Bot staví na místa seřazená podle toho,
# kolik cesty pokrývají (nejlepší první), dokud nezaplní všechna.
const PLANS := {
	"bez obrany": [],
	"střelci": ["strelecka"],
	"kasárna + magie": ["kasarna", "magicka", "magicka"],
	"kasárna + dílna": ["kasarna", "dilna", "strelecka"],
	"mix": ["strelecka", "kasarna", "magicka", "dilna"],
}

var game
var _started := false
var all_ok := true


func _initialize() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func _process(_d: float) -> bool:
	if not _started:
		_started = true
		_run_all()
	return false


func _run_all() -> void:
	print("Míst na mapě: %d, délka cesty: %d px" % [game.sites.size(), int(game.path_len)])
	print("plán | obtížnost | výsledek | životy | vlny | doba boje 1× | max. nevyužité zlato před vlnou | zlato na konci | sedí účet")
	for plan in PLANS:
		var diffs: Array = ["normalni"] if plan == "bez obrany" else Cfg.DIFF_ORDER
		for d in diffs:
			_play(plan, d)
	print("\nÚčetnictví zlata: %s" % ("vše sedí" if all_ok else "NESEDÍ"))
	game.queue_free()
	quit(0 if all_ok else 1)


func _play(plan: String, diff: String) -> void:
	game.start_game(diff)
	game.hud.hide_help()
	var queue: Array = []
	var pattern: Array = PLANS[plan]
	if pattern.size() > 0:
		var order := _sites_by_coverage()
		for i in order.size():
			queue.append([order[i], pattern[i % pattern.size()]])
	var max_unused := 0
	var steps := 0
	while game.phase == game.Phase.PLAY and steps < 200000:
		steps += 1
		while queue.size() > 0 and game.can_afford(queue[0][1]):
			var it: Array = queue.pop_front()
			game.build(it[0], it[1])
		if game.can_start_wave():
			max_unused = maxi(max_unused, game.gold if queue.is_empty() else 0)
			game.start_wave()
		if game.fire_strike_ready:
			_try_fire_strike()
		game.tick(DT)
	var st: Dictionary = game.stats
	var expected: int = int(game.B["starting_gold"]) + st["gold_kills"] + st["gold_waves"] - st["spent"] + st["refunded"]
	var ok: bool = expected == game.gold
	var lives_ok: bool = true
	all_ok = all_ok and ok and lives_ok
	var res := "VÝHRA" if game.phase == game.Phase.WON else "prohra"
	print("%s | %s | %s | %d | %d/8 | %s | %d | %d | %s | postaveno %d" % [plan, Cfg.DIFF_NAMES[diff], res, game.lives, game.wave_index, Cfg.time_str(game.battle_time), max_unused, game.gold, "ano" if ok else "NE", game.buildings.size()])


func _sites_by_coverage() -> Array:
	var r := 128.0
	var scored: Array = []
	for i in game.sites.size():
		var cover := 0.0
		var d := 0.0
		while d < game.path_len:
			if game.pos_at(d).distance_to(game.sites[i]) <= r:
				cover += 4.0
			d += 4.0
		scored.append([cover, i])
	scored.sort_custom(func(x, y): return x[0] > y[0])
	var out: Array = []
	for sc in scored:
		out.append(sc[1])
	return out


func _try_fire_strike() -> void:
	var r := float(game.B["fire_strike"]["radius"])
	var best = null
	var best_n := 0
	for e in game.enemies:
		var n := 0
		for o in game.enemies:
			if o.position.distance_to(e.position) <= r * 0.8:
				n += 1 if o.kind != "obr" else 3
		if n > best_n:
			best_n = n
			best = e
	if best != null and best_n >= 5:
		game.use_fire_strike(best.position)
