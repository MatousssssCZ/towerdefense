extends RefCounted
## Jediný registr grafických objektů podle ID z art/Podklady.csv (P1–P3).
## Obrázky se berou z res://art/manifest.json. Chybějící ID se jednou zapíše
## do přehledu a kreslí se čitelná náhrada (scripts/view/figures.gd).

const MANIFEST := "res://art/manifest.json"
const FPS := 12

# Požadavky na podklady: druh, plátno, kotva, počet snímků, smyčka, směr, priorita.
const B192 := {"canvas": Vector2i(192, 192), "anchor": Vector2i(96, 168)}
const U96 := {"canvas": Vector2i(96, 96), "anchor": Vector2i(48, 76)}
const UNIT_STATES := {"idle": [4, true], "walk": [8, true], "attack": [6, false], "hit": [2, false], "fall": [6, false]}

static var SPEC: Dictionary = _build_spec()

var entries: Dictionary = {}     # id -> {frames: [Texture2D], canvas, anchor, fps, loop}
var missing: Dictionary = {}     # id -> true (zapsáno jednou)
var manifest_path := MANIFEST
var load_errors: PackedStringArray = []


static func _build_spec() -> Dictionary:
	var s := {}
	var bg := {"canvas": Vector2i(1920, 1080), "anchor": Vector2i(0, 0), "frames": 1, "loop": false, "dir": "pohled shora, bez horizontu"}
	s["bw_ground_test"] = bg.merged({"prio": "P1", "kind": "pozadí – zkouška země"})
	s["bw_road_test"] = bg.merged({"prio": "P1", "kind": "pozadí – zkouška cesty (průhledné okolí)"})
	s["bw_ground"] = bg.merged({"prio": "P2", "kind": "pozadí – terén bez cesty"})
	s["bw_road"] = bg.merged({"prio": "P2", "kind": "vrstva cesty 88 px podle Rozvrzeni.json"})
	s["bw_hud"] = {"prio": "P2", "kind": "rám UI: horní pás 102 px a dolní 132 px", "canvas": Vector2i(1920, 1080), "anchor": Vector2i(0, 0), "frames": 1, "loop": false, "dir": "-"}
	for t in ["archer", "mage", "catapult", "barracks"]:
		for lv in [1, 2, 3]:
			var prio := "P2" if lv == 1 else "P3"
			if t == "archer" and lv == 1:
				prio = "P1"
			s["bw_%s_t%d" % [t, lv]] = B192.merged({"prio": prio, "kind": "budova %s stupeň %d" % [t, lv], "frames": 1, "loop": false, "dir": "čelem k hráči"})
	for u in ["guard", "bandit", "wolf", "armored"]:
		for st in UNIT_STATES:
			var prio := "P3"
			if st == "idle" and (u == "guard" or u == "bandit"):
				prio = "P1"
			s["bw_%s_%s" % [u, st]] = U96.merged({"prio": prio, "kind": "jednotka %s – %s" % [u, st],
				"frames": UNIT_STATES[st][0], "loop": UNIT_STATES[st][1], "dir": "profil, pohyb doprava (zrcadlí se)"})
	s["bw_apple_tree"] = {"prio": "P2", "kind": "dekorace – jabloň (levý dolní roh)", "canvas": Vector2i(384, 384), "anchor": Vector2i(192, 360), "frames": 1, "loop": false, "dir": "čelem"}
	s["bw_scarecrow"] = {"prio": "P2", "kind": "dekorace – strašák v obilí, pohyblivý prvek", "canvas": Vector2i(192, 192), "anchor": Vector2i(96, 176), "frames": 4, "loop": true, "dir": "čelem"}
	s["bw_empty_slot"] = {"prio": "P2", "kind": "volná parcela – udusaná hlína s kolíky", "canvas": Vector2i(192, 192), "anchor": Vector2i(96, 168), "frames": 1, "loop": false, "dir": "pohled shora"}
	s["bw_shadow"] = {"prio": "P2", "kind": "kontaktní stín (měkký ovál)", "canvas": Vector2i(64, 24), "anchor": Vector2i(32, 12), "frames": 1, "loop": false, "dir": "-"}
	s["bw_stone"] = {"prio": "P2", "kind": "kámen katapultu (střela)", "canvas": Vector2i(32, 32), "anchor": Vector2i(16, 16), "frames": 1, "loop": false, "dir": "-"}
	s["bw_arrow"] = {"prio": "P2", "kind": "šíp (střela)", "canvas": Vector2i(48, 16), "anchor": Vector2i(24, 8), "frames": 1, "loop": false, "dir": "hrot doprava, otáčí se"}
	s["bw_magic_hit"] = {"prio": "P2", "kind": "efekt zásahu magií", "canvas": Vector2i(96, 96), "anchor": Vector2i(48, 60), "frames": 6, "loop": false, "dir": "-"}
	s["bw_mage_projectile"] = {"prio": "P3", "kind": "magická střela", "canvas": Vector2i(32, 32), "anchor": Vector2i(16, 16), "frames": 4, "loop": true, "dir": "-"}
	s["bw_impact"] = {"prio": "P3", "kind": "dopad kamene (plošný zásah 85 px)", "canvas": Vector2i(192, 128), "anchor": Vector2i(96, 88), "frames": 6, "loop": false, "dir": "-"}
	s["bw_archer_release"] = B192.merged({"prio": "P3", "kind": "střelec na věži – vypuštění šípu", "frames": 6, "loop": false, "dir": "čelem, šíp vlevo/vpravo"})
	s["bw_mage_release"] = B192.merged({"prio": "P3", "kind": "mág ve věži – seslání", "frames": 6, "loop": false, "dir": "čelem"})
	s["bw_catapult_release"] = B192.merged({"prio": "P3", "kind": "katapult – švih ramene", "frames": 6, "loop": false, "dir": "čelem"})
	s["bw_barracks_doors"] = B192.merged({"prio": "P3", "kind": "kasárna – otevření dveří", "frames": 4, "loop": false, "dir": "čelem"})
	s["bw_flag_loop"] = {"prio": "P3", "kind": "modrý prapor na budovách", "canvas": Vector2i(64, 64), "anchor": Vector2i(8, 60), "frames": 8, "loop": true, "dir": "vlaje doprava"}
	return s


func load_manifest(path := MANIFEST) -> void:
	manifest_path = path
	entries.clear()
	missing.clear()
	load_errors.clear()
	if not FileAccess.file_exists(path):
		return
	var m = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not m is Dictionary:
		load_errors.append("manifest: neplatný JSON")
		return
	for id in m:
		var e = m[id]
		if not e is Dictionary or not e.get("frames") is Array:
			load_errors.append("%s: chybí frames" % id)
			continue
		var frames: Array = []
		for p in e.frames:
			var tex := _load_tex(str(p))
			if tex == null:
				load_errors.append("%s: nelze načíst %s" % [id, p])
				frames.clear()
				break
			frames.append(tex)
		if frames.is_empty():
			continue
		var sp: Dictionary = SPEC.get(id, U96)
		var canvas: Vector2i = sp.get("canvas", Vector2i(96, 96))
		var anchor: Vector2i = sp.get("anchor", Vector2i(48, 76))
		if e.get("canvas") is Array and e.canvas.size() == 2:
			canvas = Vector2i(int(e.canvas[0]), int(e.canvas[1]))
		if e.get("anchor") is Array and e.anchor.size() == 2:
			anchor = Vector2i(int(e.anchor[0]), int(e.anchor[1]))
		entries[id] = {"frames": frames, "canvas": canvas, "anchor": anchor,
			"fps": float(e.get("fps", FPS)), "loop": bool(e.get("loop", true))}


static func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var r = load(path)
		if r is Texture2D:
			return r
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func has(id: String) -> bool:
	if entries.has(id):
		return true
	if not missing.has(id):
		missing[id] = true
		print_verbose("Bramblewatch: chybí grafika ", id)
	return false


## Snímek animace podle obrazového času a fps z manifestu.
func frame_at(id: String, t: float, default_fps := 12.0) -> int:
	var f := default_fps
	if entries.has(id) and entries[id].fps > 0.0:
		f = entries[id].fps
	return int(t * f)


func texture(id: String, frame := 0) -> Texture2D:
	if not has(id):
		return null
	var frames: Array = entries[id].frames
	return frames[clampi(frame, 0, frames.size() - 1)]


func frame_count(id: String) -> int:
	return entries[id].frames.size() if entries.has(id) else int(SPEC.get(id, {}).get("frames", 1))


## Nakreslí snímek k patě `foot`. Vrací false, když ID chybí (kreslí se náhrada).
func draw(ci: CanvasItem, id: String, foot: Vector2, frame := 0, flip := false, mod := Color.WHITE, rot := 0.0, scl := Vector2.ONE) -> bool:
	if not has(id):
		return false
	var e: Dictionary = entries[id]
	var frames: Array = e.frames
	var f := frame % frames.size() if e.loop else clampi(frame, 0, frames.size() - 1)
	var tex: Texture2D = frames[f]
	var anchor := Vector2(e.anchor)
	ci.draw_set_transform(foot, rot, Vector2(-scl.x if flip else scl.x, scl.y))
	ci.draw_texture(tex, -anchor, mod)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


func missing_ids() -> Array:
	var ids := []
	for id in SPEC:
		if not entries.has(id):
			ids.append(id)
	ids.sort()
	return ids


## Seznam chybějících podkladů (CSV se středníkem) pro grafika.
func requirements_csv() -> String:
	var lines := PackedStringArray(["Priorita;ID;Druh;Plátno;Kotva X;Kotva Y;Snímky;FPS;Smyčka;Směr;Stav"])
	var ids := SPEC.keys()
	ids.sort_custom(func(a, b):
		if SPEC[a].prio != SPEC[b].prio: return SPEC[a].prio < SPEC[b].prio
		return a < b)
	for id in ids:
		var s: Dictionary = SPEC[id]
		var fr: int = s.get("frames", 1)
		lines.append("%s;%s;%s;%dx%d;%d;%d;%d;%s;%s;%s;%s" % [s.prio, id, s.kind, s.canvas.x, s.canvas.y,
			s.anchor.x, s.anchor.y, fr, str(FPS) if fr > 1 else "-", "ano" if s.get("loop", false) else "ne",
			s.get("dir", "-"), "dodáno" if entries.has(id) else "chybí"])
	return "\n".join(lines) + "\n"
