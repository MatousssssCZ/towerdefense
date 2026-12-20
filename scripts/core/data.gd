extends RefCounted
## Načtení a validace hlavních dat (Bitva.json, Rozvrzeni.json) a volitelného profilu HP.
## Za běhu se čte jediná aktivní kopie v res://data/.

const BATTLE_PATH := "res://data/Bitva.json"
const LAYOUT_PATH := "res://data/Rozvrzeni.json"
const PROFILE_PATH := "res://data/Profil.json"
const ProfileScript = preload("res://scripts/balance/Profile.gd")

const TOWER_TYPES := ["archer", "mage", "catapult", "barracks"]
const ENEMY_TYPES := ["bandit", "wolf", "armored"]
const MODES := ["easy", "normal", "hard"]

var battle: Dictionary = {}
var layout: Dictionary = {}
var battle_text := ""
var layout_text := ""
var errors: PackedStringArray = []


static func read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


## Načte hlavní data. Vrací true, pokud jsou platná; jinak jsou chyby v `errors`.
func load_main(battle_path := BATTLE_PATH, layout_path := LAYOUT_PATH) -> bool:
	errors.clear()
	battle_text = read_text(battle_path)
	layout_text = read_text(layout_path)
	if battle_text == "":
		errors.append("%s: soubor chybí nebo je prázdný" % battle_path)
	if layout_text == "":
		errors.append("%s: soubor chybí nebo je prázdný" % layout_path)
	if not errors.is_empty():
		return false
	var b = JSON.parse_string(battle_text)
	var l = JSON.parse_string(layout_text)
	if not b is Dictionary:
		errors.append("Bitva.json: neplatný JSON")
	if not l is Dictionary:
		errors.append("Rozvrzeni.json: neplatný JSON")
	if not errors.is_empty():
		return false
	battle = b
	layout = l
	_validate()
	return errors.is_empty()


func _err(path: String, msg: String) -> void:
	errors.append("%s: %s" % [path, msg])


func _num(d, key, path: String, positive := true) -> bool:
	if not d is Dictionary or not d.has(key):
		_err(path + "." + str(key), "chybí")
		return false
	var v = d[key]
	if not (v is int or v is float) or not is_finite(float(v)):
		_err(path + "." + str(key), "není číslo")
		return false
	if positive and float(v) <= 0.0:
		_err(path + "." + str(key), "musí být kladné")
		return false
	return true


func _arr3(d, key, path: String) -> void:
	if not d.has(key) or not d[key] is Array:
		_err(path + "." + key, "chybí pole")
		return
	var a: Array = d[key]
	if a.size() != 3:
		_err(path + "." + key, "musí mít 3 položky, má %d" % a.size())
	for i in a.size():
		if not (a[i] is int or a[i] is float) or float(a[i]) <= 0.0:
			_err("%s.%s[%d]" % [path, key, i], "musí být kladné číslo")


func _validate() -> void:
	var b := battle
	_num(b, "gold", "Bitva")
	_num(b, "lives", "Bitva")
	_num(b, "sell", "Bitva")
	if not b.get("difficulty_hp") is Dictionary:
		_err("Bitva.difficulty_hp", "chybí")
	else:
		for m in MODES:
			_num(b.difficulty_hp, m, "Bitva.difficulty_hp")
	if not b.get("towers") is Dictionary:
		_err("Bitva.towers", "chybí")
	else:
		for t in TOWER_TYPES:
			var p: String = "Bitva.towers." + t
			if not b.towers.get(t) is Dictionary:
				_err(p, "chybí")
				continue
			var td: Dictionary = b.towers[t]
			_arr3(td, "cost", p)
			_arr3(td, "damage", p)
			_num(td, "interval", p)
			_num(td, "range_px", p)
			match t:
				"archer", "mage":
					_num(td, "projectile_px_s", p)
				"catapult":
					_num(td, "blast_px", p)
					_num(td, "flight_s", p)
				"barracks":
					_num(td, "guards", p)
					_arr3(td, "hp", p)
					_num(td, "respawn_s", p)
					_num(td, "walk_px_s", p)
					_num(td, "block_px", p)
	if not b.get("enemies") is Dictionary:
		_err("Bitva.enemies", "chybí")
	else:
		for e in ENEMY_TYPES:
			var p: String = "Bitva.enemies." + e
			if not b.enemies.get(e) is Dictionary:
				_err(p, "chybí")
				continue
			var ed: Dictionary = b.enemies[e]
			for k in ["hp", "speed", "damage", "interval", "gold", "leak"]:
				_num(ed, k, p)
			if _num(ed, "armor", p, false) and (float(ed.armor) < 0.0 or float(ed.armor) >= 1.0):
				_err(p + ".armor", "musí být v rozsahu 0 až <1")
	if not b.get("waves") is Array or b.waves.is_empty():
		_err("Bitva.waves", "chybí nebo je prázdné")
	else:
		for wi in b.waves.size():
			var w = b.waves[wi]
			var wp := "Bitva.waves[%d]" % wi
			if not w is Array or w.is_empty():
				_err(wp, "prázdná vlna")
				continue
			for gi in w.size():
				var g = w[gi]
				var gp := "%s[%d]" % [wp, gi]
				if not g is Dictionary:
					_err(gp, "není objekt")
					continue
				_num(g, "count", gp)
				_num(g, "gap", gp)
				_num(g, "start", gp, false)
				if g.has("start") and float(g.start) < 0.0:
					_err(gp + ".start", "nesmí být záporné")
				if not ENEMY_TYPES.has(g.get("enemy", "")):
					_err(gp + ".enemy", "neznámý typ '%s'" % str(g.get("enemy", "")))
	# Rozvržení
	var l := layout
	if not l.get("canvas") is Array or l.canvas.size() != 2:
		_err("Rozvrzeni.canvas", "chybí [šířka, výška]")
	_num(l, "road_width", "Rozvrzeni")
	if not l.get("road_center") is Array or l.road_center.size() < 2:
		_err("Rozvrzeni.road_center", "potřebuje alespoň 2 body")
	else:
		for i in l.road_center.size():
			var pt = l.road_center[i]
			if not pt is Array or pt.size() != 2:
				_err("Rozvrzeni.road_center[%d]" % i, "bod musí být [x, y]")
	if not l.get("slots") is Array or l.slots.is_empty():
		_err("Rozvrzeni.slots", "chybí")
	else:
		var ids := []
		for i in l.slots.size():
			var s = l.slots[i]
			var sp := "Rozvrzeni.slots[%d]" % i
			if not s is Dictionary or not s.get("id") is String:
				_err(sp + ".id", "chybí")
				continue
			if ids.has(s.id):
				_err(sp + ".id", "duplicitní ID " + s.id)
			ids.append(s.id)
			_num(s, "x", sp, false)
			_num(s, "y", sp, false)
			var init = s.get("initial", "empty")
			if init != "empty" and not TOWER_TYPES.has(init):
				_err(sp + ".initial", "neznámá hodnota")
	if not l.get("hud_reserved_y") is Array:
		_err("Rozvrzeni.hud_reserved_y", "chybí")


## Zdroje HP: "original" nebo "proposed". Vrací {profile, actual, warning}.
func make_profile(source: String, mode: String, profile_path := PROFILE_PATH) -> Dictionary:
	var prof = ProfileScript.new()
	var warning := ""
	var actual := "original"
	if source == "proposed":
		var ptext := read_text(profile_path)
		var proposal = JSON.parse_string(ptext) if ptext != "" else null
		if not proposal is Dictionary:
			proposal = {}
			warning = "Profil proposed nelze načíst, hraje se original."
		var ok: bool = prof.configure(battle_text, layout_text, proposal, mode)
		if ok:
			actual = "proposed"
		elif warning == "":
			warning = "Profil proposed neodpovídá datům (otisk nebo hodnoty), hraje se original."
	else:
		prof.configure(battle_text, layout_text, {}, mode)
	prof.begin()
	return {"profile": prof, "actual": actual, "warning": warning}


func fingerprint() -> String:
	return (battle_text + layout_text).sha256_text()


## Vytvoří čistou bitvu se zmraženou konfigurací (obtížnost + zdroj HP).
func create_battle(difficulty: String, source: String):
	var BattleScript = load("res://scripts/core/battle.gd")
	var pr := make_profile(source, difficulty)
	var b = BattleScript.new()
	b.setup(battle, layout, pr.profile, difficulty, source, pr.actual, pr.warning)
	return b
