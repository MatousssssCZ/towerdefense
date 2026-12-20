extends RefCounted
## Měření jedné partie. Odebírá události bitvy a skládá řádky pro
## partie.csv, vlny.csv, veze.csv a prikazy.csv. Na výsledek bitvy nemá vliv.

const H_PARTIE := "run_id;strategy_id;requested_profile;actual_profile;difficulty;result;last_wave;lives;gold;sim_seconds;error"
const H_VLNY := "run_id;wave;completed;hp_multiplier;spawned;kills;leak_bandit;leak_wolf;leak_armored;alive;lives_start;lives_end;gold_start;income;refund;spent;gold_end;sim_seconds"
const H_VEZE := "run_id;wave;tower_id;slot;type;last_level;attacks;effective_damage;kills;guard_deaths;blocked_seconds"
const H_PRIKAZY := "run_id;tick;order;wave;command;slot;argument;x;y;accepted;reason"

var run_id := ""
var strategy_id := "human"
var battle
var result := ""          # win | loss | abandoned | error
var error := ""
var finished := false

var waves: Dictionary = {}     # číslo vlny -> řádek
var pending := {}              # příprava před další vlnou
var tower_rows: Dictionary = {} # "vlna:id" -> řádek
var tower_info: Dictionary = {} # id -> {slot, type, level}
var block_base: Dictionary = {} # id -> blocked_steps na začátku vlny


func start(b, rid: String, strategy := "human") -> void:
	battle = b
	run_id = rid
	strategy_id = strategy
	pending = {"gold_start": b.gold, "spent": 0, "refund": 0}


func _wave_row(n: int) -> Dictionary:
	return waves.get(n, {})


func _tower_row(n: int, tid: int) -> Dictionary:
	var key := "%d:%d" % [n, tid]
	if not tower_rows.has(key):
		var info: Dictionary = tower_info.get(tid, {"slot": "", "type": "", "level": 1})
		tower_rows[key] = {"wave": n, "tower_id": tid, "slot": info.slot, "type": info.type,
			"last_level": info.level, "attacks": 0, "effective_damage": 0, "kills": 0,
			"guard_deaths": 0, "blocked_steps": 0}
	return tower_rows[key]


func feed(events: Array) -> void:
	for e in events:
		var w: int = e.attr_wave
		match e.t:
			"build", "upgrade":
				if e.t == "build":
					tower_info[e.tower] = {"slot": battle.slots[e.slot].id, "type": e.type, "level": 1}
				else:
					tower_info[e.tower].level = e.level
				_tower_row(w, e.tower).last_level = tower_info[e.tower].level
				_money(w).spent += e.cost
			"sell":
				_money(w).refund += e.refund
				var row := _tower_row(w, e.tower)
				row.last_level = e.level
				row.blocked_steps += e.blocked_steps - int(block_base.get(e.tower, e.blocked_steps))
				block_base.erase(e.tower)
			"wave_start":
				var row := {"wave": w, "completed": 0, "hp_multiplier": e.mult, "spawned": 0, "kills": 0,
					"leak_bandit": 0, "leak_wolf": 0, "leak_armored": 0, "alive": 0,
					"lives_start": e.lives, "lives_end": e.lives, "gold_start": pending.gold_start,
					"income": 0, "refund": pending.refund, "spent": pending.spent, "gold_end": e.gold,
					"sim_seconds": 0.0}
				waves[w] = row
				for tid in battle.towers:
					_tower_row(w, tid)
					block_base[tid] = battle.towers[tid].blocked_steps
			"spawn":
				_wave_row(w).spawned += 1
			"kill":
				var row := _wave_row(w)
				row.kills += 1
				row.income += e.gold
				if e.src >= 0:
					_tower_row(w, e.src).kills += 1
			"leak":
				_wave_row(w)["leak_" + e.type] += 1
			"shot":
				_tower_row(w, e.tower).attacks += 1
			"strike":
				_tower_row(w, e.tower).attacks += 1
			"damage":
				_tower_row(w, e.src).effective_damage += e.eff
			"guard_death":
				_tower_row(w, e.tower).guard_deaths += 1
			"wave_end":
				var row := _wave_row(w)
				row.completed = 1
				row.done = true
				row.lives_end = e.lives
				row.gold_end = e.gold
				row.sim_seconds = e.steps / 60.0
				_close_blocking(w)
				pending = {"gold_start": e.gold, "spent": 0, "refund": 0}
			"end":
				if e.result == "loss":
					_close_open_wave("loss")
				result = "win" if e.result == "win" else "loss"


func _money(w: int) -> Dictionary:
	if waves.has(w) and not waves[w].has("done"):
		return waves[w]
	return pending


func _close_blocking(w: int) -> void:
	for tid in battle.towers:
		var t: Dictionary = battle.towers[tid]
		_tower_row(w, tid).blocked_steps += t.blocked_steps - int(block_base.get(tid, t.blocked_steps))
		block_base[tid] = t.blocked_steps


func _close_open_wave(_why: String) -> void:
	var w: int = battle.wave
	if not waves.has(w) or waves[w].has("done"):
		return
	var row: Dictionary = waves[w]
	row.done = true
	row.completed = 0
	row.alive = battle.alive_count()
	row.lives_end = battle.lives
	row.gold_end = battle.gold
	row.sim_seconds = battle.wave_tick / 60.0
	_close_blocking(w)


## Ukončení partie: win/loss podle bitvy, jinak abandoned nebo error.
func finish(forced := "", err := "") -> void:
	if finished:
		return
	finished = true
	if battle.phase == "won":
		result = "win"
	elif battle.phase == "lost":
		result = "loss"
	else:
		result = forced if forced != "" else "abandoned"
		_close_open_wave(result)
	error = err


# --------------------------------------------------------------------------
# CSV

static func csv_field(v) -> String:
	var s: String
	if v is bool:
		s = "1" if v else "0"
	elif v is float:
		s = ("%.4f" % v).rstrip("0").rstrip(".") if not is_equal_approx(v, roundf(v)) else str(int(roundf(v)))
	else:
		s = str(v)
	if s.contains(";") or s.contains("\"") or s.contains("\n"):
		s = "\"" + s.replace("\"", "\"\"") + "\""
	return s


static func csv_line(values: Array) -> String:
	var parts := PackedStringArray()
	for v in values:
		parts.append(csv_field(v))
	return ";".join(parts)


func partie_line() -> String:
	return csv_line([run_id, strategy_id, battle.requested_profile, battle.actual_profile,
		battle.difficulty, result, battle.wave, battle.lives, battle.gold, battle.tick / 60.0, error])


func vlny_lines() -> PackedStringArray:
	var out := PackedStringArray()
	var keys := waves.keys()
	keys.sort()
	for w in keys:
		var r: Dictionary = waves[w]
		out.append(csv_line([run_id, w, r.completed, r.hp_multiplier, r.spawned, r.kills, r.leak_bandit,
			r.leak_wolf, r.leak_armored, r.alive, r.lives_start, r.lives_end, r.gold_start, r.income,
			r.refund, r.spent, r.gold_end, r.sim_seconds]))
	return out


func veze_lines() -> PackedStringArray:
	var out := PackedStringArray()
	var rows := tower_rows.values()
	rows.sort_custom(func(a, b):
		if a.wave != b.wave: return a.wave < b.wave
		return a.tower_id < b.tower_id)
	for r in rows:
		if not waves.has(r.wave):
			continue  # věž postavená v přípravě vlny, která nezačala
		out.append(csv_line([run_id, r.wave, r.tower_id, r.slot, r.type, r.last_level, r.attacks,
			r.effective_damage, r.kills, r.guard_deaths, r.blocked_steps / 60.0]))
	return out


func prikazy_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for c in battle.commands:
		out.append(csv_line([run_id, c.tick, c.order, c.wave, c.command, c.slot, c.argument,
			c.x, c.y, c.accepted, c.reason]))
	return out


## Kontrola: zlato na začátku + příjmy + vratky − nákupy = konečné zlato; příchody = zabití + průniky.
func reconcile() -> PackedStringArray:
	var errs := PackedStringArray()
	for w in waves:
		var r: Dictionary = waves[w]
		if r.gold_start + r.income + r.refund - r.spent != r.gold_end:
			errs.append("%s vlna %d: nesedí zlato (%d + %d + %d − %d ≠ %d)" % [run_id, w, r.gold_start, r.income, r.refund, r.spent, r.gold_end])
		var leaks: int = r.leak_bandit + r.leak_wolf + r.leak_armored
		if r.completed == 1 and r.spawned != r.kills + leaks:
			errs.append("%s vlna %d: příchody %d ≠ zabití %d + průniky %d" % [run_id, w, r.spawned, r.kills, leaks])
		if r.completed == 0 and r.spawned != r.kills + leaks + r.alive:
			errs.append("%s vlna %d: příchody ≠ zabití + průniky + přeživší" % [run_id, w])
	return errs
