extends SceneTree
## Reprodukovatelná dávka.
## godot --headless --path . --script res://tests/benchmark.gd -- --suite verification
## Sady: smoke (první 3 strategie × 6 kombinací), verification (48 × 3 × 2 = 288), training (zvlášť).

const Data = preload("res://scripts/core/data.gd")
const Recorder = preload("res://scripts/measure/recorder.gd")
const Report = preload("res://scripts/measure/report.gd")
const Strategy = preload("res://scripts/measure/strategy.gd")

const TARGETS := "res://tests/reference/Cile.json"
const HISTORY := "res://tests/reference/Vlny.csv"
const MAX_WAVE_STEPS := 600 * 60
const SOURCES := ["original", "proposed"]
const MODES := ["easy", "normal", "hard"]

var started := false


func _process(_d: float) -> bool:
	if started:
		return false
	started = true
	var code := run()
	quit(code)
	return false


func arg(name: String, def: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(name)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else def


func run() -> int:
	var suite := arg("--suite", "verification")
	var t0 := Time.get_ticks_msec()
	var D = Data.new()
	if not D.load_main():
		for e in D.errors:
			printerr(e)
		return 2
	var targets = JSON.parse_string(FileAccess.get_file_as_string(TARGETS))
	if not targets is Dictionary:
		printerr("Chybí ", TARGETS)
		return 2
	var list: Array
	var prefix := "V"
	match suite:
		"smoke":
			list = targets.verification.slice(0, 3)
		"verification":
			list = targets.verification
		"training":
			list = targets.training
			prefix = "T"
		_:
			printerr("Neznámá sada: ", suite)
			return 2
	var runs: Array = []
	var errors := PackedStringArray()
	var planned := list.size() * SOURCES.size() * MODES.size()
	for source in SOURCES:
		for mode in MODES:
			for i in list.size():
				var sid := "%s%02d" % [prefix, i + 1]
				var rid := "%s-%s-%s-%s" % [suite, source, mode, sid]
				var rec = play(D, list[i], sid, rid, mode, source)
				runs.append(rec)
				var rec_errs: PackedStringArray = rec.reconcile()
				if rec.error != "":
					errors.append(rid + ": " + rec.error)
				errors.append_array(rec_errs)
				if source == "proposed" and rec.battle.actual_profile != "proposed":
					errors.append(rid + ": profil proposed nebyl použit (" + rec.battle.profile_warning + ")")
	var diff := compare(runs, list, suite)
	var meta := {"suite": suite, "requested": planned, "not_run": planned - runs.size(),
		"profile_sources": SOURCES, "difficulties": MODES, "auto_mode": false,
		"check_errors": Array(errors), "wall_seconds": (Time.get_ticks_msec() - t0) / 1000.0}
	var res: Dictionary = Report.write(runs, meta, {"rozdily.md": diff}, Report.archive_name())
	if not res.ok:
		printerr(res.error)
		return 3
	var wins := {}
	for r in runs:
		var key: String = r.battle.requested_profile + "/" + r.battle.difficulty
		if not wins.has(key):
			wins[key] = [0, 0]
		wins[key][1] += 1
		if r.result == "win":
			wins[key][0] += 1
	for k in wins:
		print("%-18s výhry %d / %d" % [k, wins[k][0], wins[k][1]])
	print("Partie: %d / %d, chyby: %d, čas %.1f s" % [runs.size(), planned, errors.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	print("Archiv: ", res.abs)
	for e in errors:
		printerr(e)
	return 1 if not errors.is_empty() else 0


func play(D, item: Array, sid: String, rid: String, mode: String, source: String):
	var b = D.create_battle(mode, source)
	var rec = Recorder.new()
	rec.start(b, rid, sid)
	var strat = Strategy.new()
	strat.setup(item)
	while b.phase == "prep":
		strat.prepare(b)
		rec.feed(b.drain_events())
		var r: Dictionary = b.start_wave()
		rec.feed(b.drain_events())
		if not r.ok:
			rec.finish("error", "start vlny odmítnut: " + r.reason)
			return rec
		while b.phase == "wave":
			b.step()
			rec.feed(b.drain_events())
			if b.wave_tick > MAX_WAVE_STEPS:
				rec.finish("error", "vlna %d překročila 600 s" % b.wave)
				return rec
	rec.finish()
	return rec


# --------------------------------------------------------------------------
# Srovnání s historickým simulátorem (balance/Vlny.csv)

func compare(runs: Array, list: Array, suite: String) -> String:
	var hist := {}
	var f := FileAccess.open(HISTORY, FileAccess.READ)
	if f == null:
		return "# Rozdíly\n\nHistorický soubor Vlny.csv není k dispozici.\n"
	var header := f.get_csv_line(";")
	while not f.eof_reached():
		var row := f.get_csv_line(";")
		if row.size() < header.size():
			continue
		var d := {}
		for i in header.size():
			d[header[i]] = row[i]
		var key := "%s|%s|%s|%s" % [d.sada, d.sestava, d.nakupy, d.mag]
		if not hist.has(key):
			hist[key] = {}
		hist[key][int(d.vlna)] = d
	var lines := PackedStringArray()
	lines.append("# Rozdíly proti historickému simulátoru")
	lines.append("")
	lines.append("Sada: %s. Historický simulátor používá krok 0,1 s a zjednodušené souboje; odlišnost sama o sobě neznamená chybu. Klíč: zdroj_obtížnost, sestava, nákupy, priorita mága, vlna." % suite)
	lines.append("")
	lines.append("## Souhrn výher")
	lines.append("")
	lines.append("| Režim | Výhry Godot | Výhry historie | Prům. životy Godot | Prům. životy historie | Partie bez historie |")
	lines.append("|---|---|---|---|---|---|")
	var summary := {}
	var details := PackedStringArray()
	var same := 0
	for r in runs:
		var b = r.battle
		var item: Array = list[int(r.strategy_id.substr(1)) - 1]
		var mag := "strong" if bool(item[2]) else "first"
		var mode_key: String = b.requested_profile + "_" + b.difficulty
		var key := "%s|%s|%s|%s" % [mode_key, item[0], item[1], mag]
		if not summary.has(mode_key):
			summary[mode_key] = {"gw": 0, "hw": 0, "gl": 0, "hl": 0, "n": 0, "hn": 0, "miss": 0}
		var s: Dictionary = summary[mode_key]
		s.n += 1
		if r.result == "win":
			s.gw += 1
		s.gl += b.lives
		if not hist.has(key):
			s.miss += 1
			details.append("- %s (%s): historie chybí" % [r.run_id, key])
			continue
		var h: Dictionary = hist[key]
		var last := 0
		for w in h:
			last = maxi(last, w)
		var hl := int(h[last].zivoty)
		s.hn += 1
		s.hl += hl
		if last == 10 and hl > 0:
			s.hw += 1
		var first := ""
		for w in range(1, 11):
			var ours = r.waves.get(w)
			var theirs = h.get(w)
			if ours == null and theirs == null:
				break
			if ours == null or theirs == null:
				first = "vlna %d: %s" % [w, "Godot vlnu nehrál" if ours == null else "historie vlnu nemá"]
				break
			var gl: int = ours.lives_end
			var gg: int = ours.gold_end
			if gl != int(theirs.zivoty) or gg != int(theirs.zlato):
				var cause := ""
				var leaks: int = ours.leak_bandit + ours.leak_wolf + ours.leak_armored
				if gl != int(theirs.zivoty):
					cause = "životy %d vs %d (průniky Godot %d, historie %s)" % [gl, int(theirs.zivoty), leaks, theirs.pruniky]
				else:
					cause = "zlato %d vs %d (příjem %d vs %s, výdaje %d vs %s)" % [gg, int(theirs.zlato), ours.income, theirs.prijem, ours.spent, theirs.vydaje]
				var hint := ""
				if ours.spent != int(theirs.vydaje):
					hint = "jiné načasování nákupu (odlišné zlato z dřívější vlny)"
				elif ours.kills != int(theirs.zabiti):
					hint = "jiný počet zabití – souboj kasáren a dolet střel (krok 1/60 vs 0,1 s)"
				else:
					hint = "jiné pořadí zabití / průniků v čase"
				first = "vlna %d: %s; možná příčina: %s" % [w, cause, hint]
				break
		if first == "":
			same += 1
		else:
			details.append("- %s: %s" % [r.run_id, first])
	var keys := summary.keys()
	keys.sort()
	for k in keys:
		var s: Dictionary = summary[k]
		lines.append("| %s | %d / %d | %d / %d | %.2f | %.2f | %d |" % [k, s.gw, s.n, s.hw, s.hn,
			float(s.gl) / maxi(1, s.n), float(s.hl) / maxi(1, s.hn), s.miss])
	lines.append("")
	lines.append("Partie bez rozdílu v životech a zlatě ve všech vlnách: %d z %d." % [same, runs.size()])
	lines.append("")
	lines.append("## První rozdíl v každé partii")
	lines.append("")
	lines.append_array(details)
	return "\n".join(lines) + "\n"
