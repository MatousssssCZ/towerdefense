extends SceneTree
## Bot odehraje všech 8 vln s několika sestavami na všech obtížnostech a vypíše ekonomiku.
## Spuštění: godot --headless --path . -s tools/autoplay.gd

const DT := 1.0 / 30.0
const Cfg = preload("res://scripts/config.gd")

# Místa: 0 horní západ, 1 horní východ, 2 zatáčka 1 vnější, 3 zatáčka 1 vnitřní,
# 4 mezi zatáčkami, 5 zatáčka 2 vnitřní, 6 zatáčka 2 vnější, 7 dolní východ
const PLANS := {
	"bez obrany": [],
	"střelci": [[4, "strelecka"], [3, "strelecka"], [5, "strelecka"], [1, "strelecka"], [7, "strelecka"], [0, "strelecka"], [2, "strelecka"], [6, "strelecka"]],
	"kasárna + magie": [[5, "kasarna"], [4, "magicka"], [3, "magicka"], [7, "kasarna"], [1, "magicka"], [0, "magicka"], [2, "magicka"], [6, "magicka"]],
	"kasárna + dílna": [[5, "kasarna"], [4, "dilna"], [3, "strelecka"], [7, "dilna"], [1, "dilna"], [0, "strelecka"], [2, "dilna"], [6, "magicka"]],
	"mix": [[4, "strelecka"], [5, "kasarna"], [3, "magicka"], [7, "dilna"], [1, "strelecka"], [0, "magicka"], [2, "dilna"], [6, "strelecka"]],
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
	var queue: Array = PLANS[plan].duplicate()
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
	print("%s | %s | %s | %d | %d/8 | %s | %d | %d | %s" % [plan, Cfg.DIFF_NAMES[diff], res, game.lives, game.wave_index, Cfg.time_str(game.battle_time), max_unused, game.gold, "ano" if ok else "NE"])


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
