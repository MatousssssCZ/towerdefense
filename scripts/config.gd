extends RefCounted
## Načítání dat (data/balance.json, data/map.json) a české texty.
## Všechna herní čísla jsou v datech, ne v kódu.

static var _balance: Dictionary = {}
static var _map: Dictionary = {}

const BUILDING_ORDER := ["strelecka", "magicka", "dilna", "kasarna"]

const NAMES := {
	"strelecka": "Střelecká věž",
	"magicka": "Magická věž",
	"dilna": "Dílna",
	"kasarna": "Kasárna",
}

const SHORT := {
	"strelecka": "Střelecká",
	"magicka": "Magická",
	"dilna": "Dílna",
	"kasarna": "Kasárna",
}

const ENEMY_NAMES := {"ork": "Ork", "bezec": "Běžec", "obr": "Obr"}

const DIFF_ORDER := ["lehka", "normalni", "tezka"]
const DIFF_NAMES := {"lehka": "Lehká", "normalni": "Normální", "tezka": "Těžká"}


static func balance() -> Dictionary:
	if _balance.is_empty():
		_balance = _load("res://data/balance.json")
	return _balance


const MAP_RES := "res://data/map.json"
const MAP_USER := "user://map.json"
static var _tex: Dictionary = {}


## Mapa: vlastní úprava z Editoru mapy (user://map.json) má přednost před výchozí data/map.json.
static func map() -> Dictionary:
	if _map.is_empty():
		if FileAccess.file_exists(MAP_USER):
			_map = _load(MAP_USER)
		if _map.is_empty():
			_map = _load(MAP_RES)
	return _map


static func default_map() -> Dictionary:
	return _load(MAP_RES)


static func reload_map() -> void:
	_map = {}


static func has_user_map() -> bool:
	return FileAccess.file_exists(MAP_USER)


## Načte texturu (s mezipamětí). Prázdná cesta nebo chybějící soubor = null.
static func tex(path: String) -> Texture2D:
	if path == "":
		return null
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


static func _load(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Nelze otevřít " + path)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		return d
	push_error("Chybný JSON v " + path)
	return {}


## Číslo s desetinnou čárkou (0,55).
static func num(x) -> String:
	var v := float(x)
	if is_equal_approx(v, roundf(v)):
		return str(int(roundf(v)))
	return String.num(v, 2).replace(".", ",")


static func describe(type: String) -> String:
	var b: Dictionary = balance()["buildings"][type]
	var head := "%s – %d zl\n" % [NAMES[type], int(b["cost"])]
	match type:
		"strelecka":
			return head + "Rychle střílí slabšími šípy na jeden cíl.\nPoškození %s, výstřel každých %s s, dosah %s." % [num(b["damage"]), num(b["attack_interval"]), num(b["range"])]
		"magicka":
			return head + "Pomalu, ale silně zasáhne jediný cíl.\nPoškození %s, výstřel každých %s s, dosah %s." % [num(b["damage"]), num(b["attack_interval"]), num(b["range"])]
		"dilna":
			return head + "Hází bomby s plošným poškozením.\nPoškození %s v okruhu %s, hod každých %s s, dosah %s." % [num(b["damage"]), num(b["blast_radius"]), num(b["attack_interval"]), num(b["range"])]
		"kasarna":
			return head + "%s vojáci, každý zadrží jednoho pozemního nepřítele, ostatní projdou.\nVlajku (shromaždiště) lze přesunout v dosahu %s i během boje.\nVoják: %s HP, poškození %s/%s s, padlý vstane za %s s." % [num(b["soldiers"]), num(b["rally_range"]), num(b["soldier_hp"]), num(b["soldier_damage"]), num(b["attack_interval"]), num(b["respawn"])]
	return head


## Text náhledu vlny: „12× Ork » 10× Běžec“.
static func wave_preview(wave: Array) -> String:
	var parts: Array = []
	for g in wave:
		parts.append("%d× %s" % [int(g[0]), ENEMY_NAMES.get(g[1], g[1])])
	return " » ".join(parts)


static func time_str(sec: float) -> String:
	var s := int(roundf(sec))
	return "%d:%02d" % [s / 60, s % 60]
