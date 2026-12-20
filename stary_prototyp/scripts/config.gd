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


# ---------------------------------------------------------------- animace postav

static var _anim: Dictionary = {}


## Popis animací (assets/sprites/animace.json): pásy snímků chůze a útoku.
static func anim_meta() -> Dictionary:
	if _anim.is_empty() and FileAccess.file_exists("res://assets/sprites/animace.json"):
		_anim = _load("res://assets/sprites/animace.json")
	return _anim


static func anim_frames(ch: String, anim: String) -> int:
	var m: Dictionary = anim_meta().get(ch, {})
	return int(m.get("anims", {}).get(anim, {}).get("frames", 1))


static func anim_frame_ms(ch: String, anim: String) -> float:
	var m: Dictionary = anim_meta().get(ch, {})
	return float(m.get("anims", {}).get(anim, {}).get("frame_ms", 110))


static func anim_hit_frame(ch: String, anim: String) -> int:
	var m: Dictionary = anim_meta().get(ch, {})
	return int(m.get("anims", {}).get(anim, {}).get("hit_frame", 0))


## Nakreslí snímek animace tak, že nohy postavy jsou v (0, foot_y).
## height = výška postavy na obrazovce. Vrací false, když animace chybí.
static func draw_anim(ci: CanvasItem, ch: String, anim: String, frame: int, height: float, facing: float, col: Color, foot_y := 6.0) -> bool:
	var m: Dictionary = anim_meta().get(ch, {})
	if m.is_empty():
		return false
	var a: Dictionary = m["anims"].get(anim, {})
	if a.is_empty():
		return false
	var t := tex(String(a["file"]))
	if t == null:
		return false
	var k := height / float(m["ref_h"])
	var cw := float(m["cell"][0])
	var chh := float(m["cell"][1])
	var n := int(a["frames"])
	var src := Rect2(float(posmod(frame, n)) * cw, 0, cw, chh)
	var dst := Rect2(-float(m["foot"][0]) * k, foot_y - float(m["foot"][1]) * k, cw * k, chh * k)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing, 1.0))
	ci.draw_texture_rect_region(t, dst, src, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## Snímek útoku podle odpočtu do dalšího úderu: úder (hit_frame) přesně v okamžiku zásahu.
static func attack_frame(ch: String, attack_cd: float, interval: float) -> int:
	var n := anim_frames(ch, "attack")
	var phase := 1.0 - clampf(attack_cd / maxf(interval, 0.01), 0.0, 1.0)
	return (anim_hit_frame(ch, "attack") + int(phase * n)) % n

